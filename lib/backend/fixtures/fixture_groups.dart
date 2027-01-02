import 'dart:async';
import 'dart:math';

import '../../core/errors/app_failure.dart';
import '../../features/groups/domain/group_chats.dart';
import '../../features/groups/domain/groups_repository.dart';
import '../../features/photos/domain/photos.dart';
import '../../features/voice/domain/voice.dart';
import '../../shared/models/content.dart';
import '../../shared/models/person.dart';
import 'fixture_backend.dart';

class _Entry {
  _Entry(this.id, this.by, this.text, {this.alias, this.parent});
  final String id;
  final Person by;
  String text;

  /// The name on the day of writing, on the anonymous side.
  final String? alias;
  final String? parent;
  final DateTime at = _later();

  static DateTime _last = DateTime(2000);

  /// Later than every entry before, also where the clock is coarse.
  static DateTime _later() {
    final now = DateTime.now();
    return _last = now.isAfter(_last)
        ? now
        : _last.add(const Duration(microseconds: 1));
  }

  bool removed = false;
}

class _Post extends _Entry {
  _Post(super.id, this.space, super.by, super.text, {super.alias});
  final GroupSpace space;
  final comments = <_Entry>[];
}

class _Message extends _Entry {
  _Message(
    super.id,
    this.space,
    super.by,
    super.text, {
    super.alias,
    super.parent,
    this.photos = const [],
    this.voice,
  });
  final GroupSpace space;
  final List<Photo> photos;
  final VoiceNote? voice;
}

class _Group {
  _Group(this.id, this.name, this.about, {required this.restricted});
  final String id;
  String name;
  String about;
  final bool restricted;
  final roles = <Person, GroupRole>{};
  final invited = <Person>{};
  final posts = <_Post>[];
  final aliases = <Person, String>{};
  final messages = <_Message>[];

  /// How many messages the reader has seen, by side.
  final read = <GroupSpace, String>{};
  final signals = {
    for (final space in GroupSpace.values) space: (changes: 0, removals: 0),
  };
  bool muted = false;
}

/// DEVELOPMENT ONLY, as [FixtureBackend]. The rules that matter are the
/// server's, in the migration, with their own tests.
class FixtureGroups implements GroupsRepository, GroupChatsRepository {
  FixtureGroups() {
    final film = _add('Film club (fixture)', 'Weekly films', false)
      ..roles[_me] = GroupRole.owner
      ..roles[lin] = GroupRole.member;
    film.posts
      ..add(_Post(_next(), GroupSpace.official, lin, 'Film on Friday at 7'))
      ..add(
        _Post(
          _next(),
          GroupSpace.anonymous,
          lin,
          'I slept last time',
          alias: _alias(film, lin),
        ),
      );
    film.messages
      ..add(
        _Message(
          _next(),
          GroupSpace.anonymous,
          lin,
          'I never liked that film',
          alias: _alias(film, lin),
        ),
      )
      // Last, so that the group opens on this side.
      ..add(_Message(_next(), GroupSpace.official, lin, 'Who brings snacks?'));
    _add('Running (fixture)', 'Every morning', false).roles[lin] =
        GroupRole.owner;
    _add('Class of 2027 (fixture)', '', true)
      ..roles[lin] = GroupRole.owner
      ..invited.add(_me);
  }

  static const _me = Person(
    id: 'dev-me',
    name: 'Dev Student',
    username: 'dev_student',
  );
  static const lin = Person(
    id: 'dev-lin',
    name: 'Lin (fixture)',
    username: 'lin',
  );
  static const omar = Person(
    id: 'dev-omar',
    name: 'Omar (fixture)',
    username: 'omar',
  );

  /// Given by hand on the server.
  bool restrictedAllowed = false;

  final _groups = <_Group>[];
  final _random = Random();
  int _count = 0;
  String _next() => 'group-item-${++_count}';

  _Group _add(String name, String about, bool restricted) {
    final group = _Group(_next(), name, about, restricted: restricted);
    _groups.add(group);
    return group;
  }

