import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/config/app_config.dart';
import '../../../core/theme/app_theme.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../shared/models/person.dart';
import '../../../shared/widgets/common.dart';
import '../../friends/domain/friends_repository.dart';
import '../../friends/presentation/friends_providers.dart';
import '../../friends/presentation/person_sheet.dart';
import '../../groups/domain/groups_repository.dart';
import '../../profile/presentation/person_picture.dart';
import '../domain/search_repository.dart';
import 'search_field.dart';
import 'search_providers.dart';

/// In the header of a section. [path] is the section's own address.
class SearchButton extends StatelessWidget {
  const SearchButton(this.path, {super.key});
  final String path;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: AppLocalizations.of(context).search,
    onPressed: () => context.go('$path/search'),
    icon: const Icon(Icons.search),
  );
}

/// Finds people, public groups, posts, and topics in the reader's own groups.
class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen(this.path, {super.key, this.kind});

  /// Where this page is. Posts open on top of it, so that going back leads to
  /// the results.
  final String path;

  /// Only one kind, to begin with.
  final SearchKind? kind;

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final _text = TextEditingController();
  late SearchKind? _kind = widget.kind;
  String _query = '';
  bool _loadingMore = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _search(String query) {
    if (mounted && query != _query) setState(() => _query = query);
  }

  void _again(String query) {
    _text.text = query;
    _search(query);
  }

  void _remember() => ref.read(recentSearchesProvider.notifier).add(_query);

  void _open(String path) {
    _remember();
    context.go(path);
  }

  String _name(AppLocalizations l, SearchKind kind) => switch (kind) {
    SearchKind.people => l.searchPeople,
    SearchKind.groups => l.searchGroups,
    SearchKind.posts => l.searchPosts,
    SearchKind.topics => l.searchTopics,
  };

  Widget _row(SearchHit hit) => switch (hit) {
    PersonHit(:final person) => _PersonRow(
      person,
      _query,
      onUsed: _remember,
      key: ValueKey('person-${hit.id}'),
    ),
    GroupHit(:final group) => _GroupRow(
      group,
      _query,
      onTap: () => _open('/groups/${group.id}'),
      key: ValueKey('group-${hit.id}'),
    ),
    PostHit() => _WordsRow(
      picture: PersonPicture(hit.author),
      text: hit.text,
      query: _query,
      about: [hit.author.name, formatRecent(context, hit.createdAt)],
      onTap: () => _open('${widget.path}/post/${hit.id}'),
      key: ValueKey('post-${hit.id}'),
    ),
    TopicHit() => _WordsRow(
      picture: switch (hit.author) {
        final author? => PersonPicture(author),
        null => const _Round(
          Icons.theater_comedy_outlined,
          AppSection.anonymous,
        ),
      },
      text: hit.text,
      query: _query,
      about: [
        hit.author?.name ?? hit.alias!,
        hit.groupName,
        formatRecent(context, hit.createdAt),
      ],
      onTap: () => _open('/groups/${hit.groupId}/post/${hit.id}'),
      key: ValueKey('topic-${hit.id}'),
    ),
  };

  List<Widget> _start(AppLocalizations l) {
    final recent = ref.watch(recentSearchesProvider);
    return [
      if (recent.isNotEmpty) ...[
        _Title(l.searchRecent),
        for (final query in recent)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.history),
            title: Text(query, maxLines: 1, overflow: TextOverflow.ellipsis),
            trailing: IconButton(
              tooltip: l.searchForget(query),
              icon: const Icon(Icons.close, size: 20),
              onPressed: () =>
                  ref.read(recentSearchesProvider.notifier).remove(query),
            ),
            onTap: () => _again(query),
          ),
      ],
      _Title(l.searchQuick),
      _Rows([
        for (final (kind, icon, section, title, hint) in [
          (
            SearchKind.people,
            Icons.person_add_alt,
            AppSection.anonymous,
            l.searchAddFriend,
            l.searchByName,
          ),
          (
            SearchKind.groups,
            Icons.groups_outlined,
            AppSection.groups,
            l.searchFindGroup,
            l.searchFindGroupHint,
          ),
        ])
          ListTile(
            leading: _Round(icon, section),
            title: Text(title),
            subtitle: Text(hint),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => setState(() => _kind = kind),
          ),
      ]),
    ];
  }

  List<Widget> _all(AppLocalizations l, Map<SearchKind, SearchPage> found) => [
    for (final MapEntry(key: kind, value: page) in found.entries) ...[
      _Title(
        kind == SearchKind.topics ? l.searchMyTopics : _name(l, kind),
        action: page.more
            ? TextButton(
                onPressed: () => setState(() => _kind = kind),
                child: Text(
                  l.searchSeeAll,
                  semanticsLabel: '${l.searchSeeAll}: ${_name(l, kind)}',
                ),
              )
            : null,
      ),
      _Rows([for (final hit in page.hits) _row(hit)]),
    ],
  ];

  List<Widget> _one(AppLocalizations l, SearchKind kind, SearchPage page) => [
    const SizedBox(height: AppSpacing.sm),
    _Rows([for (final hit in page.hits) _row(hit)]),
    if (page.more)
      Padding(
        padding: const EdgeInsets.only(top: AppSpacing.sm),
        child: OutlinedButton(
          onPressed: _loadingMore
              ? null
              : () async {
                  setState(() => _loadingMore = true);
                  await runAction(
                    context,
                    ref
                        .read(searchKindProvider((kind, _query)).notifier)
                        .loadMore,
                  );
                  if (mounted) setState(() => _loadingMore = false);
                },
          child: Text(l.searchMore),
        ),
      ),
    if (kind == SearchKind.people) _Note(l.searchHiddenNote),
  ];

  Widget _results(AppLocalizations l) {
    Widget list(List<Widget> children) => ListView(
      padding: pagePadding(context).copyWith(top: 0),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      children: children,
    );
    final kind = _kind;
    if (_query.isEmpty && kind == null) return list(_start(l));
    if (!canSearch(_query) && !(kind == SearchKind.groups && _query.isEmpty)) {
      return list([
        _Note(
          _query.isNotEmpty
              ? l.searchTooShort
              : kind == SearchKind.people
              ? l.searchByName
              : l.searchHint(AppConfig.appName),
        ),
      ]);
    }
    if (kind == null) {
      return AsyncBody(
        value: ref.watch(searchAllProvider(_query)),
        onRetry: () => ref.invalidate(searchAllProvider(_query)),
        builder: (found) =>
            found.isEmpty ? const _Nothing() : list(_all(l, found)),
      );
    }
    final results = searchKindProvider((kind, _query));
    return AsyncBody(
      value: ref.watch(results),
      onRetry: () => ref.invalidate(results),
      builder: (page) =>
          page.hits.isEmpty ? const _Nothing() : list(_one(l, kind, page)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ContentWidth(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(4, 8, 16, 0),
                child: Row(
                  children: [
                    BackButton(onPressed: () => context.pop()),
                    Expanded(
                      child: SearchField(
                        controller: _text,
                        hint: l.searchHint(AppConfig.appName),
                        onSearch: _search,
                        onSubmitted: (_) => _remember(),
                      ),
                    ),
                  ],
                ),
              ),
              if (_query.isNotEmpty || _kind != null)
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  child: Row(
                    spacing: AppSpacing.sm,
                    children: [
                      for (final kind in [null, ...SearchKind.values])
                        ChoiceChip(
                          label: Text(
                            kind == null ? l.searchAll : _name(l, kind),
                          ),
                          selected: kind == _kind,
                          onSelected: (_) => setState(() => _kind = kind),
                        ),
                    ],
                  ),
                ),
              Expanded(child: _results(l)),
            ],
          ),
        ),
      ),
    );
  }
}

