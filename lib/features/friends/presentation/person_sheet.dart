import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../backend/backend_providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../shared/models/person.dart';
import '../../../shared/widgets/common.dart';
import '../../messaging/presentation/messaging_providers.dart';
import '../../safety/presentation/safety_menu.dart';
import '../../profile/domain/profile_repository.dart';
import '../../translation/presentation/translatable_text.dart';
import '../../profile/presentation/interests.dart';
import '../../profile/presentation/person_picture.dart';
import '../domain/friends_repository.dart';
import 'friends_providers.dart';

Future<void> addFriend(
  BuildContext context,
  WidgetRef ref,
  Person person,
) async {
  final l = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final friends = ref.read(friendsRepositoryProvider);
  if (await runAction(context, () => friends.sendRequest(person.id))) {
    messenger.showSnackBar(
      SnackBar(content: Text(l.friendRequestSent(person.name))),
    );
    if (context.mounted) ref.invalidate(friendsProvider);
  }
}

Future<void> messagePerson(
  BuildContext context,
  WidgetRef ref,
  Person person,
) async {
  final messaging = ref.read(messagingRepositoryProvider);
  String? id;
  await runAction(context, () async {
    id = await messaging.requestConversation(person.id);
  });
  if (id == null || !context.mounted) return;
  ref.invalidate(conversationsProvider);
  context.go('/messages/$id');
}

enum _Action { message, add, requests, block }

/// Opened by tapping a student's name. Close friends also see the biography
/// and the interests.
Future<void> showPersonSheet(
  BuildContext context,
  WidgetRef ref,
  Person person, {
  VoidCallback? onBlocked,
}) async {
  ref.invalidate(friendsProvider);
  final action = await showModalBottomSheet<_Action>(
    context: context,
    // Above the message bar, which would otherwise cover the buttons.
    useRootNavigator: true,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (_) => _PersonSheet(person),
  );
  if (action == null || !context.mounted) return;
  switch (action) {
    case _Action.message:
      await messagePerson(context, ref, person);
    case _Action.add:
      await addFriend(context, ref, person);
    case _Action.requests:
      context.go('/profile/friends');
    case _Action.block:
      await blockPerson(context, ref, person, onBlocked);
  }
}

final _profileProvider = FutureProvider.autoDispose.family<Profile, String>((
  ref,
  id,
) {
  ref.watch(currentUserIdProvider);
  return ref.watch(backendProvider).profiles.fetchProfile(id);
});

class _PersonSheet extends ConsumerWidget {
  const _PersonSheet(this.person);
  final Person person;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);

    List<Widget> friendship(FriendsOverview overview) {
      if (overview.friends.any((f) => f.person.id == person.id)) {
        return [
          Text(l.alreadyFriends, textAlign: TextAlign.center),
          AsyncBody(
            value: ref.watch(_profileProvider(person.id)),
            onRetry: () => ref.invalidate(_profileProvider(person.id)),
            builder: (profile) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpacing.md,
              children: [
                if (profile.biography.text.trim().isNotEmpty)
                  TranslatableText(profile.biography),
                if (profile.interests.isNotEmpty)
                  InterestChips(profile.interests),
              ],
            ),
          ),
        ];
      }
      if (overview.outgoing.any((r) => r.person.id == person.id)) {
        return [
          Text(l.requestPending(person.name), textAlign: TextAlign.center),
        ];
      }
      if (overview.incoming.any((r) => r.person.id == person.id)) {
        return [
          FilledButton(
            onPressed: () => Navigator.pop(context, _Action.requests),
            child: Text(l.friendsIncoming),
          ),
        ];
      }
      return [
        FilledButton.icon(
          onPressed: () => Navigator.pop(context, _Action.add),
          icon: const Icon(Icons.person_add_alt),
          label: Text(l.addFriend),
        ),
      ];
    }

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpacing.md,
          children: [
            Center(child: PersonPicture(person, radius: 28)),
            Text(
              person.name,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            if (person.username case final username?)
              Text(atUsername(username), textAlign: TextAlign.center),
            AsyncBody(
              value: ref.watch(friendsProvider),
              onRetry: () => ref.invalidate(friendsProvider),
              builder: (overview) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: AppSpacing.md,
                children: friendship(overview),
              ),
            ),
            OutlinedButton.icon(
              onPressed: () => Navigator.pop(context, _Action.message),
              icon: const Icon(Icons.chat_outlined),
              label: Text(l.messageAuthor),
            ),
            TextButton.icon(
              onPressed: () => Navigator.pop(context, _Action.block),
              icon: const Icon(Icons.block),
              label: Text(l.block(person.name)),
            ),
          ],
        ),
      ),
    );
  }
}
