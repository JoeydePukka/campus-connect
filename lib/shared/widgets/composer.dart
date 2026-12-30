import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../backend/backend_providers.dart';
import '../../core/errors/app_failure.dart';
import '../../core/text/text_language.dart';
import '../../core/theme/app_theme.dart';
import '../../features/messaging/presentation/chat_themes.dart';
import '../../features/photos/domain/photos.dart';
import '../../features/photos/presentation/photo_providers.dart';
import '../../features/stickers/domain/stickers.dart';
import '../../features/stickers/presentation/sticker_tray.dart';
import '../../features/stickers/presentation/sticker_view.dart';
import '../../features/voice/presentation/voice_player.dart';
import '../../features/voice/presentation/voice_recorder.dart';
import '../../l10n/generated/app_localizations.dart';
import 'common.dart';

/// Whether photos can be added, and what to say about them.
enum ComposerPhotos { none, named, anonymous }

/// Whether a sticker can be added. Only comments and replies have them.
enum ComposerStickers { none, named, anonymous }

/// Someone who can be mentioned with "@" and [name], and their colour. The
/// [label] is what they are called, if that is something else.
typedef MentionOption = ({String name, String? label, Color color});

/// What has been typed and attached so far. Whoever holds it can close the
/// composer and open it again without losing anything.
class ComposerDraft extends ChangeNotifier {
  final text = TextEditingController();
  final _attachments = <_Attachment>[];

  void _changed() => notifyListeners();

  void clear() {
    text.clear();
    _attachments.clear();
    notifyListeners();
  }

  @override
  void dispose() {
    text.dispose();
    super.dispose();
  }
}

/// Text entry for posts, comments and messages. What is typed is sent as is:
/// the interface language never affects it.
class Composer extends ConsumerStatefulWidget {
  const Composer({
    super.key,
    required this.hint,
    required this.onSend,
    required this.sendLabel,
    this.photos = ComposerPhotos.none,
    this.stickers = ComposerStickers.none,
    this.maxLength = 1000,
    this.pill = false,
    this.draft,
    this.focusNode,
    this.replyingTo,
    this.replyingToText,
    this.onCancelReply,
    this.mentions = const [],
    this.notice,
    this.onVoice,
    this.voiceNotice,
  });

  final String hint;
  final String sendLabel;
  final int maxLength;
  final ComposerPhotos photos;
  final ComposerStickers stickers;

  /// The rounded look used in chats.
  final bool pill;

  /// Gets the text, the ids of uploaded photos and what to send the sticker as.
  /// The text is empty only when there is a photo or a sticker.
  final Future<void> Function(String text, List<String> photos, String? sticker)
  onSend;

  /// Kept by the caller, who must dispose it. Without one, the draft goes when
  /// the composer does.
  final ComposerDraft? draft;
  final FocusNode? focusNode;
  final String? replyingTo;

  /// Start of the message being answered, where it is not in view.
  final String? replyingToText;
  final VoidCallback? onCancelReply;

  /// Suggested after typing "@".
  final List<MentionOption> mentions;

  /// Something the writer should know about the draft before sending.
  final String? Function(String text)? notice;

  /// Offers voice messages, on devices that can record. Gets the uploaded id.
  final Future<void> Function(String voice)? onVoice;

  /// Shown while recording and before sending.
  final String? voiceNotice;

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
  late final _ownsDraft = widget.draft == null;
  late final _draft = widget.draft ?? ComposerDraft();
  TextEditingController get _text => _draft.text;
  List<_Attachment> get _attachments => _draft._attachments;
  bool _sending = false;
  Sticker? _sticker;
  bool _trayOpen = false;
  bool _recording = false;
  final _fallbackFocus = FocusNode();
  FocusNode get _focus => widget.focusNode ?? _fallbackFocus;

  /// The suggestion Enter would take.
  int _choice = 0;

  /// The text for which Escape closed the suggestions.
  String? _dismissed;

  // An "@" that starts a word, and what is typed of the name so far.
  static final _typing = RegExp(r'(^|[^A-Za-z0-9_])@([A-Za-z0-9_]*)$');

  List<MentionOption> _suggestions(TextEditingValue value) {
    final selection = value.selection;
    if (widget.mentions.isEmpty ||
        !selection.isValid ||
        !selection.isCollapsed ||
        value.text == _dismissed) {
      return const [];
    }
    final typed = _typing
        .firstMatch(value.text.substring(0, selection.start))?[2]
        ?.toLowerCase();
    if (typed == null) return const [];
    final found = [
      for (final m in widget.mentions)
        // "@2" finds USX2 as well as "@usx2" does.
        if (m.name.toLowerCase().startsWith(typed) ||
            m.name.replaceAll(RegExp('[^0-9]'), '').startsWith(typed) ||
            (m.label?.toLowerCase().split(' ') ?? const []).any(
              (word) => word.startsWith(typed),
            ))
          m,
    ];
    // Enter must never turn a name typed in full into a longer one.
    final exact = found.indexWhere((m) => m.name.toLowerCase() == typed);
    if (exact > 0) found.insert(0, found.removeAt(exact));
    // Nothing left to complete.
    final complete = found.length == 1 && found[0].name.toLowerCase() == typed;
    return complete ? const [] : found;
  }

