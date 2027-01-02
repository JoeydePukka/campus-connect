import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/text/text_language.dart';
import '../../core/theme/app_theme.dart';
import '../../features/messaging/domain/chat_receipts.dart';
import '../../features/messaging/presentation/chat_themes.dart';
import '../../features/photos/domain/photos.dart';
import '../../features/photos/presentation/photo_grid.dart';
import '../../features/profile/presentation/person_picture.dart';
import '../../features/translation/presentation/translatable_text.dart';
import '../../features/translation/presentation/translate_action.dart';
import '../../features/voice/domain/voice.dart';
import '../../features/voice/presentation/voice_player.dart';
import '../../features/voice/presentation/voice_tile.dart';
import '../../l10n/generated/app_localizations.dart';
import '../models/content.dart';
import '../models/person.dart';
import 'common.dart';
import 'composer.dart';
import 'hold_menu.dart';
import 'message_ticks.dart';
import 'text_and_time.dart';
import 'warm.dart';

/// Who wrote a message in a group. [person] is null behind an alias.
typedef ChatSender = ({String name, Person? person});

/// One message as shown on screen, whether from a named, an alias or a group
/// chat. Only groups give the [sender].
typedef ChatLine = ({
  String id,
  UserContent content,
  DateTime sentAt,
  bool mine,
  ChatSender? sender,
  String? replyTo,
  List<Photo> photos,
  VoiceNote? voice,
});

/// Oldest first by the server's time, each message once. Equal times are
/// settled by id, so the order never depends on how messages arrived.
List<ChatLine> arrangeMessages(Iterable<ChatLine> lines) =>
    {for (final line in lines) line.id: line}.values.toList()..sort((a, b) {
      final byTime = a.sentAt.compareTo(b.sentAt);
      return byTime != 0 ? byTime : a.id.compareTo(b.id);
    });

/// [convert] applied to what was loaded, also during a refresh. whenData would
/// drop the messages then: the list would vanish and lose its place each time.
AsyncValue<List<ChatLine>> chatLines<T>(
  AsyncValue<List<T>> messages,
  ChatLine Function(T message) convert,
) => messages.hasValue
    ? AsyncData([...messages.requireValue.map(convert)])
    : messages.whenData((_) => const []);

/// Who the chat is with, in place of a title bar. [onBack] is null where the
/// list of chats is in view.
class ChatHeader extends StatelessWidget {
  const ChatHeader({
    super.key,
    required this.avatar,
    required this.title,
    this.subtitle,
    this.onBack,
    this.trailing,
    this.typing = false,
    this.children = const [],
  });

  final Widget avatar;
  final String title;
  final String? subtitle;
  final VoidCallback? onBack;
  final Widget? trailing;

  /// Shown in place of [subtitle].
  final bool typing;

  /// Further rows below the name.
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.surfaceContainerLow,
      shape: Border(
        bottom: BorderSide(color: theme.colorScheme.outlineVariant),
      ),
      child: SafeArea(
        bottom: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: EdgeInsetsDirectional.fromSTEB(
                onBack == null ? AppSpacing.md : AppSpacing.xs,
                AppSpacing.sm,
                AppSpacing.xs,
                AppSpacing.sm,
              ),
              child: Row(
                children: [
                  if (onBack case final back?) BackButton(onPressed: back),
                  avatar,
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (typing
                                ? AppLocalizations.of(context).typing
                                : subtitle
                            case final subtitle?)
                          Text(
                            subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                      ],
                    ),
                  ),
                  ?trailing,
                ],
              ),
            ),
            ...children,
          ],
        ),
      ),
    );
  }
}

/// Messages, newest at the bottom, and a composer unless [onSend] is null.
class ChatView extends ConsumerStatefulWidget {
  const ChatView({
    super.key,
    required this.messages,
    required this.otherName,
    required this.onRetry,
    required this.onSend,
    this.statusOf,
    this.onRead,
    this.onTyping,
    this.anonymous = false,
    this.voice = true,
    this.inOrder = false,
    this.hint,
    this.draft,
    this.aboveComposer,
    this.inPlaceOfComposer,
    this.onOlder,
    this.actions,
  });

