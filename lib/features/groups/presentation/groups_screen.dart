import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../shared/widgets/app_header.dart';
import '../../../shared/widgets/common.dart';
import '../domain/groups_repository.dart';
import 'group_dialogs.dart';
import 'group_qr_screens.dart';
import 'groups_providers.dart';

/// Invitations, the reader's groups, and open groups to join.
class GroupsScreen extends ConsumerStatefulWidget {
  const GroupsScreen({super.key});

  @override
  ConsumerState<GroupsScreen> createState() => _GroupsScreenState();
}

class _GroupsScreenState extends ConsumerState<GroupsScreen> {
  String _search = '';
  Timer? _typing;

  @override
  void dispose() {
    _typing?.cancel();
    super.dispose();
  }

  void _refresh() {
    ref.invalidate(groupsProvider);
    ref.invalidate(discoverProvider);
  }

  Future<void> _create() async {
    final id = await showGroupForm(context, ref);
    if (id == null || !mounted) return;
    _refresh();
    context.go('/groups/$id');
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final repository = ref.read(groupsRepositoryProvider);
    Widget title(String text) => Padding(
      padding: const EdgeInsets.only(top: AppSpacing.md, bottom: AppSpacing.sm),
      child: Text(text, style: theme.textTheme.titleMedium),
    );
    final found = ref.watch(discoverProvider(_search));

    return Scaffold(
      appBar: AppHeader(section: AppSection.groups, title: l.navGroups),
      body: ContentWidth(
        child: RefreshIndicator(
          onRefresh: () async {
            _refresh();
            await ref.read(groupsProvider.future);
          },
          child: AsyncBody(
            value: ref.watch(groupsProvider),
            onRetry: _refresh,
            builder: (overview) => ListView(
              padding: pagePadding(context),
              children: [
                FilledButton.icon(
                  onPressed: _create,
                  icon: const Icon(Icons.group_add_outlined),
                  label: Text(l.groupCreate),
                ),
                if (ref.watch(qrDeviceProvider).isSupported) ...[
                  const SizedBox(height: AppSpacing.sm),
                  OutlinedButton.icon(
                    onPressed: () => scanGroupCode(context, ref),
                    icon: const Icon(Icons.qr_code_scanner),
                    label: Text(l.groupScan),
                  ),
                ],
                if (overview.invitations.isNotEmpty) ...[
                  title(l.groupInvitations),
                  for (final group in overview.invitations)
                    _GroupCard(
                      group,
                      key: ValueKey('invited-${group.id}'),
                      actions: [
                        FilledButton(
                          onPressed: () async {
                            if (await runAction(
                                  context,
                                  () => repository.join(group.id),
                                ) &&
                                context.mounted) {
                              _refresh();
                              context.go('/groups/${group.id}');
                            }
                          },
                          child: Text(l.accept),
                        ),
                        OutlinedButton(
                          onPressed: () async {
                            if (await runAction(
                              context,
                              () => repository.declineInvitation(group.id),
                            )) {
                              _refresh();
                            }
                          },
                          child: Text(l.decline),
                        ),
                      ],
                    ),
                ],
                title(l.groupsMine),
                if (overview.mine.isEmpty) Text(l.groupsMineEmpty),
                for (final group in overview.mine)
                  _GroupCard(group, key: ValueKey('mine-${group.id}')),
                title(l.groupsDiscover),
                TextField(
                  decoration: InputDecoration(
                    hintText: l.groupsSearch,
                    prefixIcon: const Icon(Icons.search),
                  ),
                  onChanged: (text) {
                    _typing?.cancel();
                    _typing = Timer(const Duration(milliseconds: 350), () {
                      if (mounted) setState(() => _search = text.trim());
                    });
                  },
                ),
                const SizedBox(height: AppSpacing.sm),
                ...switch (found) {
                  AsyncValue(value: final groups?) => [
                    if (groups.isEmpty) Text(l.groupsDiscoverEmpty),
                    for (final group in groups)
                      _GroupCard(group, key: ValueKey('open-${group.id}')),
                  ],
                  AsyncError(:final error) => [
                    ErrorState(
                      error: error,
                      onRetry: () => ref.invalidate(discoverProvider(_search)),
                    ),
                  ],
                  _ => const [Center(child: CircularProgressIndicator())],
                },
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _GroupCard extends StatelessWidget {
  const _GroupCard(this.group, {super.key, this.actions = const []});
  final Group group;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final accent = CampusColors.of(context).section(AppSection.groups).accent;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ListTile(
            onTap: () => context.go('/groups/${group.id}'),
            leading: CircleAvatar(
              backgroundColor: accent.tint,
              foregroundColor: accent.color,
              child: Icon(
                group.restricted ? Icons.lock_outline : Icons.groups_outlined,
                semanticLabel: group.restricted
                    ? l.groupRestricted
                    : l.groupPublic,
              ),
            ),
            title: Text(group.name),
            subtitle: Text(
              [
                l.groupMemberCount(group.members),
                if (group.invitedBy case final by?)
                  l.groupInvitedBy(atUsername(by)),
                if (group.description.isNotEmpty) group.description,
              ].join('\n'),
              maxLines: 4,
              overflow: TextOverflow.ellipsis,
            ),
            trailing: const Icon(Icons.chevron_right),
          ),
          if (actions.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: actions,
              ),
            ),
        ],
      ),
    );
  }
}
