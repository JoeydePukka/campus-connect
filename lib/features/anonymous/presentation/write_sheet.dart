import 'package:material_ui/material_ui.dart';

import '../../../core/responsive/breakpoints.dart';
import '../../../core/theme/app_theme.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../shared/widgets/composer.dart';

/// Starts a discussion from anywhere in the feed. Shrinks to a plus while the
/// reader scrolls down, so that it covers less.
class WriteButton extends StatelessWidget {
  const WriteButton({super.key, required this.wide, required this.onPressed});
  final bool wide;
  final VoidCallback onPressed;

  static const height = 56.0;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = CampusColors.of(context).bell;
    final still = MediaQuery.disableAnimationsOf(context);
    return Semantics(
      button: true,
      label: l.anonymousHint,
      excludeSemantics: true,
      onTap: onPressed,
      child: Tooltip(
        message: l.anonymousHint,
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
                              l.newDiscussion,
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
      builder: (_) => _WriteSheet(draft, onSend),
    ) ??
    false;

class _WriteSheet extends StatefulWidget {
  const _WriteSheet(this.draft, this.onSend);
  final ComposerDraft draft;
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
                                l.newDiscussion,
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
                        hint: l.anonymousHint,
                        sendLabel: l.publish,
                        maxLength: 2000,
                        photos: ComposerPhotos.anonymous,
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