  final AsyncValue<List<ChatLine>> messages;

  /// The other student's name or alias.
  final String otherName;
  final VoidCallback onRetry;
  final Future<void> Function(
    String text,
    List<String> photos,
    String? voice,
    String? replyTo,
  )?
  onSend;

  /// Between aliases: warns that a photo or a voice can show who someone is.
  final bool anonymous;

  /// Offers voice messages.
  final bool voice;

  /// The messages come in the order to show them. For times that are only to the
  /// minute, which cannot give the order.
  final bool inOrder;
  final String? hint;

  /// Kept by the caller, who must dispose it. Without one, the draft goes when
  /// the chat is closed.
  final ComposerDraft? draft;

  /// As whom the reader writes.
  final Widget? aboveComposer;

  /// What has to be read before writing.
  final Widget? inPlaceOfComposer;

  /// Loads the messages before the first. Null when there are none.
  final Future<void> Function()? onOlder;

  /// More to do with a message, after copying.
  final List<({IconData icon, String label, VoidCallback run})> Function(
    ChatLine line,
  )?
  actions;

  /// How far a message of the reader's own, sent at this time, has come.
  final MessageStatus Function(DateTime sentAt)? statusOf;

  /// Called with the newest message of the other student once it is in front of
  /// the reader: the app in the foreground, this page showing, at the newest.
  final Future<void> Function(String messageId)? onRead;

  /// Called when the reader starts to write, now and then while they go on, and
  /// when they stop, send or leave.
  final Future<void> Function({required bool typing})? onTyping;

  @override
  ConsumerState<ChatView> createState() => _ChatViewState();
}

class _ChatViewState extends ConsumerState<ChatView> {
  final _composer = FocusNode();
  late final _ownsDraft = widget.draft == null;
  late final _draft = widget.draft ?? ComposerDraft();
  String _written = '';
  bool _saidTyping = false;
  Timer? _nextTyping;
  final _scroll = ScrollController();
  final _keys = <String, GlobalKey>{};
  late List<ChatLine> _lines = _arranged();
  ChatLine? _replyTo;
  String? _highlighted;
  Timer? _highlight;
  bool _awayFromNewest = false;
  String? _read;
  late final AppLifecycleListener _lifecycle;
  late final VoicePlayer _player;

  /// True for the one layout in which newer messages first appear.
  bool _arrived = false;

  List<ChatLine> _arranged() {
    final messages = widget.messages.value ?? const <ChatLine>[];
    return widget.inOrder ? messages : arrangeMessages(messages);
  }

