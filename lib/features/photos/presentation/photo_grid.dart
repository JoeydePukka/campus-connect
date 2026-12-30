import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../domain/photos.dart';
import 'photo_providers.dart';

/// The photos of one item. Tapping one opens it full screen.
class PhotoGrid extends StatelessWidget {
  const PhotoGrid(
    this.photos, {
    super.key,
    this.inPost = false,
    this.load = true,
  });
  final List<Photo> photos;

  /// Posts give a photo the whole width beside the votes. Comments keep theirs
  /// small.
  final bool inPost;

  /// Whether to download them yet. The space they take is the same.
  final bool load;

  void _open(BuildContext context, int at) =>
      showDialog<void>(context: context, builder: (_) => _Viewer(photos, at));

  @override
  Widget build(BuildContext context) {
    if (photos.isEmpty) return const SizedBox.shrink();
    final l = AppLocalizations.of(context);
    // Only a tall photo on a low, wide screen ends up narrower than the post.
    final maxHeight = inPost
        ? math.max(360.0, MediaQuery.sizeOf(context).height * 0.75)
        : 360.0;

    Widget tile(int i) => Semantics(
      // Its own item for screen readers, not part of the text around it.
      container: true,
      button: true,
      image: true,
      label: l.photoNumber(i + 1, photos.length),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: () => _open(context, i),
          child: load
              ? _PhotoImage(photos[i], fit: BoxFit.cover)
              : ColoredBox(
                  color: Theme.of(context).colorScheme.surfaceContainerHighest,
                  child: const SizedBox.expand(),
                ),
        ),
      ),
    );

    return Padding(
      padding: EdgeInsetsDirectional.only(
        top: AppSpacing.sm,
        end: inPost ? 0 : 8,
      ),
      child: photos.length == 1
          // Very tall or wide photos are cropped here and whole when opened.
          ? Align(
              alignment: AlignmentDirectional.centerStart,
              child: ConstrainedBox(
                constraints: BoxConstraints(maxHeight: maxHeight),
                child: AspectRatio(
                  aspectRatio: (photos[0].width / photos[0].height).clamp(
                    0.75,
                    2,
                  ),
                  child: tile(0),
                ),
              ),
            )
          : Column(
              spacing: AppSpacing.xs,
              children: [
                for (var i = 0; i < photos.length; i += 2)
                  Row(
                    spacing: AppSpacing.xs,
                    children: [
                      for (final at in [i, i + 1])
                        Expanded(
                          child: at < photos.length
                              ? AspectRatio(aspectRatio: 1, child: tile(at))
                              : const SizedBox.shrink(),
                        ),
                    ],
                  ),
              ],
            ),
    );
  }
}

class _PhotoImage extends ConsumerWidget {
  const _PhotoImage(this.photo, {required this.fit});
  final Photo photo;
  final BoxFit fit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = Theme.of(context).colorScheme;
    return switch (ref.watch(photoBytesProvider(photo.id))) {
      AsyncValue(hasValue: true, :final value?) => Image.memory(
        value,
        fit: fit,
        gaplessPlayback: true,
        excludeFromSemantics: true,
      ),
      AsyncValue(hasError: true, isLoading: false) => ColoredBox(
        color: colors.surfaceContainerHighest,
        child: Center(
          child: IconButton(
            tooltip: AppLocalizations.of(context).retry,
            onPressed: () => ref.invalidate(photoBytesProvider(photo.id)),
            icon: const Icon(Icons.refresh),
          ),
        ),
      ),
      _ => ColoredBox(
        color: colors.surfaceContainerHighest,
        child: const SizedBox.expand(),
      ),
    };
  }
}

class _Viewer extends StatefulWidget {
  const _Viewer(this.photos, this.start);
  final List<Photo> photos;
  final int start;

  @override
  State<_Viewer> createState() => _ViewerState();
}

class _ViewerState extends State<_Viewer> {
  late final _pages = PageController(initialPage: widget.start);
  late int _at = widget.start;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _go(int step) => _pages.animateToPage(
    _at + step,
    duration: const Duration(milliseconds: 200),
    curve: Curves.easeOut,
  );

  @override
  Widget build(BuildContext context) {
    final words = MaterialLocalizations.of(context);
    final count = widget.photos.length;
    return Dialog.fullscreen(
      child: Column(
        children: [
          Row(
            children: [
              const CloseButton(),
              const Spacer(),
              if (count > 1) ...[
                IconButton(
                  tooltip: words.previousPageTooltip,
                  onPressed: _at > 0 ? () => _go(-1) : null,
                  icon: const Icon(Icons.chevron_left),
                ),
                Text(AppLocalizations.of(context).photoNumber(_at + 1, count)),
                IconButton(
                  tooltip: words.nextPageTooltip,
                  onPressed: _at < count - 1 ? () => _go(1) : null,
                  icon: const Icon(Icons.chevron_right),
                ),
              ],
            ],
          ),
          Expanded(
            child: PageView(
              controller: _pages,
              onPageChanged: (at) => setState(() => _at = at),
              children: [
                for (final photo in widget.photos)
                  InteractiveViewer(
                    maxScale: 5,
                    child: _PhotoImage(photo, fit: BoxFit.contain),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
