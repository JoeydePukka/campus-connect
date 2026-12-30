import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../backend/backend_providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../shared/models/content.dart';
import '../../../shared/widgets/common.dart';
import '../../../shared/widgets/post_surface.dart';
import '../domain/votes.dart';

/// Small to look at, but 44 pixels square to tap.
final compactButton = IconButton.styleFrom(
  minimumSize: const Size.square(44),
  visualDensity: VisualDensity.standard,
  padding: EdgeInsets.zero,
  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
);

/// Upvote, score, downvote. Tapping the chosen arrow again takes the vote back.
class VoteBar extends ConsumerStatefulWidget {
  const VoteBar({
    super.key,
    required this.item,
    required this.votes,
    required this.onVoted,
    this.compact = false,
    this.on,
  });

  final ContentRef item;
  final Votes votes;

  /// Reloads the item, so the score includes other students' votes.
  final VoidCallback onVoted;

  /// Smaller buttons, for comments.
  final bool compact;

  /// The coloured post it stands on, if any. The arrows are then one above the
  /// other, and the chosen one is filled.
  final PostColors? on;

  @override
  ConsumerState<VoteBar> createState() => _VoteBarState();
}

class _VoteBarState extends ConsumerState<VoteBar> {
  /// Shown at once, until the reloaded score arrives.
  Votes? _expected;
  bool _busy = false;

  @override
  void didUpdateWidget(VoteBar old) {
    super.didUpdateWidget(old);
    if (old.votes != widget.votes) _expected = null;
  }

  Future<void> _tap(Vote vote) async {
    if (_busy) return;
    final now = _expected ?? widget.votes;
    final next = now.mine == vote ? null : vote;
    setState(() {
      _busy = true;
      _expected = now.after(next);
    });
    final repository = ref.read(backendProvider).votes;
    final saved = await runAction(
      context,
      () => repository.cast(widget.item, next),
    );
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (!saved) _expected = null;
    });
    if (saved) widget.onVoted();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    final votes = _expected ?? widget.votes;
    final score = formatNumber(context, votes.score);

    final on = widget.on;
    Widget arrow(Vote vote, IconData icon, String label, Color chosen) =>
        IconButton(
          tooltip: label,
          isSelected: votes.mine == vote,
          style: on != null
              ? postIconStyle(on, chosen: votes.mine == vote)
              : widget.compact
              ? compactButton
              : null,
          onPressed: () => _tap(vote),
          icon: Icon(
            icon,
            size: on == null ? 18 : 22,
            color: on != null
                ? null
                : votes.mine == vote
                ? chosen
                : colors.onSurfaceVariant,
          ),
        );

    return Flex(
      direction: on == null ? Axis.horizontal : Axis.vertical,
      mainAxisSize: MainAxisSize.min,
      children: [
        arrow(Vote.up, Icons.arrow_upward, l.upvote, colors.primary),
        Text(
          score,
          semanticsLabel: l.voteScore(score),
          style: on == null
              ? TextStyle(
                  fontWeight: votes.mine == null ? null : FontWeight.bold,
                )
              : TextStyle(
                  color: on.foreground,
                  fontSize: 17,
                  height: 1.3,
                  fontWeight: FontWeight.w800,
                ),
        ),
        arrow(Vote.down, Icons.arrow_downward, l.downvote, colors.error),
      ],
    );
  }
}
