import '../../../shared/models/person.dart';
import '../../groups/domain/groups_repository.dart';

/// What can be looked for. Public feeds join these when the app has feeds.
enum SearchKind { people, groups, posts, topics }

sealed class SearchHit {
  const SearchHit();
  String get id;
}

class PersonHit extends SearchHit {
  const PersonHit(this.person);
  final Person person;
  @override
  String get id => person.id;
}

/// Always a public group. Its role says whether the reader is in it.
class GroupHit extends SearchHit {
  const GroupHit(this.group);
  final Group group;
  @override
  String get id => group.id;
}

class PostHit extends SearchHit {
  const PostHit({
    required this.id,
    required this.text,
    required this.createdAt,
    required this.author,
  });
  @override
  final String id;
  final String text;
  final DateTime createdAt;
  final Person author;
}

/// In one of the reader's own groups.
class TopicHit extends SearchHit {
  const TopicHit({
    required this.id,
    required this.groupId,
    required this.groupName,
    required this.space,
    required this.text,
    required this.createdAt,
    this.author,
    this.alias,
  });
  @override
  final String id;
  final String groupId;
  final String groupName;
  final GroupSpace space;
  final String text;
  final DateTime createdAt;

  /// On the official side only.
  final Person? author;

  /// On the anonymous side only.
  final String? alias;
}

/// The server decides what the reader may find. Nothing is filtered in the app.
abstract interface class SearchRepository {
  static const pageSize = 20;

  /// Finds nothing when [canSearch] says no, except for groups with an empty
  /// [query]: public groups can be looked through.
  Future<List<SearchHit>> find(
    SearchKind kind,
    String query, {
    int limit = pageSize,
    int offset = 0,
  });

  /// Whether others can find the signed-in student by name or username.
  Future<bool> findable();
  Future<void> setFindable(bool value);
}

const _accented = 'àáâãäåçèéêëìíîïñòóôõöùúûüýÿ';
const _plain = 'aaaaaaceeeeiiiinooooouuuuyy';

/// Small letters without the usual accents, and always exactly as long as [text].
/// The server knows more accents; here it only decides what is marked.
String _fold(String text) =>
    String.fromCharCodes([for (final unit in text.codeUnits) _foldUnit(unit)]);

int _foldUnit(int unit) {
  final small = String.fromCharCode(unit).toLowerCase();
  if (small.length != 1) return unit;
  final at = _accented.indexOf(small);
  return (at < 0 ? small : _plain[at]).codeUnitAt(0);
}

/// The words of a query, as the server takes them apart.
List<String> searchWords(String query) => [
  for (final word in _fold(query).split(RegExp(r'\s+')))
    if (word.replaceFirst(RegExp('^@+'), '') case final word
        when word.isNotEmpty)
      word,
];

/// One letter is too little. One Chinese character can be a word.
bool canSearch(String query) {
  final words = searchWords(query).join(' ');
  return words.length >= 2 || words.codeUnits.any((unit) => unit > 127);
}

/// Where the words of [query] are in [text]: in order, without overlap.
List<(int, int)> matchesIn(String text, String query) {
  final folded = _fold(text);
  final found = <(int, int)>[
    for (final word in searchWords(query))
      for (final match in word.allMatches(folded)) (match.start, match.end),
  ]..sort((a, b) => a.$1.compareTo(b.$1));
  final merged = <(int, int)>[];
  for (final (start, end) in found) {
    if (merged.isNotEmpty && start <= merged.last.$2) {
      final (from, to) = merged.removeLast();
      merged.add((from, end > to ? end : to));
    } else {
      merged.add((start, end));
    }
  }
  return merged;
}

/// One line of [text] that shows the first match, also in a long text.
String excerpt(String text, String query) {
  final line = text.replaceAll(RegExp(r'\s+'), ' ').trim();
  final first = matchesIn(line, query).firstOrNull;
  if (first == null || first.$1 < 50) return line;
  final space = line.indexOf(' ', first.$1 - 30);
  final start = space >= 0 && space < first.$1 ? space + 1 : first.$1;
  return '…${line.substring(start)}';
}
