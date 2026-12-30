import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../backend/backend_providers.dart';
import '../../../backend/photos/photo_device_stub.dart'
    if (dart.library.js_interop) '../../../backend/photos/photo_device_web.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../domain/stickers.dart';

final stickerDeviceProvider = Provider<StickerDevice>(
  (ref) => createStickerDevice(),
);

final myStickersProvider = FutureProvider<List<Sticker>>((ref) {
  ref.watch(currentUserIdProvider);
  return ref.watch(backendProvider).stickers.fetchMine();
});

/// Kept while the app is open, so scrolling back does not download again.
final stickerBytesProvider = FutureProvider.family<Uint8List, StickerFile>((
  ref,
  file,
) {
  ref.watch(currentUserIdProvider);
  return ref.watch(backendProvider).stickers.open(file);
});

/// What a sticker shows, for people who cannot see it.
String stickerName(AppLocalizations l, Sticker sticker) =>
    switch (sticker.pack) {
      'hello' => l.stickerHello,
      'thanks' => l.stickerThanks,
      'haha' => l.stickerHaha,
      'love' => l.stickerLove,
      'cry' => l.stickerCry,
      'wow' => l.stickerWow,
      'cheer' => l.stickerCheer,
      'shy' => l.stickerShy,
      'sleepy' => l.stickerSleepy,
      'study' => l.stickerStudy,
      'noodles' => l.stickerNoodles,
      'tea' => l.stickerTea,
      _ => l.sticker,
    };

/// A sticker as large as fits in a square of [size].
class StickerView extends ConsumerWidget {
  const StickerView(this.sticker, {super.key, this.size = 128});
  final Sticker sticker;
  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    // Also for one from a newer pack than this version of the app has.
    final missing = Center(
      child: Icon(
        Icons.emoji_emotions_outlined,
        size: size / 2,
        color: scheme.onSurfaceVariant,
      ),
    );
    final file = sticker.file;
    final Widget picture;
    if (file == null) {
      picture = Image.asset(
        'assets/stickers/${sticker.pack}.png',
        excludeFromSemantics: true,
        errorBuilder: (_, _, _) => missing,
      );
    } else {
      picture = switch (ref.watch(stickerBytesProvider(file))) {
        AsyncValue(hasValue: true, :final value?) => Image.memory(
          value,
          fit: BoxFit.contain,
          gaplessPlayback: true,
          excludeFromSemantics: true,
          errorBuilder: (_, _, _) => missing,
        ),
        AsyncValue(hasError: true, isLoading: false) => Center(
          child: IconButton(
            tooltip: l.retry,
            onPressed: () => ref.invalidate(stickerBytesProvider(file)),
            icon: const Icon(Icons.refresh),
          ),
        ),
        _ => DecoratedBox(
          decoration: BoxDecoration(
            color: scheme.onSurface.withAlpha(20),
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      };
    }
    final ratio = sticker.width / sticker.height;
    return Semantics(
      container: true,
      image: true,
      label: sticker.pack == null
          ? l.sticker
          : '${l.sticker}: ${stickerName(l, sticker)}',
      child: SizedBox(
        width: ratio >= 1 ? size : size * ratio,
        height: ratio >= 1 ? size / ratio : size,
        child: picture,
      ),
    );
  }
}
