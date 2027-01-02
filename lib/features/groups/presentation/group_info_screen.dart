import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../shared/widgets/app_header.dart';
import '../../../shared/widgets/common.dart';
import '../domain/groups_repository.dart';
import 'group_content.dart';
import 'group_dialogs.dart';
import 'group_sides.dart';
import 'groups_providers.dart';

/// What a member can see and change about a group, behind the three dots.
class GroupInfoScreen extends ConsumerStatefulWidget {
  const GroupInfoScreen(this.id, {super.key});
  final String id;

  @override
  ConsumerState<GroupInfoScreen> createState() => _GroupInfoScreenState();
}

class _GroupInfoScreenState extends ConsumerState<GroupInfoScreen> {
  String get _id => widget.id;
  GroupsRepository get _repository => ref.read(groupsRepositoryProvider);

  /// As chosen here, before the list of chats has been read again.
  bool? _muted;

  void _refresh() {
    ref.invalidate(groupProvider(_id));
    ref.invalidate(groupChatsProvider);
    ref.invalidate(discoverProvider);
  }

  Future<void> _mute(bool muted) async {
    final before = _muted;
    setState(() => _muted = muted);
    final chats = ref.read(groupChatsRepositoryProvider);
    if (await runAction(context, () => chats.mute(_id, muted: muted))) {
      ref.invalidate(groupChatsProvider);
    } else if (mounted) {
      setState(() => _muted = before);
    }
  }

  Future<void> _end({
    required String title,
    required String body,
    required String action,
    required Future<void> Function() run,
  }) async {
    if (await confirmGroupAction(
          context,
          title: title,
          body: body,
          action: action,
        ) &&
        mounted &&
        await runAction(context, run) &&
        mounted) {
      context.go('/messages');
      _refresh();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final chat = ref
        .watch(groupChatsProvider)
        .value
        ?.where((c) => c.id == _id)
        .firstOrNull;
    return Scaffold(
      appBar: AppHeader(
        section: AppSection.messages,
        title: l.groupInfo,
        leading: BackButton(
          onPressed: () => context.go('/messages/group/$_id'),
        ),
      ),
      body: ContentWidth(
        child: AsyncBody(
          value: ref.watch(groupProvider(_id)),
          onRetry: _refresh,
          builder: (group) => ListView(
            padding: pagePadding(context),
            children: [
              Card(
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: [
                    ListTile(
                      leading: GroupPicture(restricted: group.restricted),
                      title: Text(group.name),
                      subtitle: Text(
                        group.restricted ? l.groupRestricted : l.groupPublic,
                      ),
                    ),
                    if (group.description.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                        child: Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: GroupText(group.description),
                        ),
                      ),
                  ],
                ),
              ),
              if (group.role case final role?) ...[
                const SizedBox(height: AppSpacing.sm),
                Card(
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: [
                      ListTile(
                        leading: const Icon(Icons.people_outline),
                        title: Text(l.groupMembers),
                        subtitle: Text(l.groupMemberCount(group.members)),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => context.go('/messages/group/$_id/members'),
                      ),
                      if (role.manages)
                        ListTile(
                          leading: const Icon(Icons.edit_outlined),
                          title: Text(l.groupEdit),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () async {
                            final saved = await showGroupForm(
                              context,
                              ref,
                              group: group,
                            );
                            if (saved != null && mounted) _refresh();
                          },
                        ),
                      SwitchListTile(
                        secondary: const Icon(Icons.notifications_off_outlined),
                        title: Text(l.groupMute),
                        subtitle: Text(l.groupMuteHint),
                        value: _muted ?? chat?.muted ?? false,
                        onChanged: chat == null ? null : _mute,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.theater_comedy_outlined),
                    title: Text(l.navAnonymous),
                    subtitle: Text(l.groupAnonymousAlways),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Theme.of(context).colorScheme.error,
                    side: BorderSide(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                  onPressed: () => _end(
                    title: l.groupLeaveTitle(group.name),
                    body: l.groupLeaveBody,
                    action: l.groupLeave,
                    run: () => _repository.leave(_id),
                  ),
                  icon: const Icon(Icons.logout),
                  label: Text(l.groupLeave),
                ),
                if (role == GroupRole.owner)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.sm),
                    child: TextButton(
                      style: TextButton.styleFrom(
                        foregroundColor: Theme.of(context).colorScheme.error,
                      ),
                      onPressed: () => _end(
                        title: l.groupDeleteTitle(group.name),
                        body: l.groupDeleteBody,
                        action: l.delete,
                        run: () => _repository.delete(_id),
                      ),
                      child: Text(l.groupDelete),
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
