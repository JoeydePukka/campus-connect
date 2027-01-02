import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../shared/widgets/common.dart';
import '../domain/groups_repository.dart';
import 'groups_providers.dart';

/// Creates a group, or edits [group]. Returns its id when it was saved.
Future<String?> showGroupForm(
  BuildContext context,
  WidgetRef ref, {
  Group? group,
}) => showDialog<String>(
  context: context,
  builder: (_) => _GroupForm(ref.read(groupsRepositoryProvider), group),
);

/// Creates a group and opens it.
Future<void> createGroup(BuildContext context, WidgetRef ref) async {
  final id = await showGroupForm(context, ref);
  if (id == null || !context.mounted) return;
  ref.invalidate(groupChatsProvider);
  context.go('/messages/group/$id');
}

class _GroupForm extends StatefulWidget {
  const _GroupForm(this.repository, this.group);
  final GroupsRepository repository;
  final Group? group;

  @override
  State<_GroupForm> createState() => _GroupFormState();
}

class _GroupFormState extends State<_GroupForm> {
  late final _name = TextEditingController(text: widget.group?.name);
  late final _about = TextEditingController(text: widget.group?.description);
  bool _restricted = false;
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _about.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    var id = widget.group?.id;
    final name = _name.text.trim();
    final about = _about.text.trim();
    final saved = await runAction(context, () async {
      if (id case final id?) {
        await widget.repository.edit(id, name: name, description: about);
      } else {
        id = await widget.repository.create(
          name: name,
          description: about,
          restricted: _restricted,
        );
      }
    });
    if (!mounted) return;
    if (saved) {
      Navigator.pop(context, id);
    } else {
      setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final creating = widget.group == null;
    return AlertDialog(
      title: Text(creating ? l.groupCreate : l.groupEdit),
      scrollable: true,
      content: SizedBox(
        width: 440,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpacing.sm,
          children: [
            TextField(
              controller: _name,
              maxLength: 60,
              autofocus: true,
              decoration: InputDecoration(labelText: l.groupName),
              onChanged: (_) => setState(() {}),
            ),
            TextField(
              controller: _about,
              maxLength: 500,
              minLines: 2,
              maxLines: 4,
              decoration: InputDecoration(labelText: l.groupDescription),
            ),
            if (creating)
              RadioGroup<bool>(
                groupValue: _restricted,
                onChanged: (value) => setState(() => _restricted = value!),
                child: Column(
                  children: [
                    RadioListTile(
                      value: false,
                      contentPadding: EdgeInsets.zero,
                      title: Text(l.groupPublic),
                      subtitle: Text(l.groupPublicHint),
                    ),
                    Consumer(
                      builder: (context, ref, _) {
                        final allowed =
                            ref.watch(mayCreateRestrictedProvider).value ??
                            false;
                        return RadioListTile(
                          value: true,
                          enabled: allowed,
                          contentPadding: EdgeInsets.zero,
                          title: Text(l.groupRestricted),
                          subtitle: Text(
                            allowed
                                ? l.groupRestrictedHint
                                : l.groupRestrictedNeedsPermission,
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l.cancel),
        ),
        FilledButton(
          onPressed: _saving || _name.text.trim().length < 3 ? null : _save,
          child: Text(l.save),
        ),
      ],
    );
  }
}

Future<bool> confirmGroupAction(
  BuildContext context, {
  required String title,
  required String body,
  required String action,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(body),
        scrollable: true,
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(AppLocalizations.of(context).cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(action),
          ),
        ],
      ),
    ) ??
    false;
