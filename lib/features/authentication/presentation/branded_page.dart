import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/config/app_config.dart';
import '../../../core/theme/app_theme.dart';
import '../../../l10n/generated/app_localizations.dart';

/// The first pages a visitor sees: students behind the welcome, and the
/// content on a solid card, so that forms stay as readable as elsewhere.
class BrandedPage extends StatelessWidget {
  const BrandedPage({super.key, required this.children});
  final List<Widget> children;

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
                WelcomePhoto(ground: ground, free: free),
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
          : _Stacked(window: window, ground: ground, card: card),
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
  });
  final Size window;
  final Color ground;
  final Widget card;

  @override
  Widget build(BuildContext context) {
    final height = math.max(window.height * 0.36, 190.0);
    return SingleChildScrollView(
      child: Stack(
        children: [
          SizedBox(
            height: height,
            width: double.infinity,
            child: WelcomePhoto(ground: ground),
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

/// Three classmates, fading into [ground]. If the photo cannot be loaded the
/// plain ground is left, on which everything is just as readable.
class WelcomePhoto extends StatelessWidget {
  const WelcomePhoto({super.key, required this.ground, this.free});
  final Color ground;

  /// The width beside the card. Null when the photo has the full width.
  final double? free;

  static const _aspect = 2.0;

  /// Where the photo goes in [box]: it always covers the box, and whole faces
  /// are in the part that can be seen.
  static Rect place(Size box, {double? free, bool rtl = false}) {
    final width = math.max(box.height * _aspect, box.width);
    // Parts of the photo's width: the two on the left, the two on the right,
    // or all three.
    final double centre;
    if (free != null) {
      centre = rtl ? 0.685 : 0.375;
    } else {
      centre = box.width >= width * 0.81 ? 0.535 : 0.685;
    }
    final seen = free ?? box.width;
    final target = free != null && rtl ? box.width - seen / 2 : seen / 2;
    final left = (target - centre * width).clamp(box.width - width, 0.0);
    final height = width / _aspect;
    // The faces are a little below the middle.
    return Rect.fromLTWH(left, (box.height - height) * 0.55, width, height);
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: LayoutBuilder(
      builder: (context, space) {
        final rect = place(
          space.biggest,
          free: free,
          rtl: Directionality.of(context) == TextDirection.rtl,
        );
        return ClipRect(
          child: Stack(
            children: [
              Positioned.fromRect(
                rect: rect,
                child: Image.asset(
                  'assets/welcome/friends.webp',
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => const SizedBox.shrink(),
                ),
              ),
              Positioned.fill(
                child: DecoratedBox(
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
              ),
            ],
          ),
        );
      },
    ),
  );
}
