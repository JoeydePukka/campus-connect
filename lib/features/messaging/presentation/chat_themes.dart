import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../backend/backend_providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../shared/widgets/common.dart';
import '../../../shared/widgets/warm.dart';
import '../domain/chat_theme.dart';
import 'chat_receipts_providers.dart';

/// By chat, as chosen on this device since the app was opened. It shows at once,
/// before the server has answered.
final _chosenProvider = NotifierProvider<_Chosen, Map<String, ChatTheme>>(
  _Chosen.new,
);

class _Chosen extends Notifier<Map<String, ChatTheme>> {
  @override
  Map<String, ChatTheme> build() {
    ref.watch(currentUserIdProvider);
    return const {};
  }

  Future<void> choose(String chatId, ChatTheme theme) async {
    final before = state[chatId];
    state = {...state, chatId: theme};
    try {
      await ref.read(backendProvider).receipts.setTheme(chatId, theme);
    } catch (_) {
      // Unless another was chosen meanwhile.
      if (ref.mounted && state[chatId] == theme) {
        state = {...state}..remove(chatId);
        if (before != null) state = {...state, chatId: before};
      }
      rethrow;
    }
  }
}

final chatThemeProvider = Provider.family<ChatTheme, String>(
  (ref, chatId) =>
      ref.watch(_chosenProvider)[chatId] ??
      ref.watch(chatSummariesProvider).value?[chatId]?.theme ??
      ChatTheme.campus,
);

/// Gives everything in one chat its colours, and the chat its background.
class ChatThemeScope extends InheritedWidget {
  const ChatThemeScope(this.theme, {super.key, required super.child});
  final ChatTheme theme;

  /// Outside chats, the usual look.
  static ChatTheme of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ChatThemeScope>()?.theme ??
      ChatTheme.campus;

  static ChatColors colorsOf(BuildContext context) =>
      ChatColors.of(of(context), Theme.of(context).brightness);

  @override
  bool updateShouldNotify(ChatThemeScope old) => old.theme != theme;
}

/// The background of a chat.
class ChatGround extends StatelessWidget {
  const ChatGround({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = ChatThemeScope.of(context);
    if (theme == ChatTheme.campus) {
      return WarmGround(AppSection.messages, child: child);
    }
    final colors = ChatThemeScope.colorsOf(context);
    return ColoredBox(
      color: colors.page!,
      child: CustomPaint(
        painter: _Pattern(theme, colors.shade!),
        child: RepaintBoundary(child: child),
      ),
    );
  }
}

/// Large quiet shapes, a different one for each look. Never behind words alone:
/// every word is on a bubble, or readable on both colours.
class _Pattern extends CustomPainter {
  const _Pattern(this.theme, this.color);
  final ChatTheme theme;
  final Color color;

  static const _cell = 72.0;

  @override
  void paint(Canvas canvas, Size size) {
    final fill = Paint()..color = color;
    final line = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;
    canvas
      ..save()
      ..clipRect(Offset.zero & size);
    switch (theme) {
      case ChatTheme.campus:
        break;
      case ChatTheme.ocean:
        for (var y = 24.0; y < size.height + 24; y += 44) {
          final wave = Path()..moveTo(0, y);
          for (var x = 0.0; x < size.width; x += 56) {
            wave
              ..quadraticBezierTo(x + 14, y - 14, x + 28, y)
              ..quadraticBezierTo(x + 42, y + 14, x + 56, y);
          }
          canvas.drawPath(wave, line);
        }
      case ChatTheme.sunset:
        final centre = Offset(size.width / 2, size.height);
        for (var r = 60.0; r < size.longestSide * 1.2; r += 64) {
          canvas.drawCircle(centre, r, line..strokeWidth = 14);
        }
      case ChatTheme.forest ||
          ChatTheme.candy ||
          ChatTheme.lemon ||
          ChatTheme.lagoon ||
          ChatTheme.night:
        var row = 0;
        for (var y = _cell / 2; y < size.height + _cell; y += _cell, row++) {
          var column = 0;
          for (
            var x = row.isEven ? _cell / 2 : 0.0;
            x < size.width + _cell;
            x += _cell, column++
          ) {
            canvas
              ..save()
              ..translate(x, y);
            _shape(canvas, row * 7 + column * 3, fill, line);
            canvas.restore();
          }
        }
    }
    canvas.restore();
  }

