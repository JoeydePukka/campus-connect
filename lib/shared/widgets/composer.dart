import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../backend/backend_providers.dart';
import '../../core/errors/app_failure.dart';
import '../../core/text/text_language.dart';
import '../../core/theme/app_theme.dart';
import '../../features/photos/domain/photos.dart';
import '../../features/photos/presentation/photo_providers.dart';
import '../../l10n/generated/app_localizations.dart';
import 'common.dart';

/// Whether photos can be added, and what to say about them.
enum ComposerPhotos { none, named, anonymous }

/// Text entry for posts, comments and messages. What is typed is sent as is:
/// the interface language never affects it.
class Composer extends ConsumerStatefulWidget {
  const Composer({
    super.key,
    required this.hint,
    required this.onSend,
    required this.sendLabel,
    this.photos = ComposerPhotos.none,
    this.maxLength = 1000,
    this.pill = false,
    this.focusNode,
    this.replyingTo,
    this.replyingToText,
    this.onCancelReply,
  });

  final String hint;
  final String sendLabel;
  final int maxLength;
  final ComposerPhotos photos;

  /// The rounded look used in chats.
  final bool pill;

  /// Gets the text and the ids of uploaded photos.
  final Future<void> Function(String text, List<String> photos) onSend;
  final FocusNode? focusNode;
  final String? replyingTo;

  /// Start of the message being answered, where it is not in view.
  final String? replyingToText;
  final VoidCallback? onCancelReply;

  @override
  ConsumerState<Composer> createState() => _ComposerState();
}

class _Attachment {
  _Attachment(this.bytes);
  final Uint8List bytes;

  /// Null until uploaded.
  String? id;
  bool failed = false;
}

class _ComposerState extends ConsumerState<Composer> {
  final _text = TextEditingController();
  final _attachments = <_Attachment>[];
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
    final photos = [for (final a in _attachments) a.id!];
    final sent = await runAction(context, () => widget.onSend(text, photos));
    if (!mounted) return;
    setState(() {
      _sending = false;
      if (sent) _attachments.clear();
    });
    // The draft survives a failure.
    if (sent) _text.clear();
  }

  Future<void> _add({required bool camera}) => runAction(context, () async {
    final picked = await ref
        .read(photoDeviceProvider)
        .pick(camera: camera, max: maxPhotos - _attachments.length);
    if (!mounted) return;
    final added = [
      for (final bytes in picked)
        if (bytes != null) _Attachment(bytes),
    ].take(maxPhotos - _attachments.length).toList();
    setState(() => _attachments.addAll(added));
    added.forEach(_upload);
    if (picked.contains(null)) {
      throw const AppFailure(FailureCode.photoUnreadable);
    }
  });

  Future<void> _upload(_Attachment item) async {
    setState(() => item.failed = false);
    final repository = ref.read(backendProvider).photos;
    String? id;
    await runAction(
      context,
      () async => id = await repository.upload(item.bytes),
    );
    if (!mounted) return;
    setState(() {
      item.id = id;
      item.failed = id == null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final photos =
        widget.photos != ComposerPhotos.none &&
        ref.watch(photoDeviceProvider).isSupported;
    final ready = !_sending && _attachments.every((a) => a.id != null);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.replyingTo case final name?)
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(l.replyingTo(name)),
                    if (widget.replyingToText case final text?)
                      Text(
                        text.replaceAll(RegExp(r'\s+'), ' '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textDirection: contentDirection(text),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                  ],
                ),
              ),
              IconButton(
                tooltip: l.cancel,
                onPressed: widget.onCancelReply,
                icon: const Icon(Icons.close, size: 18),
              ),
            ],
          ),
        if (_attachments.isNotEmpty) ...[
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              for (final (i, item) in _attachments.indexed)
                _Preview(
                  item,
                  label: l.photoNumber(i + 1, _attachments.length),
                  onRetry: () => _upload(item),
                  onRemove: _sending
                      ? null
                      : () => setState(() => _attachments.remove(item)),
                ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
            child: Text(
              widget.photos == ComposerPhotos.anonymous
                  ? l.photoNoticeAnonymous
                  : l.photoNotice,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        ],
        ValueListenableBuilder(
          valueListenable: _text,
          builder: (context, value, _) => Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (photos)
                _AddPhotos(
                  onAdd: _sending || _attachments.length >= maxPhotos
                      ? null
                      : _add,
                ),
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
                    isDense: widget.pill,
                    contentPadding: widget.pill
                        ? const EdgeInsets.symmetric(
                            horizontal: 18,
                            vertical: 14,
                          )
                        : null,
                    border: widget.pill
                        ? OutlineInputBorder(
                            borderRadius: BorderRadius.circular(24),
                            borderSide: BorderSide.none,
                          )
                        : null,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              IconButton.filled(
                tooltip: widget.sendLabel,
                style: widget.pill
                    ? IconButton.styleFrom(
                        minimumSize: const Size.square(48),
                        backgroundColor: AppColors.myBubble,
                        foregroundColor: AppColors.onMyBubble,
                      )
                    : null,
                onPressed: value.text.trim().isEmpty || !ready ? null : _send,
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

class _AddPhotos extends StatelessWidget {
  const _AddPhotos({required this.onAdd});
  final Future<void> Function({required bool camera})? onAdd;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    const icon = Icon(Icons.add_photo_alternate_outlined);
    final phone =
        defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS;
    // Computers have no useful "take a photo", so they go straight to files.
    if (!phone) {
      return IconButton(
        tooltip: l.addPhotos(maxPhotos),
        onPressed: onAdd == null ? null : () => onAdd!(camera: false),
        icon: icon,
      );
    }
    return PopupMenuButton<bool>(
      tooltip: l.addPhotos(maxPhotos),
      enabled: onAdd != null,
      icon: icon,
      itemBuilder: (_) => [
        // onTap runs within the tap itself, which browsers insist on.
        PopupMenuItem(
          onTap: () => onAdd!(camera: false),
          child: Text(l.choosePhotos),
        ),
        PopupMenuItem(
          onTap: () => onAdd!(camera: true),
          child: Text(l.takePhoto),
        ),
      ],
    );
  }
}

class _Preview extends StatelessWidget {
  const _Preview(
    this.item, {
    required this.label,
    required this.onRetry,
    required this.onRemove,
  });

  final _Attachment item;
  final String label;
  final VoidCallback onRetry;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return SizedBox.square(
      dimension: 88,
      child: Stack(
        fit: StackFit.expand,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.memory(
              item.bytes,
              fit: BoxFit.cover,
              semanticLabel: label,
            ),
          ),
          if (item.failed)
            Center(
              child: IconButton.filled(
                tooltip: l.retry,
                onPressed: onRetry,
                icon: const Icon(Icons.refresh),
              ),
            )
          else if (item.id == null)
            Center(
              child: CircularProgressIndicator(
                semanticsLabel: l.photoUploading,
              ),
            ),
          PositionedDirectional(
            top: 0,
            end: 0,
            child: IconButton.filledTonal(
              tooltip: l.removePhoto,
              visualDensity: VisualDensity.compact,
              onPressed: onRemove,
              icon: const Icon(Icons.close, size: 16),
            ),
          ),
        ],
      ),
    );
  }
}
