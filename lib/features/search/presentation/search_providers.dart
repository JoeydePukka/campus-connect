import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../backend/backend_providers.dart';
import '../../../core/localization/preferences_controller.dart';
import '../domain/search_repository.dart';

final searchRepositoryProvider = Provider(
  (ref) => ref.watch(backendProvider).search,
);

typedef SearchPage = ({List<SearchHit> hits, bool more});

/// A few of each kind. One more is asked for than is shown, to know whether
/// there are more.
final searchAllProvider = FutureProvider.autoDispose
    .family<Map<SearchKind, SearchPage>, String>((ref, query) async {
      ref.watch(currentUserIdProvider);
      final repository = ref.watch(searchRepositoryProvider);
      const shown = 3;
      final found = await Future.wait([
        for (final kind in SearchKind.values)
          repository.find(kind, query, limit: shown + 1),
      ]);
      return {
        for (final (i, kind) in SearchKind.values.indexed)
          if (found[i].isNotEmpty)
            kind: (
              hits: found[i].take(shown).toList(),
              more: found[i].length > shown,
            ),
      };
    });

final searchKindProvider = AsyncNotifierProvider.autoDispose
    .family<SearchKindResults, SearchPage, (SearchKind, String)>(
      SearchKindResults.new,
    );

class SearchKindResults extends AsyncNotifier<SearchPage> {
  SearchKindResults(this.key);
  final (SearchKind, String) key;

  @override
  Future<SearchPage> build() async {
    ref.watch(currentUserIdProvider);
    final hits = await ref.watch(searchRepositoryProvider).find(key.$1, key.$2);
    return (hits: hits, more: hits.length == SearchRepository.pageSize);
  }

  Future<void> loadMore() async {
    final now = state.requireValue;
    final next = await ref
        .read(searchRepositoryProvider)
        .find(key.$1, key.$2, offset: now.hits.length);
    if (!ref.mounted || state.value != now) return;
    final known = {for (final hit in now.hits) hit.id};
    state = AsyncData((
      // Something new may have moved the others on by one.
      hits: [...now.hits, ...next.where((hit) => !known.contains(hit.id))],
      more: next.length == SearchRepository.pageSize,
    ));
  }
}

final findableProvider = FutureProvider.autoDispose<bool>((ref) {
  ref.watch(currentUserIdProvider);
  return ref.watch(searchRepositoryProvider).findable();
});

/// What was looked for lately. Kept on this device only, and forgotten when
/// somebody else signs in.
class RecentSearches extends Notifier<List<String>> {
  static const _key = 'recent_searches';
  static const _most = 6;

  @override
  List<String> build() {
    final user = ref.watch(currentUserIdProvider);
    final saved = ref.read(sharedPreferencesProvider).getStringList(_key);
    return user != null && saved != null && saved.firstOrNull == user
        ? saved.sublist(1)
        : const [];
  }

  void add(String query) {
    final text = query.trim();
    if (!canSearch(text)) return;
    _save([text, ...state.where((old) => old != text)].take(_most).toList());
  }

  void remove(String query) => _save([...state.where((old) => old != query)]);

  void _save(List<String> searches) {
    final user = ref.read(currentUserIdProvider);
    if (user == null) return;
    state = searches;
    ref.read(sharedPreferencesProvider).setStringList(_key, [
      user,
      ...searches,
    ]);
  }
}

final recentSearchesProvider = NotifierProvider<RecentSearches, List<String>>(
  RecentSearches.new,
);