  void _checkRead() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!mounted || widget.onRead == null || _awayFromNewest) return;
    final state = WidgetsBinding.instance.lifecycleState;
    if (state != null && state != AppLifecycleState.resumed) return;
    // Off while another section of the app is showing.
    if (!TickerMode.valuesOf(context).enabled) return;
    final newest = _lines.where((line) => !line.mine).lastOrNull?.id;
    if (newest == null || newest == _read) return;
    _read = newest;
    unawaited(
      widget.onRead!(newest).catchError((Object e) {
        // Tried again with the next message or return to the chat.
        if (_read == newest) _read = null;
        debugPrint('mark read: ${e.runtimeType}');
      }),
    );
  });

  void _onText() {
    final text = _draft.text.text.trim();
    if (text == _written) return; // Only the cursor moved.
    _written = text;
    if (text.isEmpty) return _stopTyping();
    if (_nextTyping?.isActive ?? false) return;
    _nextTyping = Timer(const Duration(seconds: 4), () {});
    _tellTyping(true);
  }

  void _stopTyping() {
    _nextTyping?.cancel();
    if (_saidTyping) _tellTyping(false);
  }

  void _tellTyping(bool typing) {
    final tell = widget.onTyping;
    if (tell == null) return;
    _saidTyping = typing;
    // Not worth an error: it ends by itself, and the message is what counts.
    unawaited(
      tell(typing: typing)
          .catchError((Object e) => debugPrint('typing: ${e.runtimeType}')),
    );
  }

  @override
  void initState() {
    super.initState();
    _draft.text.addListener(_onText);
    _composer.addListener(() {
      if (!_composer.hasFocus) _stopTyping();
    });
    _player = ref.read(voicePlayerProvider.notifier);
    _lifecycle = AppLifecycleListener(
      onResume: _checkRead,
      onHide: _stopTyping,
    );
    _scroll.addListener(() {
      final away = _scroll.offset > _KeepPlace.nearNewest;
      if (away != _awayFromNewest) setState(() => _awayFromNewest = away);
      if (!_awayFromNewest) _checkRead();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Called again when this page is shown or hidden.
    if (!TickerMode.valuesOf(context).enabled) _stopTyping();
    _checkRead();
  }

  @override
  void didUpdateWidget(ChatView old) {
    super.didUpdateWidget(old);
    final before = _lines.lastOrNull?.id;
    _lines = _arranged();
    _keys.removeWhere((id, _) => !_lines.any((line) => line.id == id));
    if (before != null && _lines.lastOrNull?.id != before) {
      _arrived = true;
      WidgetsBinding.instance.addPostFrameCallback((_) => _arrived = false);
    }
    _checkRead();
  }

  @override
  void dispose() {
    _stopTyping();
    _lifecycle.dispose();
    // Not a voice from a chat that is closed. After this frame: widgets being
    // removed must not change what others show.
    scheduleMicrotask(_player.stop);
    _highlight?.cancel();
    _composer.dispose();
    _draft.text.removeListener(_onText);
    if (_ownsDraft) _draft.dispose();
    _scroll.dispose();
    super.dispose();
  }

  String _nameOf(ChatLine line) => line.mine
      ? AppLocalizations.of(context).you
      : line.sender?.name ?? widget.otherName;

  void _reply(ChatLine line) {
    setState(() => _replyTo = line);
    _composer.requestFocus();
  }

  Future<void> _send(String text, List<String> photos, [String? voice]) async {
    _stopTyping();
    await widget.onSend!(text, photos, voice, _replyTo?.id);
    if (!mounted) return;
    setState(() => _replyTo = null);
    _toNewest();
  }

  void _toNewest() {
    if (!_scroll.hasClients) return;
    unawaited(
      _scroll.animateTo(
        0,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      ),
    );
  }

  void _show(String id) {
    final target = _keys[id]?.currentContext;
    if (target == null) return;
    unawaited(
      Scrollable.ensureVisible(
        target,
        alignment: 0.5,
        duration: const Duration(milliseconds: 250),
      ),
    );
    setState(() => _highlighted = id);
    _highlight?.cancel();
    _highlight = Timer(const Duration(milliseconds: 1500), () {
      if (mounted) setState(() => _highlighted = null);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final messages = AsyncBody(
      value: widget.messages,
      onRetry: widget.onRetry,
      builder: (_) => _lines.isEmpty
          ? WarmEmpty(
              AppSection.messages,
              icon: Icons.waving_hand_outlined,
              text: l.emptyMessages,
            )
          : Stack(
              children: [
                _list(),
                if (_awayFromNewest)
                  PositionedDirectional(
                    end: AppSpacing.md,
                    bottom: AppSpacing.sm,
                    child: IconButton.filledTonal(
                      tooltip: l.newestMessages,
                      onPressed: _toNewest,
                      icon: const Icon(Icons.arrow_downward),
                    ),
                  ),
              ],
            ),
    );
    if (widget.onSend == null) return messages;
    return WithComposer(
      body: messages,
      composer: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
        child: widget.inPlaceOfComposer ?? _writing(l),
      ),
    );
  }

  Widget _writing(AppLocalizations l) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      ?widget.aboveComposer,
      Composer(
        pill: true,
        focusNode: _composer,
        draft: _draft,
        hint: widget.hint ?? l.messageHint,
        sendLabel: l.send,
        maxLength: 2000,
        photos: widget.anonymous
            ? ComposerPhotos.anonymous
            : ComposerPhotos.named,
        replyingTo: switch (_replyTo) {
          final line? => _nameOf(line),
          null => null,
        },
        replyingToText: switch (_replyTo) {
          final line? => _preview(l, line),
          null => null,
        },
        onCancelReply: () => setState(() => _replyTo = null),
        onSend: (text, photos, _) => _send(text, photos),
        onVoice: widget.voice ? (voice) => _send('', const [], voice) : null,
        voiceNotice: widget.anonymous ? l.voiceNoticeAnonymous : null,
      ),
    ],
  );

  Widget _quote(
    ChatLine line, {
    required String name,
    String? text,
    VoidCallback? onTap,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final look = ChatThemeScope.colorsOf(context);
    return QuotedMessage(
      name: name,
      text: text,
      onTap: onTap,
      ink: line.mine ? look.onBubble : scheme.onSurface,
      accent: line.mine ? look.onBubble : scheme.secondary,
      shade: line.mine ? 36 : 18,
    );
  }

  // Built whole rather than lazily, so heights are exact: that is what keeps
  // the reader's place and lets a quote lead to its message. Chats load at most
  // 200 messages, groups 50 and then as many as the reader asks for.
  Widget _list() => LayoutBuilder(
    builder: (context, constraints) {
      final byId = {for (final line in _lines) line.id: line};
      return SingleChildScrollView(
        controller: _scroll,
        reverse: true,
        physics: _KeepPlace(() => _arrived),
        padding: const EdgeInsets.all(AppSpacing.md),
        child: ConstrainedBox(
          // A short chat sits at the bottom, by the composer.
          constraints: BoxConstraints(
            minHeight: math.max(0, constraints.maxHeight - AppSpacing.md * 2),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.end,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (widget.onOlder case final older?)
                Center(
                  child: TextButton(
                    onPressed: () => runAction(context, older),
                    child: Text(
                      AppLocalizations.of(context).groupOlderMessages,
                    ),
                  ),
                ),
              for (final (i, line) in _lines.indexed) ...[
                if (i == 0 || !_sameDay(_lines[i - 1], line))
                  DayLabel(line.sentAt),
                Padding(
                  key: _keys.putIfAbsent(line.id, GlobalKey.new),
                  // Messages of one student in a row sit closer together.
                  padding: EdgeInsets.only(
                    top: i == 0 || !_sameDay(_lines[i - 1], line)
                        ? 0
                        : _sameWriter(_lines[i - 1], line)
                        ? 2
                        : 12,
                  ),
                  child: _Bubble(
                    line,
                    // Never the full width, so the side is always clear.
                    maxWidth: (constraints.maxWidth * 0.75).clamp(0, 440),
                    firstInRow:
                        i == 0 ||
                        !_sameWriter(_lines[i - 1], line) ||
                        !_sameDay(_lines[i - 1], line),
                    actions: widget.actions?.call(line) ?? const [],
                    highlighted: line.id == _highlighted,
                    status: line.mine
                        ? widget.statusOf?.call(line.sentAt)
                        : null,
                    lastInRow:
                        i == _lines.length - 1 ||
                        !_sameWriter(line, _lines[i + 1]) ||
                        !_sameDay(line, _lines[i + 1]),
                    quote: switch (byId[line.replyTo]) {
                      final original? => _quote(
                        line,
                        name: _nameOf(original),
                        text: _preview(AppLocalizations.of(context), original),
                        onTap: () => _show(original.id),
                      ),
                      null when line.replyTo != null => _quote(
                        line,
                        name: AppLocalizations.of(context).earlierMessage,
                      ),
                      null => null,
                    },
                    onReply: widget.onSend == null ? null : () => _reply(line),
                  ),
                ),
              ],
            ],
          ),
        ),
      );
    },
  );
}

