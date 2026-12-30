import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../backend/backend_providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/models/person.dart';
import '../../../shared/widgets/common.dart';

/// Kept while the app is open, so scrolling back does not download again.
final avatarBytesProvider = FutureProvider.family<Uint8List, String>((ref, id) {
  ref.watch(currentUserIdProvider);
  return ref.watch(backendProvider).profiles.downloadAvatar(id);
});

/// A student's profile picture, or their initial. Never use it for an alias:
/// aliases have no [Person], and that keeps pictures out of anonymous pages.
class PersonPicture extends ConsumerWidget {
  const PersonPicture(this.person, {super.key, this.radius = 20, this.on});
  final Person person;
  final double radius;
  final PostColors? on;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final initial = PersonAvatar(person.name, radius: radius, on: on);
    final id = person.avatar;
    final bytes = id == null ? null : ref.watch(avatarBytesProvider(id)).value;
    return bytes == null ? initial : RoundPicture(bytes, radius, initial);
  }
}

class RoundPicture extends StatelessWidget {
  const RoundPicture(this.bytes, this.radius, this.fallback, {super.key});
  final Uint8List bytes;
  final double radius;

  /// When the picture cannot be opened.
  final Widget fallback;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: ClipOval(
      child: Image.memory(
        bytes,
        width: radius * 2,
        height: radius * 2,
        // Pictures are 512 px wide, far more than most places need.
        cacheWidth: (radius * 2 * MediaQuery.devicePixelRatioOf(context))
            .ceil(),
        fit: BoxFit.cover,
        gaplessPlayback: true,
        errorBuilder: (_, _, _) => fallback,
      ),
    ),
  );
}
