import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/responsive/breakpoints.dart';
import '../../core/theme/app_theme.dart';
import '../../l10n/generated/app_localizations.dart';
import 'common.dart';
import 'composer.dart';

/// A feed with a [WriteButton] that stays in reach however far the reader has
/// scrolled. After publishing, the feed returns to the top, where the new entry
/// is.
class WithWriteButton extends StatefulWidget {
  const WithWriteButton({
    super.key,
    required this.label,
    required this.hint,
    required this.photos,
    required this.onSend,
    required this.builder,
  });

  /// On the button and above the writing field.
  final String label;

  /// In the empty writing field. Also what the button is called aloud.
  final String hint;
  final ComposerPhotos photos;
  final Future<void> Function(String text, List<String> photos) onSend;

  /// Builds the list with the controller it is given. The list needs
  /// [WriteButton.height] more room at its end.
  final Widget Function(ScrollController scroll) builder;

  @override
  State<WithWriteButton> createState() => _WithWriteButtonState();
}

class _WithWriteButtonState extends State<WithWriteButton> {
  final _scroll = ScrollController();
  final _draft = ComposerDraft();
  bool _wide = true;

  @override
  void dispose() {
    _scroll.dispose();
    _draft.dispose();
    super.dispose();
  }

  Future<void> _write() async {
    final sent = await showWriteSheet(
      context,
      draft: _draft,
      title: widget.label,
      hint: widget.hint,
      photos: widget.photos,
      onSend: widget.onSend,
    );
    if (sent && mounted && _scroll.hasClients) {
      setState(() => _wide = true);
      _scroll.jumpTo(0);
      // A long list corrects its offset while laying out posts it had dropped.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _scroll.hasClients) _scroll.jumpTo(0);
      });
    }
  }

  bool _onScroll(UserScrollNotification scroll) {
    final wide = switch (scroll.direction) {
      ScrollDirection.reverse => false,
      ScrollDirection.forward => true,
      ScrollDirection.idle => _wide,
    };
    if (scroll.metrics.axis == Axis.vertical && wide != _wide) {
      setState(() => _wide = wide);
    }
    return false;
  }

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      Positioned.fill(
        child: NotificationListener<UserScrollNotification>(
          onNotification: _onScroll,
          child: ContentWidth(child: widget.builder(_scroll)),
        ),
      ),
      Align(
        alignment: Alignment.bottomCenter,
        child: Padding(
          // Above the tab bar, whose height arrives as padding.
          padding: EdgeInsets.only(
            bottom: MediaQuery.paddingOf(context).bottom + 12,
          ),
          child: WriteButton(
            wide: _wide,
            label: widget.label,
            hint: widget.hint,
            onPressed: _write,
          ),
        ),
      ),
    ],
  );
}

/// Shrinks to a plus while the reader scrolls down, so that it covers less.
class WriteButton extends StatelessWidget {
  const WriteButton({
    super.key,
    required this.wide,
    required this.label,
    required this.hint,
    required this.onPressed,
  });
  final bool wide;
  final String label;
  final String hint;
  final VoidCallback onPressed;

  static const height = 56.0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = CampusColors.of(context).bell;
    final still = MediaQuery.disableAnimationsOf(context);
    return Semantics(
      button: true,
      label: hint,
      excludeSemantics: true,
      onTap: onPressed,
      child: Tooltip(
        message: hint,
        child: Material(
          color: colors.tint,
          elevation: 6,
          shadowColor: const Color(0x99130F24),
          // The edge keeps it apart from a post of the same colour.
          shape: StadiumBorder(
            side: BorderSide(color: theme.colorScheme.surface, width: 3),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onPressed,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minWidth: height,
                minHeight: height,
              ),
              child: AnimatedSize(
                duration: still
                    ? Duration.zero
                    : const Duration(milliseconds: 180),
                curve: Curves.easeOut,
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: wide ? 20 : 14),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: 8,
                    children: [
                      Icon(Icons.add_rounded, size: 28, color: colors.color),
                      if (wide)
                        // Shrinks when large letters leave too little room.
                        Flexible(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              label,
                              style: theme.textTheme.titleSmall?.copyWith(
                                color: colors.color,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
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

/// Opens the composer over the feed. Returns whether something was published;
/// otherwise [draft] still holds what was written.
Future<bool> showWriteSheet(
  BuildContext context, {
  required ComposerDraft draft,
  required String title,
  required String hint,
  required ComposerPhotos photos,
  required Future<void> Function(String text, List<String> photos) onSend,
}) async =>
    await showModalBottomSheet<bool>(
      context: context,
      useRootNavigator: true, // Over the tab bar, too.
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      elevation: 0,
      constraints: const BoxConstraints(maxWidth: Breakpoints.contentMaxWidth),
      builder: (_) => _WriteSheet(
        draft: draft,
        title: title,
        hint: hint,
        photos: photos,
        onSend: onSend,
      ),
    ) ??
    false;

class _WriteSheet extends StatefulWidget {
  const _WriteSheet({
    required this.draft,
    required this.title,
    required this.hint,
    required this.photos,
    required this.onSend,
  });
  final ComposerDraft draft;
  final String title;
  final String hint;
  final ComposerPhotos photos;
  final Future<void> Function(String text, List<String> photos) onSend;

  @override
  State<_WriteSheet> createState() => _WriteSheetState();
}

class _WriteSheetState extends State<_WriteSheet> {
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focus.requestFocus();
    });
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  Future<void> _send(String text, List<String> photos) async {
    await widget.onSend(text, photos);
    widget.draft.clear();
    if (mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    // With a messenger of its own, an error shows above the sheet, not behind.
    return Padding(
      padding: EdgeInsets.only(bottom: keyboard),
      child: MediaQuery.removeViewInsets(
        context: context,
        removeBottom: true,
        child: ScaffoldMessenger(
          child: Scaffold(
            backgroundColor: Colors.transparent,
            body: GestureDetector(
              behavior: HitTestBehavior.opaque,
              excludeFromSemantics: true, // There is a close button.
              onTap: () => Navigator.pop(context),
              child: const SizedBox.expand(),
            ),
            bottomNavigationBar: Material(
              color: theme.colorScheme.surface,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(28),
              ),
              clipBehavior: Clip.antiAlias,
              child: SafeArea(
                top: false,
                child: SingleChildScrollView(
                  // Where it is too tall, the field shows rather than the title.
                  reverse: true,
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Semantics(
                              header: true,
                              child: Text(
                                widget.title,
                                style: theme.textTheme.titleLarge,
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: MaterialLocalizations.of(context)
                                .closeButtonTooltip,
                            onPressed: () => Navigator.pop(context),
                            icon: const Icon(Icons.close),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Composer(
                        hint: widget.hint,
                        sendLabel: l.publish,
                        maxLength: 2000,
                        photos: widget.photos,
                        draft: widget.draft,
                        focusNode: _focus,
                        onSend: (text, photos, _) => _send(text, photos),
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
