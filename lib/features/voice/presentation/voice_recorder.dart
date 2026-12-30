import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../backend/backend_providers.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/theme/app_theme.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../shared/widgets/common.dart';
import '../../messaging/presentation/chat_themes.dart';
import '../domain/voice.dart';
import 'voice_player.dart';
import 'voice_tile.dart';

/// Records as soon as it appears, then lets the student listen before sending.
/// Nothing leaves the device until they send it.
class VoiceRecorder extends ConsumerStatefulWidget {
  const VoiceRecorder({
    super.key,
    required this.onSend,
    required this.onClose,
    this.notice,
  });

  /// Gets the id of the uploaded recording.
  final Future<void> Function(String voice) onSend;
  final VoidCallback onClose;
  final String? notice;

  @override
  ConsumerState<VoiceRecorder> createState() => _VoiceRecorderState();
}

enum _Step { starting, recording, preparing, ready, sending }

class _VoiceRecorderState extends ConsumerState<VoiceRecorder> {
  static const _draft = 'draft';

  late final VoiceDevice _device = ref.read(voiceDeviceProvider);
  late final VoicePlayer _player = ref.read(voicePlayerProvider.notifier);
  late final AppLifecycleListener _lifecycle;
  _Step _step = _Step.starting;
  Timer? _clock;
  int _seconds = 0;
  Uint8List? _recording;

  /// Kept after a failure, so trying again does not upload again.
  String? _uploaded;

  @override
  void initState() {
    super.initState();
    // Never records while out of sight.
    _lifecycle = AppLifecycleListener(onHide: _stop);
    SchedulerBinding.instance.addPostFrameCallback((_) => _start());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Off while another section of the app is showing.
    if (!TickerMode.valuesOf(context).enabled) {
      SchedulerBinding.instance.addPostFrameCallback((_) => _stop());
    }
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _clock?.cancel();
    _device.cancel();
    super.dispose();
  }

  Future<void> _start() async {
    if (!mounted) return;
    _player.stop();
    final started = await _device.start();
    if (!mounted) return;
    if (!started) return _fail(FailureCode.microphone);
    setState(() => _step = _Step.recording);
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      setState(() => _seconds++);
      if (_seconds >= maxVoice.inSeconds) _stop();
    });
  }

  void _fail(FailureCode code) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(AppFailure(code).message(AppLocalizations.of(context))),
      ),
    );
    widget.onClose();
  }

  Future<void> _stop() async {
    if (!mounted || _step != _Step.recording) return;
    _clock?.cancel();
    setState(() => _step = _Step.preparing);
    final recording = await _device.stop();
    if (!mounted) return;
    if (recording == null) return _fail(FailureCode.voiceEmpty);
    setState(() {
      _recording = recording;
      _step = _Step.ready;
    });
  }

  void _discard() {
    _player.stop();
    widget.onClose();
  }

  Future<void> _send() async {
    _player.stop();
    setState(() => _step = _Step.sending);
    final sent = await runAction(context, () async {
      final voice = _uploaded ??= await ref
          .read(backendProvider)
          .voice
          .uploadVoice(_recording!);
      try {
        await widget.onSend(voice);
      } on AppFailure catch (e) {
        // The server no longer has it: upload again next time.
        if (e.code == FailureCode.voiceGone) _uploaded = null;
        rethrow;
      }
    });
    if (!mounted) return;
    if (sent) return widget.onClose();
    setState(() => _step = _Step.ready);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final look = ChatThemeScope.colorsOf(context);
    final busy = _step == _Step.preparing || _step == _Step.sending;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.notice case final notice?)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.xs),
            child: Text(notice, style: theme.textTheme.bodySmall),
          ),
        Row(
          spacing: AppSpacing.sm,
          children: [
            IconButton(
              tooltip: l.voiceDelete,
              onPressed: _step == _Step.sending ? null : _discard,
              icon: const Icon(Icons.delete_outline),
            ),
            Expanded(
              child: _recording != null
                  ? VoiceTile(
                      id: _draft,
                      seconds: voiceSeconds(_recording!),
                      ink: scheme.onSurface,
                      recording: _recording,
                    )
                  : Row(
                      spacing: AppSpacing.sm,
                      children: [
                        Icon(
                          Icons.fiber_manual_record,
                          size: 16,
                          color: _step == _Step.recording
                              ? scheme.error
                              : scheme.outline,
                        ),
                        Flexible(
                          child: Semantics(
                            liveRegion: true,
                            child: Text(l.voiceRecording),
                          ),
                        ),
                        Text(formatLength(_seconds)),
                      ],
                    ),
            ),
            IconButton.filled(
              tooltip: _recording == null ? l.voiceStop : l.send,
              style: IconButton.styleFrom(
                minimumSize: const Size.square(48),
                backgroundColor: look.bubble,
                foregroundColor: look.onBubble,
              ),
              onPressed: switch (_step) {
                _Step.recording => _stop,
                _Step.ready => _send,
                _ => null,
              },
              icon: busy
                  ? const SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Icon(_recording == null ? Icons.stop : Icons.send),
            ),
          ],
        ),
      ],
    );
  }
}