  void _shape(Canvas canvas, int turn, Paint fill, Paint line) {
    switch (theme) {
      case ChatTheme.forest:
        canvas.rotate(turn * 0.7);
        canvas.drawPath(
          Path()
            ..moveTo(0, -16)
            ..quadraticBezierTo(15, 0, 0, 16)
            ..quadraticBezierTo(-15, 0, 0, -16),
          fill,
        );
      case ChatTheme.candy:
        canvas.rotate(turn * 0.9);
        turn.isEven
            ? canvas.drawCircle(Offset.zero, 9, fill)
            : canvas.drawLine(const Offset(-9, 0), const Offset(9, 0), line);
      case ChatTheme.lemon:
        canvas.drawCircle(Offset.zero, 11, fill);
      case ChatTheme.lagoon:
        canvas.drawCircle(Offset.zero, turn.isEven ? 16 : 9, line);
      default:
        // Four-pointed stars of two sizes.
        final r = turn.isEven ? 12.0 : 7.0;
        final star = Path()..moveTo(0, -r);
        for (var i = 1; i <= 4; i++) {
          final angle = -math.pi / 2 + i * math.pi / 2;
          star.quadraticBezierTo(
            0,
            0,
            r * math.cos(angle),
            r * math.sin(angle),
          );
        }
        canvas.drawPath(star, fill);
    }
  }

  @override
  bool shouldRepaint(_Pattern old) => old.theme != theme || old.color != color;
}

String _nameOf(AppLocalizations l, ChatTheme theme) => switch (theme) {
  ChatTheme.campus => l.chatThemeCampus,
  ChatTheme.ocean => l.chatThemeOcean,
  ChatTheme.forest => l.chatThemeForest,
  ChatTheme.sunset => l.chatThemeSunset,
  ChatTheme.candy => l.chatThemeCandy,
  ChatTheme.lemon => l.chatThemeLemon,
  ChatTheme.lagoon => l.chatThemeLagoon,
  ChatTheme.night => l.chatThemeNight,
};

/// In a chat's header.
class ChatThemeButton extends ConsumerWidget {
  const ChatThemeButton(this.chatId, {super.key});
  final String chatId;

  @override
  Widget build(BuildContext context, WidgetRef ref) => IconButton(
    tooltip: AppLocalizations.of(context).chatTheme,
    icon: const Icon(Icons.palette_outlined),
    onPressed: () async {
      final now = ref.read(chatThemeProvider(chatId));
      final chosen = await showModalBottomSheet<ChatTheme>(
        context: context,
        // Above the message bar, which would otherwise cover it.
        useRootNavigator: true,
        showDragHandle: true,
        isScrollControlled: true,
        useSafeArea: true,
        builder: (_) => _Picker(now),
      );
      if (chosen == null || chosen == now || !context.mounted) return;
      await runAction(
        context,
        () => ref.read(_chosenProvider.notifier).choose(chatId, chosen),
      );
    },
  );
}

class _Picker extends StatelessWidget {
  const _Picker(this.now);
  final ChatTheme now;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          0,
          AppSpacing.md,
          AppSpacing.lg,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: AppSpacing.sm,
          children: [
            Text(l.chatTheme, style: text.titleLarge),
            Text(l.chatThemeInfo, textAlign: TextAlign.center),
            const SizedBox(height: AppSpacing.xs),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.md,
              children: [
                for (final theme in ChatTheme.values)
                  _Choice(theme, chosen: theme == now),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// A small picture of a chat in this look, and its name.
class _Choice extends StatelessWidget {
  const _Choice(this.theme, {required this.chosen});
  final ChatTheme theme;
  final bool chosen;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final name = _nameOf(AppLocalizations.of(context), theme);
    final colors = ChatColors.of(theme, Theme.of(context).brightness);
    Widget bubble(Color color, AlignmentGeometry side, double width) => Align(
      alignment: side,
      child: Container(
        width: width,
        height: 18,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(9),
        ),
      ),
    );
    return Semantics(
      button: true,
      selected: chosen,
      label: name,
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => Navigator.pop(context, theme),
        child: SizedBox(
          width: 82,
          child: Column(
            spacing: AppSpacing.xs,
            children: [
              Container(
                height: 104,
                foregroundDecoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: chosen ? scheme.onSurface : scheme.outlineVariant,
                    width: chosen ? 3 : 1,
                  ),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: ChatThemeScope(
                    theme,
                    child: ChatGround(
                      child: Padding(
                        padding: const EdgeInsets.all(10),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          spacing: 6,
                          children: [
                            if (chosen)
                              Expanded(
                                child: Icon(
                                  Icons.check_circle,
                                  color: scheme.onSurface,
                                ),
                              ),
                            bubble(
                              scheme.surfaceContainerHighest,
                              AlignmentDirectional.centerStart,
                              38,
                            ),
                            bubble(
                              colors.bubble,
                              AlignmentDirectional.centerEnd,
                              44,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Text(
                name,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.labelMedium
                    ?.copyWith(fontWeight: chosen ? FontWeight.w700 : null),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
