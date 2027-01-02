import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../backend/backend_providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../shared/models/content.dart';
import '../../../shared/models/person.dart';
import '../../../shared/widgets/common.dart';
import '../../campus_feed/presentation/feed_providers.dart';
import '../../friends/domain/friends_repository.dart';
import '../../friends/presentation/friends_providers.dart';
import '../../translation/presentation/translatable_text.dart';
import '../domain/interest.dart';
import '../domain/profile_repository.dart';
import 'edit_profile.dart';
import 'interests.dart';
import 'person_picture.dart';
import '../../../shared/widgets/app_header.dart';
import '../../../shared/widgets/warm.dart';

final myProfileProvider = FutureProvider<Profile>((ref) async {
  final id = ref.watch(currentUserIdProvider);
  // Signed out: the router is already leaving this screen.
  if (id == null) return Future.any([]);
  return ref.watch(backendProvider).profiles.fetchProfile(id);
});

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppHeader(
        section: AppSection.profile,
        title: l.profileTitle,
        actions: [
          IconButton(
            tooltip: l.settingsTitle,
            onPressed: () => context.go('/profile/settings'),
            icon: const Icon(Icons.settings_outlined),
          ),
        ],
      ),
      body: WarmGround(
        AppSection.profile,
        child: ContentWidth(
          child: AsyncBody(
            value: ref.watch(myProfileProvider),
            onRetry: () => ref.invalidate(myProfileProvider),
            builder: (profile) => ListView(
              padding: pagePadding(context),
              children: [
                _Hero(
                  profile.person,
                  onEdit: () => _editProfile(context, ref, profile.person),
                ),
                const SizedBox(height: 12),
                _Shortcuts(friends: ref.watch(friendsProvider).value),
                const SizedBox(height: 12),
                _About(
                  profile.biography,
                  onEdit: () => _edit(context, ref, profile.biography.text),
                ),
                const SizedBox(height: 12),
                _Interests(
                  profile.interests,
                  onEdit: () => _editInterests(context, ref, profile.interests),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _editProfile(
    BuildContext context,
    WidgetRef ref,
    Person person,
  ) async {
    if (!await showEditProfile(context, person) || !context.mounted) return;
    ref
      ..invalidate(myProfileProvider)
      // Posts show the name and the picture.
      ..invalidate(postsProvider);
  }

  Future<void> _editInterests(
    BuildContext context,
    WidgetRef ref,
    List<Interest> current,
  ) async {
    final profiles = ref.read(backendProvider).profiles;
    final chosen = await chooseInterests(context, current);
    if (chosen == null || !context.mounted) return;
    if (await runAction(context, () => profiles.updateInterests(chosen))) {
      ref.invalidate(myProfileProvider);
    }
  }

  Future<void> _edit(BuildContext context, WidgetRef ref, String text) async {
    final profiles = ref.read(backendProvider).profiles;
    final result = await showDialog<String>(
      context: context,
      builder: (_) => _BioDialog(text),
    );
    if (result == null || !context.mounted) return;
    if (await runAction(context, () => profiles.updateBiography(result))) {
      ref.invalidate(myProfileProvider);
    }
  }
}

class _Interests extends StatelessWidget {
  const _Interests(this.interests, {required this.onEdit});
  final List<Interest> interests;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.surfaceContainerLow,
      shape: AppShapes.card,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 12,
          children: [
            Row(
              spacing: AppSpacing.sm,
              children: [
                Icon(
                  Icons.interests_outlined,
                  size: 20,
                  color: CampusColors.of(context).plum.color,
                ),
                Expanded(
                  child: Text(
                    l.interests,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            if (interests.isEmpty)
              Text(l.interestsEmpty)
            else
              InterestChips(interests),
            OutlinedButton.icon(
              onPressed: onEdit,
              icon: const Icon(Icons.edit_outlined, size: 18),
              label: Text(l.editInterests),
            ),
          ],
        ),
      ),
    );
  }
}

/// Who this is, on a banner in the student's own colour. The colour comes from
/// the account's id and is used nowhere else, so it links nothing they write.
class _Hero extends StatelessWidget {
  const _Hero(this.person, {required this.onEdit});
  final Person person;
  final VoidCallback onEdit;

  static const _banner = 92.0;
  static const _picture = 48.0;
  static const _ring = 5.0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final surface = theme.colorScheme.surfaceContainerLow;
    final colors = CampusColors.of(context).forPost(person.id);
    return Material(
      color: surface,
      shape: AppShapes.card,
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          Stack(
            alignment: Alignment.bottomCenter,
            children: [
              Padding(
                padding: const EdgeInsets.only(bottom: _picture + _ring),
                child: CustomPaint(
                  painter: _Confetti(colors, Directionality.of(context)),
                  size: const Size(double.infinity, _banner),
                ),
              ),
              CircleAvatar(
                radius: _picture + _ring,
                backgroundColor: surface,
                child: PersonPicture(person, radius: _picture),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 18),
            child: Column(
              children: [
                Text(
                  person.name,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (person.username case final username?)
                  Text(
                    atUsername(username),
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: onEdit,
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  label: Text(AppLocalizations.of(context).editProfile),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Confetti extends CustomPainter {
  const _Confetti(this.colors, this.direction);
  final PostColors colors;
  final TextDirection direction;

  /// From the start edge and the top, as parts of the banner, and the radius.
  static const _dots = [
    (0.06, 0.95, 0.62, 0.16),
    (0.24, 0.22, 0.16, 0.34),
    (0.38, 0.72, 0.07, 0.5),
    (0.66, 0.2, 0.09, 0.5),
    (0.78, 0.62, 0.2, 0.26),
    (0.97, 0.05, 0.7, 0.16),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..clipRect(Offset.zero & size)
      ..drawColor(colors.background, BlendMode.srcOver);
    for (final (x, y, radius, alpha) in _dots) {
      canvas.drawCircle(
        Offset(
          size.width * (direction == TextDirection.ltr ? x : 1 - x),
          size.height * y,
        ),
        size.height * radius,
        Paint()..color = colors.foreground.withValues(alpha: alpha),
      );
    }
  }

  @override
  bool shouldRepaint(_Confetti old) =>
      old.colors != colors || old.direction != direction;
}

/// Activity and close friends, side by side where the words have room.
class _Shortcuts extends StatelessWidget {
  const _Shortcuts({required this.friends});

  /// Null until loaded: the cards work without it.
  final FriendsOverview? friends;

  static const _roomy = 340.0;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final colors = CampusColors.of(context);
    final waiting = friends?.incoming.length ?? 0;
    final cards = [
      _Shortcut(
        icon: Icons.history,
        accent: colors.persimmon,
        title: l.activityTitle,
        onTap: () => context.go('/profile/activity'),
      ),
      _Shortcut(
        icon: Icons.group_outlined,
        accent: colors.violet,
        title: l.friendsTitle,
        count: friends?.friends.length,
        note: waiting == 0
            ? null
            : '${l.friendsIncoming}: ${formatNumber(context, waiting)}',
        onTap: () => context.go('/profile/friends'),
      ),
    ];
    return LayoutBuilder(
      builder: (context, space) {
        // Large text needs more room for the same words.
        final needed = MediaQuery.textScalerOf(context).scale(_roomy);
        if (space.maxWidth < needed) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: cards,
          );
        }
        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [for (final card in cards) Expanded(child: card)],
          ),
        );
      },
    );
  }
}

class _Shortcut extends StatelessWidget {
  const _Shortcut({
    required this.icon,
    required this.accent,
    required this.title,
    required this.onTap,
    this.count,
    this.note,
  });

  final IconData icon;
  final Accent accent;
  final String title;
  final VoidCallback onTap;
  final int? count;
  final String? note;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ink = theme.colorScheme.onSurface;
    return Material(
      color: accent.tint,
      shape: AppShapes.card,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 4,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 20,
                    backgroundColor: accent.color,
                    foregroundColor: accent.tint,
                    child: Icon(icon, size: 22),
                  ),
                  const Spacer(),
                  if (count case final count?)
                    Text(
                      formatNumber(context, count),
                      style: theme.textTheme.headlineSmall?.copyWith(
                        color: accent.color,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                title,
                style: theme.textTheme.titleMedium?.copyWith(
                  color: ink,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (note case final note?)
                Text(
                  note,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: accent.color,
                    fontWeight: FontWeight.w700,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _About extends StatelessWidget {
  const _About(this.biography, {required this.onEdit});
  final UserContent biography;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final accent = CampusColors.of(context).lamplight;
    return Material(
      color: accent.tint,
      shape: AppShapes.card,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: AppSpacing.sm,
          children: [
            Row(
              spacing: AppSpacing.sm,
              children: [
                Icon(Icons.waving_hand_outlined, size: 20, color: accent.color),
                Expanded(
                  child: Text(
                    l.bio,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            if (biography.text.isEmpty)
              Text(l.bioEmpty)
            else
              TranslatableText(biography),
            OutlinedButton.icon(
              onPressed: onEdit,
              icon: const Icon(Icons.edit_outlined, size: 18),
              label: Text(l.editBio),
            ),
          ],
        ),
      ),
    );
  }
}

class _BioDialog extends StatefulWidget {
  const _BioDialog(this.initial);
  final String initial;

  @override
  State<_BioDialog> createState() => _BioDialogState();
}

class _BioDialogState extends State<_BioDialog> {
  late final _text = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l.editBio),
      content: TextField(
        controller: _text,
        autofocus: true,
        minLines: 3,
        maxLines: 6,
        maxLength: 500,
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _text.text.trim()),
          child: Text(l.save),
        ),
      ],
    );
  }
}
