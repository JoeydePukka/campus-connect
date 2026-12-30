import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../backend/backend_providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../shared/models/content.dart';
import '../../../shared/models/person.dart';
import '../../../shared/widgets/common.dart';
import '../../../shared/widgets/post_surface.dart';
import '../domain/safety_repository.dart';

/// Report, and where the author is known, block them.
///
/// Anonymous content passes no [author], so it can only be reported.
class SafetyMenu extends ConsumerWidget {
  const SafetyMenu({
    super.key,
    required this.content,
    this.author,
    this.onBlocked,
  });

  final ContentRef content;
  final Person? author;
  final VoidCallback? onBlocked;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    if (author != null && author!.id == ref.watch(currentUserIdProvider)) {
      return const SizedBox.shrink();
    }
    return PopupMenuButton<VoidCallback>(
      tooltip: l.more,
      icon: const Icon(Icons.more_horiz),
      onSelected: (action) => action(),
      itemBuilder: (_) => [
        PopupMenuItem(
          value: () => reportContent(context, ref, content),
          child: Text(l.report),
        ),
        if (author case final person?)
          PopupMenuItem(
            value: () => blockPerson(context, ref, person, onBlocked),
            child: Text(l.block(person.name)),
          ),
      ],
    );
  }
}

Future<void> blockPerson(
  BuildContext context,
  WidgetRef ref,
  Person who,
  VoidCallback? onBlocked,
) async {
  final l = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final safety = ref.read(backendProvider).safety;
  if (await runAction(context, () => safety.block(who.id))) {
    messenger.showSnackBar(SnackBar(content: Text(l.blocked(who.name))));
    onBlocked?.call();
  }
}

/// The flag on a coloured post. It goes straight to the reasons.
class ReportFlag extends ConsumerWidget {
  const ReportFlag(this.content, {super.key, required this.on});
  final ContentRef content;
  final PostColors on;

  @override
  Widget build(BuildContext context, WidgetRef ref) => IconButton(
    tooltip: AppLocalizations.of(context).report,
    style: postIconStyle(on),
    onPressed: () => reportContent(context, ref, content),
    icon: const Icon(Icons.outlined_flag, size: 22),
  );
}

/// Asks for a reason and reports [content].
Future<void> reportContent(
  BuildContext context,
  WidgetRef ref,
  ContentRef content,
) async {
  final l = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final safety = ref.read(backendProvider).safety;
  final reason = await showDialog<ReportReason>(
    context: context,
    builder: (context) => SimpleDialog(
      title: Text(l.reportTitle),
      children: [
        for (final reason in ReportReason.values)
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context, reason),
            child: Text(switch (reason) {
              ReportReason.harassment => l.reasonHarassment,
              ReportReason.privacy => l.reasonPrivacy,
              ReportReason.sexual => l.reasonSexual,
              ReportReason.spam => l.reasonSpam,
              ReportReason.other => l.reasonOther,
            }),
          ),
      ],
    ),
  );
  if (reason == null || !context.mounted) return;
  if (await runAction(context, () => safety.report(content, reason))) {
    messenger.showSnackBar(SnackBar(content: Text(l.reportSent)));
  }
}