  /// Midnight in China.
  void nextDay() {
    for (final group in _groups) {
      group.aliases.clear();
    }
  }

  String _alias(_Group g, Person who) =>
      g.aliases[who] ??= 'Falcon ${1000 + _random.nextInt(9000)}';

  /// Lin (sample data only) answers a post. Returns the comment's id and the
  /// name it shows on the anonymous side.
  (String, String?) receiveComment(String post, String text) {
    final (g, p) = _findPost(post);
    final alias = p.space == GroupSpace.anonymous ? _alias(g, lin) : null;
    final comment = _Entry(_next(), lin, text, alias: alias);
    p.comments.add(comment);
    return (comment.id, alias);
  }

  /// Lin invites the reader to a new group. Returns its id.
  String receiveInvitation(String name) =>
      (_add(name, '', true)
            ..roles[lin] = GroupRole.owner
            ..invited.add(_me))
          .id;

  _Group _find(String id) => _groups.firstWhere(
    (g) =>
        g.id == id &&
        (!g.restricted || g.roles.containsKey(_me) || g.invited.contains(_me)),
    orElse: () => throw const AppFailure(FailureCode.gone),
  );

  _Group _inside(String id) {
    final group = _find(id);
    if (!group.roles.containsKey(_me)) {
      throw const AppFailure(FailureCode.permission);
    }
    return group;
  }

  Group _show(_Group g) => Group(
    id: g.id,
    name: g.name,
    description: g.about,
    restricted: g.restricted,
    members: g.roles.length,
    role: g.roles[_me],
    invited: g.invited.contains(_me),
    invitedBy: g.invited.contains(_me) ? lin.username : null,
  );

  Future<List<Group>> mine() async => [
    for (final g in _groups)
      if (g.roles.containsKey(_me)) _show(g),
  ];

  @override
  Future<List<Group>> invitations() async => [
    for (final g in _groups)
      if (g.invited.contains(_me)) _show(g),
  ];

  @override
  Future<List<Group>> discover(String search) async => [
    for (final g in _groups)
      if (!g.restricted &&
          !g.roles.containsKey(_me) &&
          g.name.toLowerCase().contains(search.toLowerCase()))
        _show(g),
  ];

  @override
  Future<Group> details(String group) async => _show(_find(group));

  @override
  Future<bool> mayCreateRestricted() async => restrictedAllowed;

  @override
  Future<String> create({
    required String name,
    required String description,
    required bool restricted,
  }) async {
    if (restricted && !restrictedAllowed) {
      throw const AppFailure(FailureCode.permission);
    }
    final group = _add(name, description, restricted);
    group.roles[_me] = GroupRole.owner;
    return group.id;
  }

  @override
  Future<void> edit(
    String group, {
    required String name,
    required String description,
  }) async => _inside(group)
    ..name = name
    ..about = description;

  @override
  Future<void> delete(String group) async => _groups.remove(_inside(group));

  @override
  Future<void> join(String group) async => _find(group)
    ..roles[_me] = GroupRole.member
    ..invited.remove(_me);

  @override
  Future<void> declineInvitation(String group) async =>
      _find(group).invited.remove(_me);

  @override
  Future<void> leave(String group) async => _inside(group).roles.remove(_me);

  @override
  Future<List<GroupMember>> members(String group) async => [
    for (final MapEntry(:key, :value) in _inside(group).roles.entries)
      GroupMember(key, value),
  ]..sort((a, b) => a.role.index.compareTo(b.role.index));

  @override
  Future<List<Person>> invited(String group) async => [
    ..._inside(group).invited,
  ];

  @override
  Future<Map<String, InviteResult>> invite(
    String group,
    List<String> names,
  ) async {
    final g = _inside(group);
    final results = <String, InviteResult>{};
    for (final name in names.map((n) => n.replaceAll('@', '').toLowerCase())) {
      final who = [_me, lin, omar].where((p) => p.username == name).firstOrNull;
      if (who != null && !g.roles.containsKey(who)) g.invited.add(who);
      results[name] = who == null
          ? InviteResult.unknown
          : g.roles.containsKey(who)
          ? InviteResult.member
          : InviteResult.invited;
    }
    return results;
  }