String _preview(AppLocalizations l, ChatLine line) =>
    contentPreview(l, line.content.text, hasVoice: line.voice != null);

bool _sameWriter(ChatLine a, ChatLine b) =>
    a.mine == b.mine &&
    a.sender?.name == b.sender?.name &&
    a.sender?.person?.id == b.sender?.person?.id;

/// The same colour for a writer each time.
Accent senderAccent(BuildContext context, ChatSender sender) {
  final campus = CampusColors.of(context);
  final all = [
    campus.persimmon,
    campus.violet,
    campus.blue,
    campus.jade,
    campus.lamplight,
    campus.plum,
  ];
  final seed = (sender.person?.id ?? sender.name).codeUnits.fold(
    7,
    (a, b) => (a * 31 + b) & 0xFFFFFF,
  );
  return all[seed % all.length];
}

/// That colour for their name, strong enough for small text on a bubble.
Color senderNameColor(BuildContext context, ChatSender sender) => Color.lerp(
  senderAccent(context, sender).color,
  Theme.of(context).colorScheme.onSurface,
  0.25,
)!;

bool _sameDay(ChatLine a, ChatLine b) =>
    DateUtils.isSameDay(a.sentAt, b.sentAt);

class DayLabel extends StatelessWidget {
  const DayLabel(this.time, {super.key});
  final DateTime time;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 12),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        decoration: ShapeDecoration(
          color: theme.colorScheme.surfaceContainerHigh,
          shape: const StadiumBorder(),
        ),
        child: Text(
          formatDay(context, time),
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}

