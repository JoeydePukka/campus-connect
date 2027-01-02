import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../backend/backend_providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../shared/models/person.dart';
import '../../../shared/widgets/app_header.dart';
import '../../../shared/widgets/common.dart';
import '../../profile/presentation/person_picture.dart';
import '../../search/presentation/people_picker.dart';
import '../domain/groups_repository.dart';
import 'group_dialogs.dart';
import 'groups_providers.dart';

String groupRoleName(AppLocalizations l, GroupRole role) => switch (role) {
  GroupRole.owner => l.groupRoleOwner,
  GroupRole.admin => l.groupRoleAdmin,
  GroupRole.moderator => l.groupRoleModerator,
  GroupRole.member => l.groupRoleMember,
};

/// Who is in the group. Those who manage it also invite, and remove members.
class GroupMembersScreen extends ConsumerStatefulWidget {
  const GroupMembersScreen(this.id, {super.key});
  final String id;

  @override
  ConsumerState<GroupMembersScreen> createState() => _GroupMembersScreenState();
}

class _GroupMembersScreenState extends ConsumerState<GroupMembersScreen> {
  final _names = TextEditingController();
  Map<String, InviteResult> _results = const {};
  bool _inviting = false;
  GroupsRepository get _repository => ref.read(groupsRepositoryProvider);

  @override
  void dispose() {
    _names.dispose();
    super.dispose();
  }

  void _refresh() {
    ref.invalidate(groupProvider(widget.id));
    ref.invalidate(groupPeopleProvider(widget.id));
  }

  Future<void> _choose() async {
    final people = ref.read(groupPeopleProvider(widget.id)).value;
    final chosen = await pickPeople(
      context,
      withoutUsernames: {
        for (final member in people?.members ?? const <GroupMember>[])
          ?member.person.username,
        for (final person in people?.invited ?? const <Person>[])
          ?person.username,
      },
    );
    if (chosen == null || !mounted) return;
    await _invite([for (final person in chosen) ?person.username]);
  }

  Future<void> _invite([List<String>? chosen]) async {
    final typed = [
      for (final name in _names.text.split(RegExp(r'[\s,;，、؛،]+')))
        if (name.isNotEmpty) name,
    ];
    final names = chosen ?? typed;
    if (names.isEmpty) return;
    setState(() => _inviting = true);
    var results = const <String, InviteResult>{};
    final done = await runAction(context, () async {
      results = await _repository.invite(widget.id, names);
    });
    if (!mounted) return;
    setState(() {
      _inviting = false;
      if (done) {
        _results = results;
        // What was typed stays when people were chosen instead.
        if (chosen != null) return;
        // Only what needs correcting stays.
        _names.text = [
          for (final MapEntry(:key, :value) in results.entries)
            if (value == InviteResult.unknown) key,
        ].join(' ');
      }
    });
    if (done) _refresh();
  }

  Future<void> _act(Future<void> Function() action) async {
    if (await runAction(context, action)) _refresh();
  }

  Widget? _menu(GroupMember member, GroupRole mine) {
    final l = AppLocalizations.of(context);
    final who = member.person;
    final owner = mine == GroupRole.owner;
    if (who.id == ref.watch(currentUserIdProvider) ||
        member.role == GroupRole.owner ||
        !(owner || (mine.manages && member.role != GroupRole.admin))) {
      return null;
    }
    return PopupMenuButton<VoidCallback>(
      tooltip: l.more,
      onSelected: (action) => action(),
      itemBuilder: (_) => [
        if (owner)
          for (final role in GroupRole.values)
            if (role != member.role)
              PopupMenuItem(
                value: () async {
                  if (role != GroupRole.owner ||
                      await confirmGroupAction(
                        context,
                        title: l.groupHandOverTitle(who.name),
                        body: l.groupHandOverBody,
                        action: l.continueLabel,
                      )) {
                    await _act(
                      () => _repository.setRole(widget.id, who.id, role),
                    );
                  }
                },
                child: Text(l.groupMakeRole(groupRoleName(l, role))),
              ),
        PopupMenuItem(
          value: () async {
            if (await confirmGroupAction(
              context,
              title: l.groupRemoveMemberTitle(who.name),
              body: l.groupRemoveMemberBody,
              action: l.groupRemoveMember,
            )) {
              await _act(() => _repository.removeMember(widget.id, who.id));
            }
          },
          child: Text(l.groupRemoveMember),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final mine = ref.watch(groupProvider(widget.id)).value?.role;
    Widget title(String text) => Padding(
      padding: const EdgeInsets.only(top: AppSpacing.md, bottom: AppSpacing.sm),
      child: Text(text, style: theme.textTheme.titleMedium),
    );

    return Scaffold(
      appBar: AppHeader(
        section: AppSection.groups,
        title: l.groupMembers,
        leading: BackButton(
          onPressed: () => context.go('/groups/${widget.id}'),
        ),
      ),
      body: ContentWidth(
        child: AsyncBody(
          value: ref.watch(groupPeopleProvider(widget.id)),
          onRetry: _refresh,
          builder: (people) => ListView(
            padding: pagePadding(context),
            children: [
              if (mine?.manages ?? false) ...[
                title(l.groupInvite),
                OutlinedButton.icon(
                  onPressed: _inviting ? null : _choose,
                  icon: const Icon(Icons.search),
                  label: Text(l.pickPeople),
                ),
                const SizedBox(height: AppSpacing.sm),
                TextField(
                  controller: _names,
                  minLines: 1,
                  maxLines: 4,
                  autocorrect: false,
                  textDirection: TextDirection.ltr,
                  decoration: InputDecoration(
                    labelText: l.username,
                    helperText: l.groupInviteHint,
                    helperMaxLines: 4,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                FilledButton(
                  onPressed: _inviting ? null : _invite,
                  child: Text(l.groupInviteSend),
                ),
                for (final MapEntry(:key, :value) in _results.entries)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(switch (value) {
                      InviteResult.invited => l.groupInviteDone(
                        atUsername(key),
                      ),
                      InviteResult.member => l.groupInviteMember(
                        atUsername(key),
                      ),
                      InviteResult.unknown => l.groupInviteUnknown(
                        atUsername(key),
                      ),
                    }),
                  ),
                if (people.invited.isNotEmpty) title(l.groupInvitedList),
                for (final person in people.invited)
                  ListTile(
                    key: ValueKey('invited-${person.username}'),
                    contentPadding: EdgeInsets.zero,
                    leading: PersonAvatar(person.name),
                    title: Text(person.name),
                    subtitle: Text(atUsername(person.username!)),
                    trailing: TextButton(
                      onPressed: () => _act(
                        () => _repository.withdrawInvitation(
                          widget.id,
                          person.username!,
                        ),
                      ),
                      child: Text(l.groupWithdraw),
                    ),
                  ),
              ],
              title(l.groupMemberCount(people.members.length)),
              for (final member in people.members)
                ListTile(
                  key: ValueKey(member.person.id),
                  contentPadding: EdgeInsets.zero,
                  leading: PersonPicture(member.person),
                  title: Text(member.person.name),
                  subtitle: Text(
                    [
                      if (member.person.username case final username?)
                        atUsername(username),
                      groupRoleName(l, member.role),
                    ].join(' · '),
                  ),
                  trailing: mine == null ? null : _menu(member, mine),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