  @override
  Future<void> withdrawInvitation(String group, String username) async =>
      _inside(group).invited.removeWhere((p) => p.username == username);

  @override
  Future<void> removeMember(String group, String user) async =>
      _inside(group).roles.removeWhere((p, _) => p.id == user);

  @override
  Future<void> setRole(String group, String user, GroupRole role) async {
    final roles = _inside(group).roles;
    if (role == GroupRole.owner) roles[_me] = GroupRole.admin;
    roles[roles.keys.firstWhere((p) => p.id == user)] = role;
  }

  UserContent _content(ContentType type, _Entry e) =>
      UserContent(ref: ContentRef(type, e.id), text: e.removed ? '' : e.text);

  GroupPost _showPost(_Group g, _Post p) {
    final named = p.space == GroupSpace.official;
    return GroupPost(
      content: _content(ContentType.groupPost, p),
      groupId: g.id,
      space: p.space,
      createdAt: p.at,
      mine: p.by == _me,
      comments: p.comments.where((c) => !c.removed).length,
      author: named ? p.by : null,
      alias: p.alias,
    );
  }

  (_Group, _Post) _findPost(String id) {
    for (final g in _groups) {
      for (final p in g.posts) {
        if (p.id == id) return (_inside(g.id), p);
      }
    }
    throw const AppFailure(FailureCode.gone);
  }

  @override
  Future<List<GroupPost>> posts(
    String group,
    GroupSpace space, {
    String? before,
  }) async {
    final g = _inside(group);
    final all = [
      for (final p in g.posts.reversed)
        if (p.space == space) _showPost(g, p),
    ];
    final start = before == null
        ? 0
        : all.indexWhere((p) => p.id == before) + 1;
    return all.skip(start).take(GroupsRepository.pageSize).toList();
  }

  @override
  Future<GroupPost> post(String id) async {
    final (g, p) = _findPost(id);
    return _showPost(g, p);
  }

  @override
  Future<List<GroupComment>> comments(String post) async {
    final (_, p) = _findPost(post);
    final named = p.space == GroupSpace.official;
    return [
      for (final c in p.comments)
        GroupComment(
          content: _content(ContentType.groupComment, c),
          createdAt: c.at,
          mine: c.by == _me && !c.removed,
          removed: c.removed,
          parentId: c.parent,
          author: named && !c.removed ? c.by : null,
          alias: c.removed ? null : c.alias,
        ),
    ];
  }

  @override
  Future<void> addPost(String group, GroupSpace space, String text) async {
    final g = _inside(group);
    final alias = space == GroupSpace.anonymous ? _alias(g, _me) : null;
    g.posts.add(_Post(_next(), space, _me, text, alias: alias));
  }

  @override
  Future<void> addComment(String post, String text, {String? parentId}) async {
    final (g, p) = _findPost(post);
    final alias = p.space == GroupSpace.anonymous ? _alias(g, _me) : null;
    p.comments.add(_Entry(_next(), _me, text, alias: alias, parent: parentId));
  }

  @override
  Future<void> remove(ContentRef item) async {
    for (final g in _groups) {
      final gone = g.messages.where((m) => m.id == item.id).firstOrNull;
      if (gone != null) {
        g.messages.remove(gone);
        _signal(g, gone.space, removed: true);
      }
      g.posts.removeWhere((p) => p.id == item.id);
      for (final p in g.posts) {
        for (final c in p.comments) {
          if (c.id == item.id) c.removed = true;
        }
      }
    }
  }

  @override
  Future<String?> myAlias(String group) async => _inside(group).aliases[_me];

  final _signals = StreamController<void>.broadcast();

  void _signal(_Group g, GroupSpace space, {bool removed = false}) {
    final was = g.signals[space]!;
    g.signals[space] = (
      changes: was.changes + 1,
      removals: was.removals + (removed ? 1 : 0),
    );
    _signals.add(null);
  }