class _Title extends StatelessWidget {
  const _Title(this.text, {this.action});
  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(minHeight: 48),
    child: Row(
      children: [
        Expanded(
          child: Semantics(
            header: true,
            child: Text(text, style: Theme.of(context).textTheme.titleMedium),
          ),
        ),
        ?action,
      ],
    ),
  );
}

class _Rows extends StatelessWidget {
  const _Rows(this.rows);
  final List<Widget> rows;

  @override
  Widget build(BuildContext context) => Card(
    clipBehavior: Clip.antiAlias,
    child: Column(
      children: [
        for (final (i, row) in rows.indexed) ...[
          if (i > 0) const Divider(height: 1, indent: 16, endIndent: 16),
          row,
        ],
      ],
    ),
  );
}

class _Note extends StatelessWidget {
  const _Note(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: AppSpacing.md),
    child: Text(text, style: Theme.of(context).textTheme.bodySmall),
  );
}

class _Round extends StatelessWidget {
  const _Round(this.icon, this.section);
  final IconData icon;
  final AppSection section;

  @override
  Widget build(BuildContext context) {
    final accent = CampusColors.of(context).section(section).accent;
    return CircleAvatar(
      backgroundColor: accent.tint,
      foregroundColor: accent.color,
      child: Icon(icon),
    );
  }
}

