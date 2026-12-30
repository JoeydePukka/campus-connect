import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../backend/backend_providers.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/theme/app_theme.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../shared/widgets/common.dart';
import '../domain/stickers.dart';
import 'sticker_view.dart';

/// The app's own stickers and the student's, above the text field. Emoji stay
/// on the keyboard.
class StickerTray extends ConsumerStatefulWidget {
  const StickerTray({super.key, required this.onChosen});
  final void Function(Sticker sticker) onChosen;

  @override
  ConsumerState<StickerTray> createState() => _StickerTrayState();
}

class _StickerTrayState extends ConsumerState<StickerTray> {
  bool _mine = false;
  bool _removing = false;

  Future<void> _add() => runAction(context, () async {
    final picked = await ref.read(stickerDeviceProvider).pickSticker();
    if (picked.isEmpty || !mounted) return;
    final picture = picked.first;
    if (picture == null) throw const AppFailure(FailureCode.photoUnreadable);
    final added = await showDialog<bool>(
      context: context,
      builder: (_) => _AddDialog(picture),
    );
    if (added == true) ref.invalidate(myStickersProvider);
  });

  Future<void> _remove(Sticker sticker) async {
    final l = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l.stickerRemoveTitle),
        scrollable: true,
        content: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: AppSpacing.md,
          children: [
            StickerView(sticker, size: 112),
            Text(l.stickerRemoveNote),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l.stickerRemove),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await runAction(
      context,
      () => ref.read(backendProvider).stickers.remove(sticker.sendAs),
    );
    ref.invalidate(myStickersProvider);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final mine = ref.watch(myStickersProvider);
    final hasOwn = mine.value?.isNotEmpty ?? false;
    final removing = _removing && hasOwn;
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: l.stickers,
      child: Material(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: SizedBox(
          // Leaves room for the conversation on a low screen.
          height: math.min(248, MediaQuery.sizeOf(context).height * 0.36),
          child: Column(
            children: [
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
                child: Row(
                  spacing: AppSpacing.sm,
                  children: [
                    ChoiceChip(
                      label: Text(l.stickersPack),
                      selected: !_mine,
                      onSelected: (_) => setState(() => _mine = false),
                    ),
                    ChoiceChip(
                      label: Text(l.stickersMine),
                      selected: _mine,
                      onSelected: (_) => setState(() => _mine = true),
                    ),
                    if (_mine && hasOwn)
                      TextButton(
                        onPressed: () => setState(() => _removing = !_removing),
                        child: Text(removing ? l.stickersDone : l.stickersEdit),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: !_mine
                    ? _grid([
                        for (final key in packStickers)
                          _tile(l, Sticker.pack(key)),
                      ])
                    : AsyncBody(
                        value: mine,
                        onRetry: () => ref.invalidate(myStickersProvider),
                        builder: (own) => _own(l, own, removing),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _own(AppLocalizations l, List<Sticker> own, bool removing) {
    final canAdd = ref.watch(stickerDeviceProvider).isSupported;
    if (own.isEmpty) {
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            spacing: AppSpacing.sm,
            children: [
              Text(
                canAdd ? l.stickersEmpty : l.stickersEmptyHere,
                textAlign: TextAlign.center,
              ),
              if (canAdd)
                FilledButton.tonalIcon(
                  onPressed: _add,
                  icon: const Icon(Icons.add_photo_alternate_outlined),
                  label: Text(l.stickerAdd),
                ),
            ],
          ),
        ),
      );
    }
    return _grid([
      if (canAdd && !removing)
        IconButton.filledTonal(
          tooltip: l.stickerAdd,
          onPressed: _add,
          icon: const Icon(Icons.add),
        ),
      for (final sticker in own) _tile(l, sticker, removing: removing),
    ]);
  }

  Widget _grid(List<Widget> children) => GridView(
    padding: const EdgeInsets.all(AppSpacing.sm),
    gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
      maxCrossAxisExtent: 84,
      mainAxisSpacing: 4,
      crossAxisSpacing: 4,
    ),
    children: children,
  );

  Widget _tile(AppLocalizations l, Sticker sticker, {bool removing = false}) =>
      Semantics(
        key: ValueKey(sticker.sendAs),
        button: true,
        label: removing ? l.stickerRemove : null,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => removing ? _remove(sticker) : widget.onChosen(sticker),
          child: Stack(
            children: [
              Center(child: StickerView(sticker, size: 64)),
              if (removing)
                PositionedDirectional(
                  top: 0,
                  end: 0,
                  child: CircleAvatar(
                    radius: 11,
                    backgroundColor: Theme.of(context).colorScheme.error,
                    foregroundColor: Theme.of(context).colorScheme.onError,
                    child: const Icon(Icons.close, size: 15),
                  ),
                ),
            ],
          ),
        ),
      );
}

/// Shows the picture before it is added. Stays open when that fails, so the
/// same button tries again.
class _AddDialog extends ConsumerStatefulWidget {
  const _AddDialog(this.picture);
  final Uint8List picture;

  @override
  ConsumerState<_AddDialog> createState() => _AddDialogState();
}

class _AddDialogState extends ConsumerState<_AddDialog> {
  bool _adding = false;
  AppFailure? _failure;

  Future<void> _add() async {
    final navigator = Navigator.of(context);
    setState(() {
      _adding = true;
      _failure = null;
    });
    try {
      await ref.read(backendProvider).stickers.add(widget.picture);
      if (mounted) navigator.pop(true);
    } catch (error) {
      debugPrint('$error');
      if (!mounted) return;
      setState(() {
        _adding = false;
        _failure = AppFailure.from(error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l.stickerAddTitle),
      scrollable: true,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: AppSpacing.md,
        children: [
          SizedBox.square(
            dimension: 160,
            child: Image.memory(
              widget.picture,
              fit: BoxFit.contain,
              semanticLabel: l.sticker,
            ),
          ),
          Text(l.stickerAddNote),
          if (_failure case final failure?)
            Semantics(
              liveRegion: true,
              child: Text(
                failure.message(l),
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: _adding ? null : () => Navigator.pop(context, false),
          child: Text(l.cancel),
        ),
        FilledButton(
          onPressed: _adding ? null : _add,
          child: _adding
              ? SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    semanticsLabel: l.stickerAdding,
                  ),
                )
              : Text(_failure == null ? l.stickerAdd : l.retry),
        ),
      ],
    );
  }
}