  void _mention(MentionOption option) {
    final value = _text.value;
    final cursor = value.selection.start;
    final start = value.text.lastIndexOf('@', cursor - 1);
    final before = value.text.substring(0, start);
    // Replaces the rest of a name in which the cursor stood.
    final after = value.text
        .substring(cursor)
        .replaceFirst(RegExp('^[A-Za-z0-9_]+'), '');
    final direction = '$before$after'.trim().isEmpty
        ? Directionality.of(context)
        : contentDirection('$before$after');
    // The invisible mark keeps "@" in front of the name in Arabic text.
    final mark = direction == TextDirection.rtl ? '\u200E' : '';
    final head = '$before$mark@${option.name} ';
    _text.value = TextEditingValue(
      text: '$head${after.startsWith(' ') ? after.substring(1) : after}',
      selection: TextSelection.collapsed(offset: head.length),
    );
    _choice = 0;
    _focus.requestFocus();
  }

  KeyEventResult _onKey(KeyEvent event) {
    final options = _suggestions(_text.value);
    // While a Chinese word is being composed, keys belong to the keyboard.
    if (options.isEmpty ||
        event is KeyUpEvent ||
        _text.value.composing.isValid) {
      return KeyEventResult.ignored;
    }
    final at = _choice.clamp(0, options.length - 1);
    switch (event.logicalKey) {
      case LogicalKeyboardKey.arrowDown:
        setState(() => _choice = (at + 1) % options.length);
      case LogicalKeyboardKey.arrowUp:
        setState(() => _choice = (at - 1) % options.length);
      case LogicalKeyboardKey.enter || LogicalKeyboardKey.tab:
        _mention(options[at]);
      case LogicalKeyboardKey.escape:
        setState(() => _dismissed = _text.text);
      default:
        return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  @override
  void initState() {
    super.initState();
    _draft.addListener(_redraw);
    _focus.addListener(_onFocus);
  }

  @override
  void didUpdateWidget(Composer old) {
    super.didUpdateWidget(old);
    if (old.focusNode == widget.focusNode) return;
    (old.focusNode ?? _fallbackFocus).removeListener(_onFocus);
    _focus.addListener(_onFocus);
  }

  void _redraw() => setState(() {});

  // The keyboard and the tray take turns: a phone has no room for both.
  void _onFocus() {
    if (_focus.hasFocus && _trayOpen) setState(() => _trayOpen = false);
  }

  void _toggleTray() {
    setState(() => _trayOpen = !_trayOpen);
    _trayOpen ? _focus.unfocus() : _focus.requestFocus();
  }

  @override
  void dispose() {
    _focus.removeListener(_onFocus);
    _fallbackFocus.dispose();
    _draft.removeListener(_redraw);
    if (_ownsDraft) _draft.dispose();
    super.dispose();
  }

  bool get _isEmpty =>
      _text.text.trim().isEmpty && _sticker == null && _attachments.isEmpty;

  /// Not while a photo is on its way, nor after one failed: it would be missing.
  bool get _isReady => !_sending && _attachments.every((a) => a.id != null);

  Future<void> _send() async {
    final text = _text.text.trim();
    final sticker = _sticker;
    if (_isEmpty || !_isReady) return;
    setState(() => _sending = true);
    final photos = [for (final a in _attachments) a.id!];
    final sent = await runAction(
      context,
      () => widget.onSend(text, photos, sticker?.sendAs),
    );
    if (!mounted) return;
    setState(() {
      _sending = false;
      if (sent) {
        _attachments.clear();
        _sticker = null;
        _trayOpen = false;
      }
    });
    // The one used last comes first.
    if (sent && sticker?.file != null) ref.invalidate(myStickersProvider);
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
    item.id = id;
    item.failed = id == null;
    // The composer may have been closed meanwhile, and even opened again.
    if (mounted || !_ownsDraft) _draft._changed();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final photos =
        widget.photos != ComposerPhotos.none &&
        ref.watch(photoDeviceProvider).isSupported;
    final look = ChatThemeScope.colorsOf(context);
    final voice =
        widget.onVoice != null && ref.watch(voiceDeviceProvider).isSupported;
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
        // Not above the open tray: small phones have no room for both.
        if (_sticker case final sticker? when !_trayOpen)
          _ChosenSticker(
            sticker,
            anonymous: widget.stickers == ComposerStickers.anonymous,
            onRemove: _sending ? null : () => setState(() => _sticker = null),
          ),
        if (_recording)
          VoiceRecorder(
            onSend: widget.onVoice!,
            onClose: () => setState(() => _recording = false),
            notice: widget.voiceNotice,
          )
        else
          ValueListenableBuilder(
            valueListenable: _text,
            builder: (context, value, _) => Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_suggestions(value) case final options
                    when options.isNotEmpty)
                  _Suggestions(
                    options,
                    chosen: _choice.clamp(0, options.length - 1),
                    onChosen: _mention,
                  ),
                if (widget.notice?.call(value.text) case final notice?)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                    child: Semantics(
                      liveRegion: true,
                      child: Text(
                        notice,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  ),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    if (photos)
                      _AddPhotos(
                        onAdd: _sending || _attachments.length >= maxPhotos
                            ? null
                            : _add,
                      ),
                    Expanded(
                      child: Focus(
                        canRequestFocus: false,
                        skipTraversal: true,
                        onKeyEvent: (_, event) => _onKey(event),
                        child: TextField(
                          controller: _text,
                          focusNode: _focus,
                          minLines: 1,
                          maxLines: 5,
                          maxLength: widget.maxLength,
                          // Follows the text being typed; empty follows the interface.
                          textDirection: value.text.trim().isEmpty
                              ? null
                              : contentDirection(value.text),
                          decoration: InputDecoration(
                            hintText: widget.hint,
                            // Large letters must not make an empty field huge.
                            hintMaxLines: 2,
                            counterText: '',
                            isDense: widget.pill,
                            suffixIcon: widget.stickers == ComposerStickers.none
                                ? null
                                : IconButton(
                                    tooltip: l.stickers,
                                    isSelected: _trayOpen,
                                    onPressed: _sending ? null : _toggleTray,
                                    icon: const Icon(
                                      Icons.emoji_emotions_outlined,
                                    ),
                                    selectedIcon: const Icon(
                                      Icons.keyboard_outlined,
                                    ),
                                  ),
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
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    // Takes the place of a send button with nothing to send.
                    if (voice && _isEmpty && !_sending)
                      IconButton.filled(
                        tooltip: l.voiceRecord,
                        style: IconButton.styleFrom(
                          minimumSize: const Size.square(48),
                          backgroundColor: look.bubble,
                          foregroundColor: look.onBubble,
                        ),
                        onPressed: () => setState(() => _recording = true),
                        icon: const Icon(Icons.mic_none),
                      )
                    else
                      IconButton.filled(
                        tooltip: widget.sendLabel,
                        style: widget.pill
                            ? IconButton.styleFrom(
                                minimumSize: const Size.square(48),
                                backgroundColor: look.bubble,
                                foregroundColor: look.onBubble,
                              )
                            : null,
                        onPressed: _isEmpty || !_isReady ? null : _send,
                        icon: _sending
                            ? const SizedBox.square(
                                dimension: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            // Mirrors automatically in right-to-left layouts.
                            : const Icon(Icons.send),
                      ),
                  ],
                ),
              ],
            ),
          ),
        if (_trayOpen)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.sm),
            child: StickerTray(
              onChosen: (sticker) => setState(() {
                _sticker = sticker;
                _trayOpen = false;
              }),
            ),
          ),
      ],
    );
  }
}