  void _say(
    _Group g,
    GroupSpace space,
    Person who,
    String text, {
    String? parent,
    List<Photo> photos = const [],
    VoiceNote? voice,
  }) {
    final alias = space == GroupSpace.anonymous ? _alias(g, who) : null;
    g.messages.add(
      _Message(
        _next(),
        space,
        who,
        text,
        alias: alias,
        parent: parent,
        photos: photos,
        voice: voice,
      ),
    );
    _signal(g, space);
  }

  /// Another student (sample data only) writes in the chat.
  void receiveMessage(
    String group,
    GroupSpace space,
    String text, {
    Person by = lin,
  }) => _say(_groups.firstWhere((g) => g.id == group), space, by, text);

  @override
  Stream<Map<GroupSide, GroupSignal>> watchSignals() async* {
    Map<GroupSide, GroupSignal> now() => {
      for (final g in _groups)
        if (g.roles.containsKey(_me))
          for (final MapEntry(:key, :value) in g.signals.entries)
            (g.id, key): value,
    };
    yield now();
    yield* _signals.stream.map((_) => now());
  }

  @override
  Future<List<GroupChat>> chats() async {
    GroupChatSide side(_Group g, GroupSpace space) {
      final all = [...g.messages.where((m) => m.space == space)];
      final last = all.lastOrNull;
      final seen = all.indexWhere((m) => m.id == g.read[space]);
      return GroupChatSide(
        lastText: last?.text,
        lastAt: last?.at,
        lastName: last?.alias ?? last?.by.name,
        lastMine: last?.by == _me,
        lastVoice: last?.voice != null,
        unread: all.skip(seen + 1).where((m) => m.by != _me).length,
      );
    }

    return [
      for (final g in _groups)
        if (g.roles.containsKey(_me))
          GroupChat(
            id: g.id,
            name: g.name,
            restricted: g.restricted,
            members: g.roles.length,
            muted: g.muted,
            official: side(g, GroupSpace.official),
            anonymous: side(g, GroupSpace.anonymous),
          ),
    ];
  }

  @override
  Future<List<GroupMessage>> messages(
    String group,
    GroupSpace space, {
    String? before,
    String? after,
  }) async {
    final all = [
      for (final m in _inside(group).messages)
        if (m.space == space)
          GroupMessage(
            content: _content(ContentType.groupMessage, m),
            sentAt: space == GroupSpace.official
                ? m.at
                : DateTime(
                    m.at.year,
                    m.at.month,
                    m.at.day,
                    m.at.hour,
                    m.at.minute,
                  ),
            mine: m.by == _me,
            author: space == GroupSpace.official ? m.by : null,
            alias: m.alias,
            replyTo: m.parent,
            photos: m.photos,
            voice: m.voice,
          ),
    ];
    final at = all.indexWhere((m) => m.id == (before ?? after));
    if (at < 0 && (before ?? after) != null) {
      throw const AppFailure(FailureCode.gone);
    }
    if (after != null) return all.sublist(at + 1);
    final end = before == null ? all.length : at;
    return all.sublist(max(0, end - GroupChatsRepository.pageSize), end);
  }

  @override
  Future<void> send(
    String group,
    GroupSpace space,
    String text, {
    List<String> photos = const [],
    String? voice,
    String? replyTo,
  }) async => _say(
    _inside(group),
    space,
    _me,
    text,
    parent: replyTo,
    photos: [for (final id in photos) Photo(id: id, width: 4, height: 3)],
    voice: voice == null ? null : VoiceNote(id: voice, seconds: 3),
  );

  @override
  Future<void> markRead(String messageId) async {
    for (final g in _groups) {
      for (final m in g.messages) {
        if (m.id == messageId && g.read[m.space] != messageId) {
          g.read[m.space] = messageId;
          _signal(g, m.space);
          return;
        }
      }
    }
  }

  @override
  Future<void> mute(String group, {required bool muted}) async {
    final g = _inside(group)..muted = muted;
    _signal(g, GroupSpace.official);
  }

  @override
  Future<bool> newToAnonymous() async => !_groups.any(
    (g) =>
        g.messages.any((m) => m.by == _me && m.space == GroupSpace.anonymous),
  );
}
