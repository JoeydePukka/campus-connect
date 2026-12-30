import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../backend/backend_providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../shared/models/person.dart';
import '../../../shared/widgets/common.dart';
import '../../campus_feed/presentation/feed_providers.dart';
import '../../translation/presentation/translatable_text.dart';
import '../domain/profile_repository.dart';
import 'edit_profile.dart';
import 'person_picture.dart';
import '../../../shared/widgets/app_header.dart';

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
    final theme = Theme.of(context);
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
      body: ContentWidth(
        child: AsyncBody(
          value: ref.watch(myProfileProvider),
          onRetry: () => ref.invalidate(myProfileProvider),
          builder: (profile) => ListView(
            padding: pagePadding(context),
            children: [
              Row(
                spacing: AppSpacing.md,
                children: [
                  PersonPicture(profile.person, radius: 36),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          profile.person.name,
                          style: theme.textTheme.headlineSmall,
                        ),
                        if (profile.person.username case final username?)
                          Text(
                            atUsername(username),
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              // Shortcuts sit right under the name so they are always on the
              // first screen, even on a 320px-wide phone.
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  FilledButton.icon(
                    onPressed: () => _editProfile(context, ref, profile.person),
                    icon: const Icon(Icons.edit_outlined, size: 18),
                    label: Text(l.editProfile),
                  ),
                  FilledButton.tonalIcon(
                    onPressed: () => context.go('/profile/activity'),
                    icon: const Icon(Icons.history, size: 18),
                    label: Text(l.activityTitle),
                  ),
                  FilledButton.tonalIcon(
                    onPressed: () => context.go('/profile/friends'),
                    icon: const Icon(Icons.group_outlined, size: 18),
                    label: Text(l.friendsTitle),
                  ),
                  FilledButton.tonalIcon(
                    onPressed: () => context.go('/profile/settings'),
                    icon: const Icon(Icons.settings_outlined, size: 18),
                    label: Text(l.settingsTitle),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),
              Text(l.bio, style: theme.textTheme.titleMedium),
              const SizedBox(height: AppSpacing.sm),
              if (profile.biography.text.isEmpty)
                Text(l.bioEmpty)
              else
                TranslatableText(profile.biography),
              const SizedBox(height: AppSpacing.md),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () =>
                          _edit(context, ref, profile.biography.text),
                      icon: const Icon(Icons.edit_outlined, size: 18),
                      label: Text(l.editBio),
                    ),
                  ],
                ),
              ),
            ],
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