/// Holds what is being read still when newer messages arrive below it. Near the
/// newest message the list follows them instead.
class _KeepPlace extends ScrollPhysics {
  const _KeepPlace(this.arrived, {super.parent});
  final bool Function() arrived;

  static const nearNewest = 80.0;

  @override
  _KeepPlace applyTo(ScrollPhysics? ancestor) =>
      _KeepPlace(arrived, parent: buildParent(ancestor));

  @override
  double adjustPositionForNewDimensions({
    required ScrollMetrics oldPosition,
    required ScrollMetrics newPosition,
    required bool isScrolling,
    required double velocity,
  }) {
    // Only newPosition has the current offset: oldPosition's dates from the last
    // change of dimensions.
    if (arrived() && newPosition.pixels > nearNewest) {
      return newPosition.pixels +
          newPosition.maxScrollExtent -
          oldPosition.maxScrollExtent;
    }
    return super.adjustPositionForNewDimensions(
      oldPosition: oldPosition,
      newPosition: newPosition,
      isScrolling: isScrolling,
      velocity: velocity,
    );
  }
}

class _Bubble extends ConsumerWidget {
  const _Bubble(
    this.line, {
    required this.maxWidth,
    required this.firstInRow,
    required this.actions,
    required this.highlighted,
    required this.status,
    required this.lastInRow,
    required this.quote,
    required this.onReply,
  });

  final ChatLine line;
  final double maxWidth;

  /// In groups, where the writer's name goes.
  final bool firstInRow;
  final List<({IconData icon, String label, VoidCallback run})> actions;
  final bool highlighted;

  /// Only for the reader's own messages.
  final MessageStatus? status;

  /// The last of several in a row by one student has the pointed corner.
  final bool lastInRow;
  final Widget? quote;
  final VoidCallback? onReply;

