import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/localization/preferences_controller.dart';
import '../../core/text/text_language.dart';
import '../../core/theme/app_theme.dart';
import '../../features/translation/models/translation.dart';
import '../../features/translation/presentation/translatable_text.dart';
import '../../features/translation/presentation/translation_controller.dart';
import '../../l10n/generated/app_localizations.dart';
import '../models/content.dart';
import 'common.dart';
import 'composer.dart';
import 'hold_menu.dart';

/// One message as shown on screen, whether from a named or an alias chat.
typedef ChatLine = ({
  String id,
  UserContent content,
  DateTime sentAt,
  bool mine,
  String? replyTo,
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

/// Messages, newest at the bottom, and a composer unless [onSend] is null.
class ChatView extends StatefulWidget {
  const ChatView({
    super.key,
    required this.messages,
    required this.otherName,
    required this.onRetry,
    required this.onSend,
  });

  final AsyncValue<List<ChatLine>> messages;

  /// The other student's name or alias.
  final String otherName;
  final VoidCallback onRetry;
  final Future<void> Function(String text, String? replyTo)? onSend;

  @override
  State<ChatView> createState() => _ChatViewState();
}

class _ChatViewState extends State<ChatView> {
  final _composer = FocusNode();
  final _scroll = ScrollController();
  final _keys = <String, GlobalKey>{};
  late List<ChatLine> _lines = _arranged();
  ChatLine? _replyTo;
  String? _highlighted;
  Timer? _highlight;
  bool _awayFromNewest = false;

  /// True for the one layout in which newer messages first appear.
  bool _arrived = false;

  List<ChatLine> _arranged() =>
      arrangeMessages(widget.messages.value ?? const []);

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      final away = _scroll.offset > _KeepPlace.nearNewest;
      if (away != _awayFromNewest) setState(() => _awayFromNewest = away);
    });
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
  }

  @override
  void dispose() {
    _highlight?.cancel();
    _composer.dispose();
    _scroll.dispose();
    super.dispose();
  }

  String _nameOf(ChatLine line) =>
      line.mine ? AppLocalizations.of(context).you : widget.otherName;

  void _reply(ChatLine line) {
    setState(() => _replyTo = line);
    _composer.requestFocus();
  }

  Future<void> _send(String text) async {
    await widget.onSend!(text, _replyTo?.id);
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
    return Column(
      children: [
        Expanded(
          child: AsyncBody(
            value: widget.messages,
            onRetry: widget.onRetry,
            builder: (_) => _lines.isEmpty
                ? SingleChildScrollView(
                    child: EmptyState(
                      icon: Icons.waving_hand_outlined,
                      text: l.emptyMessages,
                    ),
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
          ),
        ),
        if (widget.onSend != null)
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: Composer(
                focusNode: _composer,
                hint: l.messageHint,
                sendLabel: l.send,
                maxLength: 2000,
                replyingTo: switch (_replyTo) {
                  final line? => _nameOf(line),
                  null => null,
                },
                replyingToText: _replyTo?.content.text,
                onCancelReply: () => setState(() => _replyTo = null),
                onSend: (text, _) => _send(text),
              ),
            ),
          ),
      ],
    );
  }

  // Built whole rather than lazily, so heights are exact: that is what keeps
  // the reader's place and lets a quote lead to its message. Both kinds of chat
  // load at most 200 messages.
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
              for (final (i, line) in _lines.indexed)
                Padding(
                  key: _keys.putIfAbsent(line.id, GlobalKey.new),
                  // Messages of one student in a row sit closer together.
                  padding: EdgeInsets.only(
                    top: i == 0
                        ? 0
                        : _lines[i - 1].mine == line.mine
                        ? 3
                        : 10,
                  ),
                  child: _Bubble(
                    line,
                    // Never the full width, so the side is always clear.
                    maxWidth: (constraints.maxWidth * 0.75).clamp(0, 440),
                    highlighted: line.id == _highlighted,
                    quote: switch (byId[line.replyTo]) {
                      final original? => _Quote(
                        name: _nameOf(original),
                        text: original.content.text,
                        onTap: () => _show(original.id),
                      ),
                      null when line.replyTo != null => _Quote(
                        name: AppLocalizations.of(context).earlierMessage,
                      ),
                      null => null,
                    },
                    onReply: widget.onSend == null ? null : () => _reply(line),
                  ),
                ),
            ],
          ),
        ),
      );
    },
  );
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
    required this.highlighted,
    required this.quote,
    required this.onReply,
  });

  final ChatLine line;
  final double maxWidth;
  final bool highlighted;
  final Widget? quote;
  final VoidCallback? onReply;

  /// Reply, translate and copy, next to the message.
  Future<void> _open(BuildContext context, WidgetRef ref) async {
    final l = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final target = ref.read(languageProvider);
    final translation = translationControllerProvider(line.content.ref);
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
        if (!line.mine)
          ?switch (ref.read(translation)) {
            ShowingTranslation(
              translation: Translation(alreadyInTarget: false),
            ) =>
              item(
                Icons.translate,
                l.showOriginal,
                () => ref.read(translation.notifier).showOriginal(),
              ),
            ShowingOriginal(ready: _?) => item(
              Icons.translate,
              l.seeTranslation,
              () => ref.read(translation.notifier).showTranslation(),
            ),
            _
                when ref
                    .read(translationServiceProvider)
                    .canOffer(line.content, target) =>
              item(
                Icons.translate,
                l.translateTo(target.nameIn(l)),
                () => ref.read(translation.notifier).translate(line.content),
              ),
            _ => null,
          },
        item(Icons.copy, l.copyText, () async {
          await Clipboard.setData(ClipboardData(text: line.content.text));
          messenger.showSnackBar(SnackBar(content: Text(l.textCopied)));
        }),
      ],
    );
    if (context.mounted) action?.call();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final mine = line.mine;
    final color = mine ? scheme.primaryContainer : scheme.surfaceContainerHigh;
    final ink = mine ? scheme.onPrimaryContainer : scheme.onSurface;
    const round = Radius.circular(14);
    final style = theme.textTheme.bodyMedium?.copyWith(color: ink);
    final shape = BorderRadiusDirectional.only(
      topStart: round,
      topEnd: round,
      bottomStart: mine ? round : const Radius.circular(4),
      bottomEnd: mine ? const Radius.circular(4) : round,
    ).resolve(Directionality.of(context));

    return Align(
      alignment: mine
          ? AlignmentDirectional.centerEnd
          : AlignmentDirectional.centerStart,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: Builder(
          builder: (context) => Material(
            color: highlighted
                ? Color.alphaBlend(scheme.primary.withAlpha(90), color)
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
                padding: const EdgeInsets.fromLTRB(10, 6, 10, 5),
                child: IntrinsicWidth(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ?quote,
                      if (mine)
                        Text(
                          line.content.text,
                          style: style,
                          textDirection: contentDirection(line.content.text),
                        )
                      else
                        TranslatableText(
                          line.content,
                          style: style,
                          selectable: false,
                          offer: false,
                        ),
                      Text(
                        formatTimestamp(context, line.sentAt),
                        textAlign: TextAlign.end,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: mine
                              ? scheme.onPrimaryContainer
                              : scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The message being answered. Tapping it shows the original.
class _Quote extends StatelessWidget {
  const _Quote({required this.name, this.text, this.onTap});
  final String name;
  final String? text;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsetsDirectional.only(start: 8),
          decoration: BoxDecoration(
            border: BorderDirectional(
              start: BorderSide(color: theme.colorScheme.secondary, width: 3),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: theme.colorScheme.secondary,
                ),
              ),
              if (text case final text?)
                Text(
                  text.replaceAll(RegExp(r'\s+'), ' '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textDirection: contentDirection(text),
                  style: theme.textTheme.bodySmall,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