/// [composer] below [body]. Where the screen is too low for all of the
/// composer, as with very large text, it scrolls.
class WithComposer extends StatelessWidget {
  const WithComposer({super.key, required this.body, required this.composer});
  final Widget body;
  final Widget composer;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, space) => Column(
      children: [
        Expanded(child: body),
        ConstrainedBox(
          constraints: BoxConstraints(maxHeight: space.maxHeight),
          // Outside what scrolls, which would slide behind the tab bar.
          child: SafeArea(
            top: false,
            child: SingleChildScrollView(reverse: true, child: composer),
          ),
        ),
      ],
    ),
  );
}

/// Ready to be sent, alone or with words.
class _ChosenSticker extends StatelessWidget {
  const _ChosenSticker(
    this.sticker, {
    required this.anonymous,
    required this.onRemove,
  });

  final Sticker sticker;
  final bool anonymous;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Row(
        children: [
          StickerView(sticker, size: 72),
          IconButton(
            tooltip: l.stickerTakeOff,
            onPressed: onRemove,
            icon: const Icon(Icons.close, size: 18),
          ),
          if (anonymous && sticker.pack == null)
            Expanded(
              child: Text(
                l.stickerNoticeAnonymous,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
        ],
      ),
    );
  }
}

class _Suggestions extends StatelessWidget {
  const _Suggestions(
    this.options, {
    required this.chosen,
    required this.onChosen,
  });
  final List<MentionOption> options;
  final int chosen;
  final void Function(MentionOption option) onChosen;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Semantics(
        container: true,
        explicitChildNodes: true,
        label: AppLocalizations.of(context).mentionSuggestions,
        // Part of the text field, so tapping a name keeps the keyboard open.
        child: TextFieldTapRegion(
          child: Material(
            color: scheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(12),
            clipBehavior: Clip.antiAlias,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 168),
              child: ListView(
                shrinkWrap: true,
                padding: EdgeInsets.zero,
                children: [
                  for (final (i, option) in options.indexed)
                    ListTile(
                      dense: true,
                      selected: i == chosen,
                      selectedTileColor: scheme.onSurface.withAlpha(20),
                      leading: Icon(
                        Icons.alternate_email,
                        size: 18,
                        color: option.color,
                      ),
                      title: Text(
                        option.label ?? option.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: option.color,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      subtitle: option.label == null
                          ? null
                          : Text(atUsername(option.name)),
                      onTap: () => onChosen(option),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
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