  /// Reply, translate and copy, next to the message.
  Future<void> _open(BuildContext context, WidgetRef ref) async {
    final l = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final words = line.content.text.isNotEmpty;
    // Nothing to offer for a photo in a chat that has ended.
    if (!words && onReply == null && actions.isEmpty) return;
    final box = context.findRenderObject()! as RenderBox;
    final overlay =
        Navigator.of(
              context,
              rootNavigator: true,
            ).overlay!.context.findRenderObject()!
            as RenderBox;
    final at = box.localToGlobal(Offset.zero, ancestor: overlay) & box.size;

    PopupMenuItem<VoidCallback> item(
      IconData icon,
      String label,
      VoidCallback action,
    ) => PopupMenuItem(
      value: action,
      child: Row(
        spacing: AppSpacing.sm,
        children: [
          Icon(icon, size: 20),
          Flexible(child: Text(label)),
        ],
      ),
    );

    final action = await showMenu<VoidCallback>(
      context: context,
      useRootNavigator: true,
      position: RelativeRect.fromRect(
        Rect.fromLTWH(at.left, at.bottom, at.width, 0),
        Offset.zero & overlay.size,
      ),
      items: [
        if (onReply case final reply?) item(Icons.reply, l.reply, reply),
        // Your own words need no translating.
        if (!line.mine && words)
          if (translateAction(ref, l, line.content) case final translate?)
            item(Icons.translate, translate.label, translate.run),
        if (words)
          item(Icons.copy, l.copyText, () async {
            await Clipboard.setData(ClipboardData(text: line.content.text));
            messenger.showSnackBar(SnackBar(content: Text(l.textCopied)));
          }),
        for (final more in actions) item(more.icon, more.label, more.run),
      ],
    );
    if (context.mounted) action?.call();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final mine = line.mine;
    final look = ChatThemeScope.colorsOf(context);
    final color = mine ? look.bubble : scheme.surfaceContainerHighest;
    final ink = mine ? look.onBubble : scheme.onSurface;
    const round = Radius.circular(20);
    final corner = lastInRow ? const Radius.circular(5) : round;
    final style = theme.textTheme.bodyMedium?.copyWith(color: ink);
    final shape = BorderRadiusDirectional.only(
      topStart: round,
      topEnd: round,
      bottomStart: mine ? round : corner,
      bottomEnd: mine ? corner : round,
    ).resolve(Directionality.of(context));

    final text = mine
        ? Text(
            line.content.text,
            style: style,
            textDirection: contentDirection(line.content.text),
          )
        : IntrinsicWidth(
            // It fills the width it gets, which would push the time down.
            child: TranslatableText(
              line.content,
              style: style,
              selectable: false,
              offer: false,
            ),
          );
    final quiet = mine ? ink.withAlpha(215) : scheme.onSurfaceVariant;
    final time = Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.end,
      spacing: AppSpacing.xs,
      children: [
        Text(
          formatClock(context, line.sentAt),
          style: theme.textTheme.labelSmall?.copyWith(color: quiet),
        ),
        if (status case final status?)
          MessageTicks(status, color: quiet, readColor: ink, onRead: color),
      ],
    );

    final sender = mine ? null : line.sender;
    final top = <Widget>[
      if (sender != null && firstInRow)
        Text(
          sender.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.labelMedium?.copyWith(
            color: senderNameColor(context, sender),
            fontWeight: FontWeight.w700,
          ),
        ),
      ?quote,
    ];

