import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../shared/models/person.dart';
import '../../../shared/widgets/common.dart';
import '../../friends/presentation/friends_providers.dart';
import '../domain/search_repository.dart';
import 'search_field.dart';
import 'search_providers.dart';
import 'search_screen.dart';

/// Lets the student choose people: friends first, anyone else by searching. For
/// inviting to a group, and for a group that is being created. Returns null when
/// it was closed without choosing. The server still decides who can be added.
Future<List<Person>?> pickPeople(
  BuildContext context, {
  Set<String> withoutUsernames = const {},
}) => showModalBottomSheet<List<Person>>(
  context: context,
  useRootNavigator: true,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: true,
  builder: (_) => _PeoplePicker(withoutUsernames),
);

class _PeoplePicker extends ConsumerStatefulWidget {
  const _PeoplePicker(this.without);
  final Set<String> without;

  @override
  ConsumerState<_PeoplePicker> createState() => _PeoplePickerState();
}

class _PeoplePickerState extends ConsumerState<_PeoplePicker> {
  final _text = TextEditingController();
  final _chosen = <String, Person>{};
  String _query = '';

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _toggle(Person person) => setState(() {
    if (_chosen.remove(person.id) == null) _chosen[person.id] = person;
  });

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final asked = canSearch(_query);
    // A friend is found here even if they chose not to be found by everyone.
    final friends = [
      for (final f in ref.watch(friendsProvider).value?.friends ?? const [])
        if (!asked ||
            searchWords(_query).every(
              (w) => matchesIn(
                '${f.person.name} ${f.person.username ?? ''}',
                w,
              ).isNotEmpty,
            ))
          f.person as Person,
    ];
    final results = searchKindProvider((SearchKind.people, _query));
    final found = asked ? ref.watch(results) : null;
    final people = {
      for (final person in [
        ...friends,
        for (final hit in found?.value?.hits ?? const <SearchHit>[])
          if (hit is PersonHit) hit.person,
      ])
        if (person.username != null &&
            !widget.without.contains(person.username))
          person.id: person,
    }.values.toList();

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: SearchField(
              controller: _text,
              hint: l.searchByName,
              autofocus: false,
              onSearch: (query) {
                if (mounted) setState(() => _query = query);
              },
            ),
          ),
          if (_chosen.isNotEmpty)
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Row(
                spacing: AppSpacing.sm,
                children: [
                  for (final person in _chosen.values)
                    InputChip(
                      label: Text(person.name),
                      onDeleted: () => _toggle(person),
                      deleteButtonTooltipMessage: l.searchForget(person.name),
                    ),
                ],
              ),
            ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
              children: [
                for (final person in people)
                  MergeSemantics(
                    child: PersonTile(
                      person,
                      key: ValueKey('pick-${person.id}'),
                      query: asked ? _query : '',
                      onTap: () => _toggle(person),
                      trailing: Checkbox(
                        value: _chosen.containsKey(person.id),
                        onChanged: (_) => _toggle(person),
                      ),
                    ),
                  ),
                if (found != null && found.isLoading)
                  const Center(child: CircularProgressIndicator())
                else if (found?.error case final error?)
                  ErrorState(
                    error: error,
                    onRetry: () => ref.invalidate(results),
                  )
                else if (people.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: Text(
                      asked
                          ? l.searchNothing
                          : _query.isEmpty
                          ? l.searchByName
                          : l.searchTooShort,
                      textAlign: TextAlign.center,
                    ),
                  ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: FilledButton(
                onPressed: _chosen.isEmpty
                    ? null
                    : () => Navigator.pop(context, _chosen.values.toList()),
                child: Text(l.pickPeopleDone(_chosen.length)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
