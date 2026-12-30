import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../shared/widgets/common.dart';
import 'voice_player.dart';

/// Minutes and seconds, the same way round in every language.
String formatLength(int seconds) =>
    '\u2066${seconds ~/ 60}:${'${seconds % 60}'.padLeft(2, '0')}\u2069';

/// A voice message to listen to: play or pause, how far, and how long.
class VoiceTile extends ConsumerWidget {
  const VoiceTile({
    super.key,
    required this.id,
    required this.seconds,
    required this.ink,
    this.recording,
  });

  final String id;
  final int seconds;
  final Color ink;

  /// A recording that has not been sent yet.
  final Uint8List? recording;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final now = ref.watch(
      voicePlayerProvider.select((v) => v?.id == id ? v : null),
    );
    final position = now?.position ?? Duration.zero;
    final active = now != null && now.state != VoiceState.paused;
    return Row(
      spacing: AppSpacing.sm,
      children: [
        IconButton(
          tooltip: active ? l.voicePause : l.voicePlay,
          style: IconButton.styleFrom(
            foregroundColor: ink,
            backgroundColor: ink.withAlpha(36),
          ),
          onPressed: () => runAction(
            context,
            () => ref
                .read(voicePlayerProvider.notifier)
                .toggle(id, recording: recording),
          ),
          icon: now?.state == VoiceState.loading
              ? SizedBox.square(
                  dimension: 20,
                  child: CircularProgressIndicator(strokeWidth: 2, color: ink),
                )
              : Icon(active ? Icons.pause : Icons.play_arrow),
        ),
        Expanded(
          child: ExcludeSemantics(
            child: LinearProgressIndicator(
              value: (position.inMilliseconds / (seconds * 1000)).clamp(0, 1),
              color: ink,
              backgroundColor: ink.withAlpha(60),
              minHeight: 4,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ),
        Text(
          formatLength(now == null ? seconds : position.inSeconds),
          semanticsLabel: '${l.voiceMessage}, ${formatLength(seconds)}',
          style: Theme.of(context).textTheme.labelMedium?.copyWith(color: ink),
        ),
      ],
    );
  }
}
