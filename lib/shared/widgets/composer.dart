import 'package:material_ui/material_ui.dart';

import '../../core/text/text_language.dart';
import '../../core/theme/app_theme.dart';
import '../../l10n/generated/app_localizations.dart';
import 'common.dart';

/// Text entry for posts, comments and messages. What is typed is sent as is:
/// the interface language never affects it.
class Composer extends StatefulWidget {
  const Composer({
    super.key,
    required this.hint,
    required this.onSend,
    required this.sendLabel,
    this.maxLength = 1000,
    this.focusNode,
    this.replyingTo,
    this.onCancelReply,
  });

  final String hint;
  final String sendLabel;
  final int maxLength;
  final Future<void> Function(String text) onSend;
  final FocusNode? focusNode;
  final String? replyingTo;
  final VoidCallback? onCancelReply;

  @override
  State<Composer> createState() => _ComposerState();
}

class _ComposerState extends State<Composer> {
  final _text = TextEditingController();
  bool _sending = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _text.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    final sent = await runAction(context, () => widget.onSend(text));
    if (!mounted) return;
    setState(() => _sending = false);
    // The draft survives a failure.
    if (sent) _text.clear();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.replyingTo case final name?)
          Row(
            children: [
              Expanded(child: Text(l.replyingTo(name))),
              IconButton(
                tooltip: l.cancel,
                onPressed: widget.onCancelReply,
                icon: const Icon(Icons.close, size: 18),
              ),
            ],
          ),
        ValueListenableBuilder(
          valueListenable: _text,
          builder: (context, value, _) => Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            spacing: AppSpacing.sm,
            children: [
              Expanded(
                child: TextField(
                  controller: _text,
                  focusNode: widget.focusNode,
                  minLines: 1,
                  maxLines: 5,
                  maxLength: widget.maxLength,
                  // Follows the text being typed; empty follows the interface.
                  textDirection: value.text.trim().isEmpty
                      ? null
                      : contentDirection(value.text),
                  decoration: InputDecoration(
                    hintText: widget.hint,
                    counterText: '',
                  ),
                ),
              ),
              IconButton.filled(
                tooltip: widget.sendLabel,
                onPressed: value.text.trim().isEmpty || _sending ? null : _send,
                icon: _sending
                    ? const SizedBox.square(
                        dimension: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    // Mirrors automatically in right-to-left layouts.
                    : const Icon(Icons.send),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