    final bubble = ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: Builder(
        builder: (context) => Material(
          color: highlighted
              ? Color.alphaBlend(scheme.secondary.withAlpha(90), color)
              : color,
          borderRadius: shape,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onLongPress: () => _open(context, ref),
            // With a mouse or keyboard, a plain click does the same.
            onTap: HoldMenu.replacesSelection
                ? null
                : () => _open(context, ref),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
              child: line.voice != null
                  ? SizedBox(
                      width: 240,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          ...top,
                          VoiceTile(
                            id: line.voice!.id,
                            seconds: line.voice!.seconds,
                            ink: ink,
                          ),
                          time,
                        ],
                      ),
                    )
                  : line.photos.isNotEmpty
                  ? SizedBox(
                      width: 280,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          ...top,
                          _NearbyPhotos(line.photos),
                          const SizedBox(height: AppSpacing.xs),
                          if (line.content.text.isEmpty)
                            time
                          else
                            TextAndTime(text: text, time: time),
                        ],
                      ),
                    )
                  : IntrinsicWidth(
                      child: top.isEmpty
                          ? TextAndTime(text: text, time: time)
                          : Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                ...top,
                                if (quote == null)
                                  TextAndTime(text: text, time: time)
                                else ...[
                                  text,
                                  time,
                                ],
                              ],
                            ),
                    ),
            ),
          ),
        ),
      ),
    );
    return Align(
      alignment: mine
          ? AlignmentDirectional.centerEnd
          : AlignmentDirectional.centerStart,
      child: sender == null
          ? bubble
          : Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              spacing: 6,
              children: [
                SizedBox(
                  width: 28,
                  child: lastInRow ? SenderPicture(sender) : null,
                ),
                Flexible(child: bubble),
              ],
            ),
    );
  }
}

/// A member's picture, or a mask in the colour of their alias.
class SenderPicture extends StatelessWidget {
  const SenderPicture(this.sender, {super.key});
  final ChatSender sender;

  @override
  Widget build(BuildContext context) {
    if (sender.person case final person?) {
      return PersonPicture(person, radius: 14);
    }
    final accent = senderAccent(context, sender);
    return ExcludeSemantics(
      child: CircleAvatar(
        radius: 14,
        backgroundColor: accent.tint,
        foregroundColor: accent.color,
        child: const Icon(Icons.theater_comedy_outlined, size: 16),
      ),
    );
  }
}

/// Downloads photos once they are about a screen away. All messages of a chat are
/// built at once, and nobody should pay for photos they never scroll to.
class _NearbyPhotos extends StatefulWidget {
  const _NearbyPhotos(this.photos);
  final List<Photo> photos;

  @override
  State<_NearbyPhotos> createState() => _NearbyPhotosState();
}

class _NearbyPhotosState extends State<_NearbyPhotos> {
  ScrollPosition? _position;
  bool _near = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_near) return;
    _position?.removeListener(_check);
    _position = Scrollable.of(context).position..addListener(_check);
    WidgetsBinding.instance.addPostFrameCallback((_) => _check());
  }

  void _check() {
    if (!mounted || _near) return;
    final box = context.findRenderObject()! as RenderBox;
    final view =
        Scrollable.of(context).context.findRenderObject()! as RenderBox;
    if (!box.hasSize || !view.hasSize) return;
    final top = box.localToGlobal(Offset.zero, ancestor: view).dy;
    final screen = view.size.height;
    if (top + box.size.height < -screen || top > screen * 2) return;
    _position?.removeListener(_check);
    setState(() => _near = true);
  }

  @override
  void dispose() {
    _position?.removeListener(_check);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      PhotoGrid(widget.photos, inPost: true, load: _near);
}

/// The message being answered. Tapping it shows the original.
class QuotedMessage extends StatelessWidget {
  const QuotedMessage({
    super.key,
    required this.name,
    required this.ink,
    required this.accent,
    this.shade = 18,
    this.maxLines = 1,
    this.text,
    this.onTap,
  });
  final String name;

  /// The colour of [text], and, thinned by [shade], of the background.
  final Color ink;
  final int shade;

  /// The colour of [name].
  final Color accent;
  final int maxLines;
  final String? text;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Ink(
          decoration: BoxDecoration(
            color: ink.withAlpha(shade),
            borderRadius: BorderRadius.circular(8),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: accent,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (text case final text?)
                Text(
                  text.replaceAll(RegExp(r'\s+'), ' '),
                  maxLines: maxLines,
                  overflow: TextOverflow.ellipsis,
                  textDirection: contentDirection(text),
                  style: theme.textTheme.bodySmall?.copyWith(color: ink),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
