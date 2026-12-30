import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/config/app_config.dart';
import '../../../core/theme/app_theme.dart';
import '../../../l10n/generated/app_localizations.dart';

/// The first pages a visitor sees: students behind the welcome, and the
/// content on a solid card, so that forms stay as readable as elsewhere.
class BrandedPage extends StatelessWidget {
  const BrandedPage({super.key, required this.children, this.step});
  final List<Widget> children;

  /// Another photo comes when this changes.
  final Object? step;

  static const _card = 420.0;
  static const _gap = AppSpacing.lg;

  @override
  Widget build(BuildContext context) {
    final ground = CampusColors.of(context).section(AppSection.anonymous).shade;
    final card = Material(
      color: Theme.of(context).colorScheme.surfaceContainerLow,
      shape: AppShapes.card,
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ...children,
            const SizedBox(height: AppSpacing.md),
            Text(
              AppLocalizations.of(context).unofficialNotice,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
    // The whole window, not what the keyboard leaves of it: the photo must not
    // jump when someone starts typing.
    final window = MediaQuery.sizeOf(context);
    final free = window.width - _card - _gap * 2;
    // Beside the card there must be room for two whole faces.
    final beside = window.width >= 1000 && free >= window.height * 0.92;
    return Scaffold(
      backgroundColor: ground,
      body: beside
          ? Stack(
              fit: StackFit.expand,
              children: [
                WelcomePhoto(ground: ground, free: free, step: step),
                SafeArea(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      const Expanded(
                        child: Padding(
                          padding: EdgeInsets.all(40),
                          child: _Welcome(),
                        ),
                      ),
                      SizedBox(
                        width: _card + _gap * 2,
                        child: Center(
                          child: SingleChildScrollView(
                            padding: const EdgeInsets.all(_gap),
                            child: card,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            )
          : _Stacked(window: window, ground: ground, card: card, step: step),
    );
  }
}

/// Phones and tablets: the photo reaches the top edge and scrolls away with
/// the page.
class _Stacked extends StatelessWidget {
  const _Stacked({
    required this.window,
    required this.ground,
    required this.card,
    this.step,
  });
  final Size window;
  final Color ground;
  final Widget card;
  final Object? step;

  @override
  Widget build(BuildContext context) {
    final height = math.max(window.height * 0.36, 190.0);
    return SingleChildScrollView(
      child: Stack(
        children: [
          SizedBox(
            height: height,
            width: double.infinity,
            child: WelcomePhoto(ground: ground, step: step),
          ),
          SafeArea(
            top: false,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: BrandedPage._card + 32,
                ),
                child: Padding(
                  padding: EdgeInsets.fromLTRB(16, height - 12, 16, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 4),
                        child: _Welcome(),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      card,
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Welcome extends StatelessWidget {
  const _Welcome();

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    const color = Colors.white;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      spacing: AppSpacing.xs,
      children: [
        Text(
          '${AppConfig.appName} · ${AppConfig.campusCode}',
          style: text.titleMedium?.copyWith(
            color: color,
            fontWeight: FontWeight.w700,
          ),
        ),
        Semantics(
          header: true,
          child: Text(
            l.welcomeHeadline,
            style: text.headlineMedium?.copyWith(
              color: color,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        Text(l.tagline, style: text.bodyLarge?.copyWith(color: color)),
      ],
    );
  }
}

/// A group photo of classmates.
@immutable
class WelcomeSlide {
  const WelcomeSlide(this.name, this.faces, {this.focus = 0.55});
  final String name;

  /// Where each face is, from left to right, as parts of the photo's width.
  final List<(double, double)> faces;

  /// Which part of the height matters most, when some of it has to go.
  final double focus;

  AssetImage get image => AssetImage('assets/welcome/$name.webp');

  /// All are twice as wide as high.
  static const _aspect = 2.0;

  static const all = [
    WelcomeSlide('friends', [(0.17, 0.31), (0.45, 0.59), (0.78, 0.92)]),
    WelcomeSlide('scarves', [(0.24, 0.37), (0.6, 0.74)], focus: 0.4),
    WelcomeSlide('wall', [
      (0.18, 0.29),
      (0.46, 0.57),
      (0.59, 0.69),
      (0.84, 0.94),
    ]),
    WelcomeSlide('lunch', [(0.17, 0.26), (0.47, 0.64)], focus: 0.45),
  ];

  /// Where the photo goes in [box], so that as many whole faces as possible are
  /// in the part that can be seen: everything, or the [free] width beside the
  /// card.
  Rect place(Size box, {double? free, bool rtl = false}) {
    final seen = free ?? box.width;
    final from = free != null && rtl ? box.width - seen : 0.0;
    final width = math.max(box.height * _aspect, seen);
    final height = width / _aspect;
    var best = (count: -1, left: from);
    for (var a = 0; a < faces.length; a++) {
      for (var b = a; b < faces.length; b++) {
        final centre = (faces[a].$1 + faces[b].$2) / 2;
        final left = (from + seen / 2 - centre * width).clamp(
          from + seen - width,
          from,
        );
        final count = faces
            .where(
              (f) =>
                  left + f.$1 * width >= from &&
                  left + f.$2 * width <= from + seen,
            )
            .length;
        // Of equal ones the first beside the card, and the last on phones and
        // in Arabic.
        if (count > best.count ||
            (count == best.count && (free == null || rtl))) {
          best = (count: count, left: left);
        }
      }
    }
    return Rect.fromLTWH(
      best.left,
      (box.height - height) * focus,
      width,
      height,
    );
  }
}

/// Classmates, fading into [ground]. A new photo comes every few seconds, and
/// with every page or form. One that cannot be loaded is left out; without any,
/// the plain ground is just as readable.
class WelcomePhoto extends StatefulWidget {
  const WelcomePhoto({super.key, required this.ground, this.free, this.step});
  final Color ground;

  /// The width beside the card. Null when the photo has the full width.
  final double? free;

  /// The next photo comes when this changes.
  final Object? step;

  static const every = Duration(seconds: 6);

  @override
  State<WelcomePhoto> createState() => WelcomePhotoState();
}

class WelcomePhotoState extends State<WelcomePhoto> {
  /// Kept between pages, so that each one opens with another photo.
  static int _next = 0;

  late int _now;
  Timer? _timer;
  bool _loading = false;

  @visibleForTesting
  WelcomeSlide get slide => WelcomeSlide.all[_now];

  @visibleForTesting
  static void restart() => _next = 0;

  @override
  void initState() {
    super.initState();
    _now = _next;
    _next = (_now + 1) % WelcomeSlide.all.length;
    _wait();
  }

  @override
  void didUpdateWidget(WelcomePhoto oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.step != widget.step) unawaited(_advance());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _wait() {
    _timer?.cancel();
    _timer = Timer.periodic(WelcomePhoto.every, (_) {
      // Nothing moves while someone types, or for those who asked for less
      // movement.
      final typing =
          FocusManager.instance.primaryFocus?.context
              ?.findAncestorWidgetOfExactType<EditableText>() !=
          null;
      if (!typing && !MediaQuery.disableAnimationsOf(context)) {
        unawaited(_advance());
      }
    });
  }

  /// Shows the next photo once it is there, never an empty space.
  Future<void> _advance() async {
    if (_loading) return;
    _loading = true;
    final next = _next;
    _next = (next + 1) % WelcomeSlide.all.length;
    var worked = true;
    await precacheImage(
      WelcomeSlide.all[next].image,
      context,
      onError: (_, _) => worked = false,
    );
    _loading = false;
    if (!mounted || !worked) return;
    setState(() => _now = next);
    _wait();
  }

  @override
  Widget build(BuildContext context) {
    final ground = widget.ground;
    final free = widget.free;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final clear = ground.withValues(alpha: 0);
    return ExcludeSemantics(
      child: LayoutBuilder(
        builder: (context, space) => ClipRect(
          child: Stack(
            fit: StackFit.expand,
            children: [
              AnimatedSwitcher(
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : const Duration(milliseconds: 900),
                // The old photo stays solid below the new one.
                switchOutCurve: const Threshold(0),
                layoutBuilder: (now, before) =>
                    Stack(fit: StackFit.expand, children: [...before, ?now]),
                child: _Slide(
                  slide.place(space.biggest, free: free, rtl: rtl),
                  slide,
                  key: ValueKey(_now),
                ),
              ),
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      ground.withValues(alpha: 0.12),
                      ground.withValues(alpha: 0.12),
                      ground.withValues(alpha: free == null ? 1 : 0.94),
                    ],
                    stops: [0, free == null ? 0.7 : 0.55, 1],
                  ),
                ),
              ),
              // Towards the card, the photo ends in the plain ground.
              if (free != null)
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: AlignmentDirectional.centerStart,
                      end: AlignmentDirectional.centerEnd,
                      colors: [clear, clear, ground],
                      stops: [
                        0,
                        (free - 72) / space.maxWidth,
                        free / space.maxWidth,
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Slide extends StatelessWidget {
  const _Slide(this.rect, this.slide, {super.key});
  final Rect rect;
  final WelcomeSlide slide;

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      Positioned.fromRect(
        rect: rect,
        child: Image(
          image: slide.image,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => const SizedBox.shrink(),
        ),
      ),
    ],
  );
}
