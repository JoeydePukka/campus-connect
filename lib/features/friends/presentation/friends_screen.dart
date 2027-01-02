import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../shared/models/person.dart';
import '../../../shared/widgets/common.dart';
import 'friends_providers.dart';
import 'person_sheet.dart';
import '../../../shared/widgets/app_header.dart';
import '../../profile/presentation/person_picture.dart';

/// Incoming requests, sent requests and friends, in three separate sections.
class FriendsScreen extends ConsumerWidget {
  const FriendsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final repository = ref.read(friendsRepositoryProvider);

    Future<void> act(Future<void> Function() action) async {
      if (await runAction(context, action)) ref.invalidate(friendsProvider);
    }

    Widget section(String title, List<Widget> children) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: AppSpacing.md),
          child: Text(title, style: theme.textTheme.titleMedium),
        ),
        ...children,
      ],
    );

    return Scaffold(
      appBar: AppHeader(
        section: AppSection.profile,
        title: l.friendsTitle,
        leading: BackButton(onPressed: () => context.go('/profile')),
        actions: [
          IconButton(
            tooltip: l.searchAddFriend,
            onPressed: () => context.go('/profile/friends/search'),
            icon: const Icon(Icons.person_add_alt),
          ),
        ],
      ),
      body: ContentWidth(
        child: AsyncBody(
          value: ref.watch(friendsProvider),
          onRetry: () => ref.invalidate(friendsProvider),
          builder: (overview) => overview.isEmpty
              ? EmptyState(icon: Icons.group_outlined, text: l.friendsEmpty)
              : ListView(
                  padding: pagePadding(context),
                  children: [
                    if (overview.incoming.isNotEmpty)
                      section(l.friendsIncoming, [
                        for (final r in overview.incoming)
                          _PersonRow(
                            key: ValueKey('incoming-${r.id}'),
                            person: r.person,
                            subtitle: l.friendRequestFrom(r.person.name),
                            actions: [
                              FilledButton(
                                onPressed: () =>
                                    act(() => repository.acceptRequest(r.id)),
                                child: Text(l.accept),
                              ),
                              OutlinedButton(
                                onPressed: () =>
                                    act(() => repository.declineRequest(r.id)),
                                child: Text(l.decline),
                              ),
                            ],
                          ),
                      ]),
                    if (overview.outgoing.isNotEmpty)
                      section(l.friendsOutgoing, [
                        for (final r in overview.outgoing)
                          _PersonRow(
                            key: ValueKey('outgoing-${r.id}'),
                            person: r.person,
                            subtitle: l.requestPending(r.person.name),
                            actions: [
                              OutlinedButton(
                                onPressed: () =>
                                    act(() => repository.cancelRequest(r.id)),
                                child: Text(l.cancelRequest),
                              ),
                            ],
                          ),
                      ]),
                    if (overview.friends.isNotEmpty)
                      section(l.friendsAccepted, [
                        for (final f in overview.friends)
                          _PersonRow(
                            key: ValueKey('friend-${f.id}'),
                            person: f.person,
                            onTap: () => showPersonSheet(
                              context,
                              ref,
                              f.person,
                              onBlocked: () => ref.invalidate(friendsProvider),
                            ),
                          ),
                      ]),
                  ],
                ),
        ),
      ),
    );
  }
}

class _PersonRow extends StatelessWidget {
  const _PersonRow({
    super.key,
    required this.person,
    this.subtitle,
    this.actions = const [],
    this.onTap,
  });

  final Person person;
  final String? subtitle;
  final List<Widget> actions;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Card(
    clipBehavior: Clip.antiAlias,
    child: Padding(
      padding: const EdgeInsets.all(AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ListTile(
            onTap: onTap,
            trailing: onTap == null ? null : const Icon(Icons.chevron_right),
            leading: PersonPicture(person),
            title: Text(person.name, overflow: TextOverflow.ellipsis),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (person.username case final username?)
                  Text(atUsername(username)),
                if (subtitle case final subtitle?) Text(subtitle),
              ],
            ),
          ),
          if (actions.isNotEmpty)
            Padding(
              padding: const EdgeInsetsDirectional.only(start: 16, bottom: 8),
              child: Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: actions,
              ),
            ),
        ],
      ),
    ),
  );
}