class _Nothing extends StatelessWidget {
  const _Nothing();

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    return SingleChildScrollView(
      padding: pagePadding(context) + const EdgeInsets.only(top: 32),
      child: Column(
        spacing: AppSpacing.sm,
        children: [
          const Icon(Icons.search_off, size: 40),
          Text(l.searchNothing, style: text.titleLarge),
          Text(l.searchNothingHint, textAlign: TextAlign.center),
        ],
      ),
    );
  }
}

class _PersonRow extends ConsumerWidget {
  const _PersonRow(this.person, this.query, {super.key, required this.onUsed});
  final Person person;
  final String query;
  final VoidCallback onUsed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    // Until it is known, no button: it could be the wrong one.
    final action = switch (ref.watch(friendsProvider).value) {
      null => null,
      final FriendsOverview all =>
        all.friends.any((f) => f.person.id == person.id)
            ? OutlinedButton(
                onPressed: () {
                  onUsed();
                  messagePerson(context, ref, person);
                },
                child: Text(l.messageAuthor),
              )
            : all.outgoing.any((r) => r.person.id == person.id)
            ? Text(l.searchAsked)
            : all.incoming.any((r) => r.person.id == person.id)
            ? OutlinedButton(
                onPressed: () {
                  onUsed();
                  context.go('/profile/friends');
                },
                child: Text(l.searchAnswer),
              )
            : FilledButton(
                onPressed: () {
                  onUsed();
                  addFriend(context, ref, person);
                },
                child: Text(l.searchAddFriend),
              ),
    };
    return PersonTile(
      person,
      query: query,
      trailing: action,
      onTap: () {
        onUsed();
        showPersonSheet(
          context,
          ref,
          person,
          onBlocked: () {
            ref.invalidate(searchAllProvider);
            ref.invalidate(searchKindProvider);
          },
        );
      },
    );
  }
}

/// A student in a list of results.
class PersonTile extends StatelessWidget {
  const PersonTile(
    this.person, {
    super.key,
    required this.query,
    this.trailing,
    this.onTap,
  });
  final Person person;
  final String query;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => ListTile(
    onTap: onTap,
    leading: PersonPicture(person),
    title: MarkedText(person.name, query),
    subtitle: person.username == null
        ? null
        : MarkedText(atUsername(person.username!), query),
    trailing: trailing == null
        ? null
        // Leaves room for the name, also with large letters.
        : ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: MediaQuery.sizeOf(context).width * 0.38,
            ),
            child: FittedBox(fit: BoxFit.scaleDown, child: trailing),
          ),
  );
}

class _GroupRow extends StatelessWidget {
  const _GroupRow(this.group, this.query, {super.key, required this.onTap});
  final Group group;
  final String query;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return ListTile(
      onTap: onTap,
      leading: const _Round(Icons.groups_outlined, AppSection.groups),
      title: MarkedText(group.name, query, maxLines: 2),
      subtitle: Text('${l.groupPublic} · ${l.groupMemberCount(group.members)}'),
      trailing: const Icon(Icons.chevron_right),
    );
  }
}

/// A post or a topic.
class _WordsRow extends StatelessWidget {
  const _WordsRow({
    super.key,
    required this.picture,
    required this.text,
    required this.query,
    required this.about,
    required this.onTap,
  });
  final Widget picture;
  final String text;
  final String query;
  final List<String> about;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ListTile(
    onTap: onTap,
    leading: picture,
    title: MarkedText(excerpt(text, query), query, maxLines: 2),
    subtitle: Text(
      about.join(' · '),
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
    ),
    trailing: const Icon(Icons.chevron_right),
  );
}
