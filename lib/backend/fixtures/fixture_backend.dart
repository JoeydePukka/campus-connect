import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import '../../core/errors/app_failure.dart';
import '../../core/localization/app_language.dart';
import '../../core/text/text_language.dart';
import '../../features/alias_chats/domain/alias_chats_repository.dart';
import '../../features/anonymous/domain/anonymous_repository.dart';
import '../../features/authentication/domain/auth_repository.dart';
import '../../features/authoring/domain/authoring_repository.dart';
import '../../features/campus_feed/domain/feed_repository.dart';
import '../../features/friends/domain/friends_repository.dart';
import '../../features/groups/domain/groups_repository.dart';
import '../../features/messaging/domain/chat_receipts.dart';
import '../../features/messaging/domain/chat_theme.dart';
import '../../features/messaging/domain/messaging_repository.dart';
import '../../features/notifications/domain/notifications_repository.dart';
import '../../features/photos/domain/photos.dart';
import '../../features/profile/domain/interest.dart';
import '../../features/profile/domain/profile_repository.dart';
import '../../features/push/domain/push.dart';
import '../../features/safety/domain/safety_repository.dart';
import '../../features/search/domain/search_repository.dart';
import '../../features/stickers/domain/stickers.dart';
import '../../features/translation/domain/translation_provider.dart';
import '../../features/translation/models/translation.dart';
import '../../features/voice/domain/voice.dart';
import '../../features/voting/domain/votes.dart';
import '../../shared/live/live_updates.dart';
import '../../shared/models/content.dart';
import '../../shared/models/person.dart';
import '../backend_providers.dart';
import 'fixture_admin.dart';
import 'fixture_groups.dart';
import 'fixture_texts.dart';

/// DEVELOPMENT ONLY. An in-memory stand-in used when a build is started with
/// `DEV_FIXTURES=true`. Accounts are not checked, nothing is saved, and the app
/// shows a permanent banner while it is active.
class FixtureBackend
    implements
        AuthRepository,
        AuthoringRepository,
        FeedRepository,
        LiveUpdates,
        MessagingRepository,
        PhotosRepository,
        ProfileRepository,
        SafetyRepository,
        TranslationProvider,
        VoiceRepository,
        VotesRepository {
  FixtureBackend({
    this.latency = const Duration(milliseconds: 350),
    SessionUser? signedInAs,
  }) : _user = signedInAs {
    _seed();
  }

  static Backend create({
    Duration latency = const Duration(milliseconds: 350),
    SessionUser? signedInAs,
  }) => FixtureBackend(latency: latency, signedInAs: signedInAs).asBackend();

  @override
  Stream<LiveArea> watchChanges() => _live.stream;

  /// Any notification, as the server's triggers would write it.
  void receiveNotification(AppNotification item) {
    _notifications.insert(0, item);
    _notificationChanges.add(null);
  }

  /// Something changed, as the live server would say.
  void announce(LiveArea area) => _live.add(area);

  /// Lin publishes something while the app is open.
  void receivePost(String text, {bool announced = true}) {
    final content = _add(ContentType.post, text);
    _posts.insert(
      0,
      Post(
        id: content.ref.id,
        author: _lin,
        content: content,
        createdAt: DateTime.now(),
        commentCount: 0,
      ),
    );
    if (announced) _live.add(LiveArea.feed);
  }

  /// Someone comments in the first discussion while the app is open. [sentAt]
  /// lets it arrive out of order. Returns the comment's id.
  String receiveAnonymousComment(
    String text, {
    int alias = 1,
    DateTime? sentAt,
    String? parentId,
  }) {
    final threadId = _threads.last.id;
    final content = _add(ContentType.anonymousComment, text);
    _anonymousComments[threadId]!.add(
      AnonymousComment(
        id: content.ref.id,
        parentId: parentId,
        aliasNumber: alias,
        content: content,
        createdAt: sentAt ?? DateTime.now(),
      ),
    );
    final mentions = _mentions(threadId, text, alias);
    if (mentions.contains(_aliases[threadId]![_user?.id])) {
      _notifications.insert(
        0,
        AppNotification(
          id: 'dev-n-${_nextId++}',
          kind: NotificationKind.anonymousMention,
          aliasNumber: alias,
          threadId: threadId,
          anonymousCommentId: content.ref.id,
          createdAt: DateTime.now(),
          read: false,
        ),
      );
      _notificationChanges.add(null);
    }
    _live.add(LiveArea.anonymous);
    return content.ref.id;
  }

  /// As on the server: only aliases that can be seen in the discussion.
  Set<int> _mentions(String threadId, String text, int writer) =>
      mentionsIn(text).intersection({
        0,
        for (final c
            in _anonymousComments[threadId] ?? const <AnonymousComment>[])
          if (!_deleted.contains(c.id)) c.aliasNumber,
      })..remove(writer);

  /// João writes in the open named chat. [sentAt] lets it arrive out of order.
  void receiveMessage(
    String text, {
    DateTime? sentAt,
    List<String> photos = const [],
    String? voice,
  }) {
    final content = _add(ContentType.message, text);
    _attach(content, photos);
    _messages['dev-chat-1']!.add(
      ChatMessage(
        id: content.ref.id,
        senderId: _joao.id,
        content: content,
        sentAt: sentAt ?? DateTime.now(),
        photos: _photosOf[content.ref.id]!,
        voice: _note(voice),
      ),
    );
    _messageChanges.add(null);
  }

  // The other side of an alias chat, so that tests and previews can play it.

  /// Another student (sample data only) comments in a discussion of the reader.
  void receiveAnswerInMyDiscussion(String threadId, String body) {
    final aliases = _aliases[threadId]!;
    final alias = aliases[_lin.id] ??= aliases.length;
    final content = _add(ContentType.anonymousComment, body);
    (_anonymousComments[threadId] ??= []).add(
      AnonymousComment(
        id: content.ref.id,
        aliasNumber: alias,
        content: content,
        createdAt: DateTime.now(),
      ),
    );
    _notifications
      ..removeWhere((n) => n.threadId == threadId)
      ..insert(
        0,
        AppNotification(
          id: 'dev-n-${_nextId++}',
          kind: NotificationKind.anonymousComment,
          aliasNumber: alias,
          threadId: threadId,
          anonymousCommentId: content.ref.id,
          createdAt: DateTime.now(),
          read: false,
        ),
      );
    _live.add(LiveArea.anonymous);
    _notificationChanges.add(null);
  }

  void _aliasNotice(_AliasRecord c, NotificationKind kind) {
    _notifications.insert(
      0,
      AppNotification(
        id: 'dev-n-${_nextId++}',
        kind: kind,
        aliasNumber: _aliases[c.threadId]![c.other.id],
        aliasChatId: c.id,
        createdAt: DateTime.now(),
        read: false,
      ),
    );
    _notificationChanges.add(null);
  }

  void _addAliasMessage(
    _AliasRecord c,
    String text, {
    required bool mine,
    String? replyTo,
    List<String> photos = const [],
    String? voice,
  }) {
    if (voice == null) _checkComplete(text, photos);
    final content = _add(ContentType.anonymousMessage, text);
    _attach(content, photos);
    c.messages.add(
      AliasMessage(
        id: content.ref.id,
        mine: mine,
        content: content,
        sentAt: DateTime.now(),
        replyTo: replyTo,
        photos: _photosOf[content.ref.id]!,
        voice: _note(voice),
      ),
    );
    _messageChanges.add(null);
  }

  void _befriendIfAgreed(_AliasRecord c) {
    if (!c.askedByMe || !c.askedByThem) return;
    _friendRecords
      ..removeWhere((r) => r.other.id == c.other.id)
      ..add(
        _FriendRecord(
          id: 'dev-fr-${_nextId++}',
          other: c.other,
          sentByMe: false,
          accepted: true,
          createdAt: DateTime.now(),
        ),
      );
  }

  /// USX1 of the first discussion asks the signed-in student to chat.
  void receiveAliasRequest() {
    final threadId = _threads.last.id;
    final aliases = _aliases[threadId]!;
    aliases[_user!.id] ??= aliases.length;
    final c = _AliasRecord(
      id: 'dev-alias-${_nextId++}',
      threadId: threadId,
      other: _amina,
      fromMe: false,
    );
    _aliasChats.insert(0, c);
    _aliasNotice(c, NotificationKind.aliasRequest);
  }

  void acceptMyAliasRequest() {
    final c = _aliasChats.first..opened = AliasChatStatus.open;
    _aliasNotice(c, NotificationKind.aliasAccepted);
  }

  void receiveAliasMessage(String text) {
    _addAliasMessage(_aliasChats.first, text, mine: false);
    _aliasNotice(_aliasChats.first, NotificationKind.aliasMessage);
  }

  /// The other student's app loads a named chat, or they open and read a chat.
  /// What this device has said about typing.
  final typed = <(String, bool)>[];
  final _otherTyping = <String, DateTime?>{};

  /// The other student starts, goes on or stops.
  void otherTypes(String chatId, {bool typing = true}) {
    final before = _otherTyping[chatId] ?? DateTime(2026);
    _otherTyping[chatId] = typing
        ? before.add(const Duration(seconds: 1))
        : null;
    _messageChanges.add(null);
  }

  void otherReceives(String chatId) => _reach(_otherDelivered, chatId);
  void otherReads(String chatId) => _reach(_otherRead, chatId);

  void _reach(Map<String, DateTime> positions, String chatId) {
    final mine = _written(chatId).where((m) => m.mine);
    if (mine.isNotEmpty) positions[chatId] = mine.last.at;
    _messageChanges.add(null);
  }

  /// A chat of either kind, oldest first.
  List<({String id, bool mine, String text, bool voice, DateTime at})> _written(
    String chatId,
  ) => [
    for (final m in _messages[chatId] ?? const <ChatMessage>[])
      (
        id: m.id,
        mine: m.senderId == _user!.id,
        text: m.content.text,
        voice: m.voice != null,
        at: m.sentAt,
      ),
    for (final c in _aliasChats)
      if (c.id == chatId)
        for (final m in c.messages)
          (
            id: m.id,
            mine: m.mine,
            text: m.content.text,
            voice: m.voice != null,
            at: m.sentAt,
          ),
  ]..sort((a, b) => a.at.compareTo(b.at));

  void receiveCloseFriendAsk() {
    final c = _aliasChats.first..askedByThem = true;
    _befriendIfAgreed(c);
    _aliasNotice(c, NotificationKind.aliasClose);
  }

  void endAliasChatFromOtherSide() =>
      _aliasChats.first.opened = AliasChatStatus.ended;

  Backend asBackend({
    AnonymousRepository? anonymous,
    NotificationsRepository? notifications,
  }) => Backend(
    auth: this,
    feed: this,
    anonymous: anonymous ?? _FixtureAnonymous(this),
    votes: this,
    authoring: this,
    photos: this,
    voice: this,
    stickers: stickers,
    aliasChats: _FixtureAliasChats(this),
    messaging: this,
    receipts: _FixtureReceipts(this),
    friends: _FixtureFriends(this),
    groups: groups,
    search: search,
    notifications: notifications ?? _FixtureNotifications(this),
    live: this,
    push: _FixturePush(this),
    profiles: this,
    safety: this,
    translation: this,
    admin: admin,
  );

  final groups = FixtureGroups();
  late final search = FixtureSearch(this);

  static const me = SessionUser(
    id: 'dev-me',
    name: 'Dev Student',
    username: 'dev_student',
  );
  static const _lin = Person(
    id: 'dev-lin',
    name: 'Lin (fixture)',
    username: 'lin_92',
  );
  static const _amina = Person(
    id: 'dev-amina',
    name: 'Amina (fixture)',
    username: 'amina',
  );
  static const _joao = Person(
    id: 'dev-joao',
    name: 'João (fixture)',
    username: 'joao_photos',
  );
  static const _people = [_lin, _amina, _joao];

  final Duration latency;
  int translationCalls = 0;

  SessionUser? _user;
  final _session = StreamController<SessionUser?>.broadcast();
  final _messageChanges = StreamController<void>.broadcast();
  final _contents = <ContentRef, UserContent>{};
  final _posts = <Post>[];
  final _comments = <String, List<PostComment>>{};
  final _threads = <AnonymousThread>[];
  final _anonymousComments = <String, List<AnonymousComment>>{};
  final _aliases = <String, Map<String, int>>{};
  final _votes = <String, Votes>{};
  final _edited = <String, UserContent>{};

  /// Comments that are only placeholders.
  final _deleted = <String>{};
  final _commentKeys = <String>{};
  final _photoFiles = <String, Uint8List>{};

  late final stickers = FixtureStickers(this);
  final admin = FixtureAdmin();

  /// Photos by the id of the item they belong to.
  final _photosOf = <String, List<Photo>>{};

  /// Width and height given to photos that are attached from now on.
  (int, int) photoShape = (4, 3);
  final _conversations = <Conversation>[];
  final _messages = <String, List<ChatMessage>>{};

  /// By chat. What is older than the app's start counts as read.
  final _readUntil = <String, DateTime>{};
  final _otherDelivered = <String, DateTime>{};
  final _otherRead = <String, DateTime>{};
  // A little earlier, as the clock may not move on before the first message.
  final _started = DateTime.now().subtract(const Duration(seconds: 1));
  final _blocked = <String>{};
  final _friendRecords = <_FriendRecord>[];
  final _notifications = <AppNotification>[];
  final _aliasChats = <_AliasRecord>[];

  /// Messages this app has reported as delivered.
  final confirmed = <String>[];

  /// Devices the server would notify.
  final pushDevices = <String>{};
  final _live = StreamController<LiveArea>.broadcast();
  final _notificationChanges = StreamController<void>.broadcast();
  UserContent? _biography;
  int _nextId = 0;

  Future<void> _wait() =>
      latency == Duration.zero ? Future.value() : Future<void>.delayed(latency);

  UserContent _add(ContentType type, String text, [AppLanguage? language]) {
    final content = UserContent(
      ref: ContentRef(type, 'dev-${_nextId++}'),
      text: text,
      language: language ?? detectByScript(text),
    );
    _contents[content.ref] = content;
    return content;
  }

  UserContent _fixture(ContentType type, FixtureText text) =>
      _add(type, text.original, text.source);

  void _seed() {
    final now = DateTime.now();
    const texts = [
      FixtureTexts.restaurant,
      FixtureTexts.football,
      FixtureTexts.library,
      FixtureTexts.exchange,
      FixtureTexts.music,
      FixtureTexts.bicycle,
    ];
    for (final (i, text) in texts.indexed) {
      final content = _fixture(ContentType.post, text);
      _votes[content.ref.id] = Votes(score: (i * 5) % 13);
      _posts.add(
        Post(
          id: content.ref.id,
          author: _people[i % _people.length],
          content: content,
          createdAt: now.subtract(Duration(minutes: 7 + i * 53)),
          commentCount: 0,
        ),
      );
    }
    final first = _posts.first.id;
    final comment = PostComment(
      id: 'dev-c0',
      author: _lin,
      content: _fixture(ContentType.comment, FixtureTexts.noodles),
      createdAt: now.subtract(const Duration(minutes: 5)),
    );
    _comments[first] = [
      comment,
      PostComment(
        id: 'dev-c1',
        parentId: comment.id,
        author: _amina,
        content: _fixture(ContentType.comment, FixtureTexts.thanks),
        createdAt: now.subtract(const Duration(minutes: 3)),
      ),
    ];

    final thread = _fixture(ContentType.anonymousThread, FixtureTexts.homesick);
    _threads.add(
      AnonymousThread(
        id: thread.ref.id,
        content: thread,
        createdAt: now.subtract(const Duration(hours: 2)),
        commentCount: 0,
      ),
    );
    _aliases[thread.ref.id] = {_joao.id: 0, _amina.id: 1};
    _anonymousComments[thread.ref.id] = [
      AnonymousComment(
        id: 'dev-a0',
        aliasNumber: 1,
        content: _fixture(ContentType.anonymousComment, FixtureTexts.normal),
        createdAt: now.subtract(const Duration(hours: 1)),
      ),
    ];

    _conversations.addAll(const [
      Conversation(
        id: 'dev-chat-1',
        other: _joao,
        status: ConversationStatus.accepted,
        requestedByMe: false,
      ),
      Conversation(
        id: 'dev-chat-2',
        other: _amina,
        status: ConversationStatus.pending,
        requestedByMe: false,
      ),
    ]);
    _messages['dev-chat-1'] = [
      ChatMessage(
        id: 'dev-m0',
        senderId: _joao.id,
        content: _fixture(ContentType.message, FixtureTexts.study),
        sentAt: now.subtract(const Duration(minutes: 12)),
      ),
    ];
    _biography = _fixture(ContentType.biography, FixtureTexts.biography);

    // Amina has asked to be friends; João already is a friend.
    _friendRecords.addAll([
      _FriendRecord(
        id: 'dev-fr-0',
        other: _amina,
        sentByMe: false,
        createdAt: now.subtract(const Duration(hours: 3)),
      ),
      _FriendRecord(
        id: 'dev-fr-1',
        other: _joao,
        sentByMe: true,
        accepted: true,
        createdAt: now.subtract(const Duration(days: 2)),
      ),
    ]);

    _notifications.addAll([
      AppNotification(
        id: 'dev-n0',
        kind: NotificationKind.message,
        actor: _joao,
        createdAt: now.subtract(const Duration(minutes: 12)),
        read: false,
        conversationId: 'dev-chat-1',
      ),
      AppNotification(
        id: 'dev-n1',
        kind: NotificationKind.friendRequest,
        actor: _amina,
        createdAt: now.subtract(const Duration(hours: 3)),
        read: false,
      ),
      AppNotification(
        id: 'dev-n2',
        kind: NotificationKind.reply,
        actor: _lin,
        createdAt: now.subtract(const Duration(days: 1)),
        read: true,
        postId: first,
        commentId: comment.id,
      ),
    ]);
  }

  // Authentication ---------------------------------------------------------

  @override
  Stream<SessionUser?> watchSession() async* {
    yield _user;
    yield* _session.stream;
  }

  void _setUser(SessionUser? user) {
    _user = user;
    _session.add(user);
  }

  @override
  Future<void> signIn({required String email, required String password}) async {
    await _wait();
    _setUser(me);
  }

  @override
  Future<void> signUp({
    required String email,
    required String password,
    required String displayName,
    required String username,
    required AppLanguage language,
  }) async {
    await _wait();
    _claim(username);
    if (requiresEmailConfirmation) {
      throw const AppFailure(FailureCode.confirmEmail);
    }
    _setUser(
      SessionUser(
        id: me.id,
        name: displayName,
        username: username,
        preferredLanguage: language,
      ),
    );
  }

  /// Usernames someone else took, besides those of the sample people.
  final takenUsernames = <String>{};

  /// As if the server could not be reached for the check alone.
  bool usernameCheckFails = false;

  void _claim(String username) {
    if (takenUsernames.contains(username) ||
        _people.any((p) => p.username == username)) {
      throw const AppFailure(FailureCode.usernameTaken);
    }
  }

  @override
  Future<UsernameStatus> checkUsername(String username) async {
    await _wait();
    if (usernameCheckFails) throw const AppFailure(FailureCode.network);
    if (!usernamePattern.hasMatch(username) ||
        RegExp(r'^(usx_*[0-9]*|admin)$').hasMatch(username)) {
      return UsernameStatus.invalid;
    }
    try {
      _claim(username);
      return UsernameStatus.available;
    } on AppFailure {
      return UsernameStatus.taken;
    }
  }

  @override
  Future<void> chooseUsername(String username) async {
    await _wait();
    if (profileFailure case final failure?) {
      profileFailure = null;
      throw failure;
    }
    _claim(username);
    _setUser(_changed(username: username));
  }

  SessionUser _changed({
    String? name,
    String? username,
    (String?,)? avatar,
    AppLanguage? language,
  }) {
    final user = _user!;
    return SessionUser(
      id: user.id,
      name: name ?? user.name,
      username: username ?? user.username,
      avatar: avatar == null ? user.avatar : avatar.$1,
      preferredLanguage: language ?? user.preferredLanguage,
      mustChooseUsername: user.mustChooseUsername && username == null,
    );
  }

  /// As on the live server. Off, so that trying the app needs no email.
  bool requiresEmailConfirmation = false;

  /// Addresses that were sent another confirmation link.
  final List<String> confirmationsResent = [];

  /// The code that fixtures accept.
  static const confirmationCode = '123456';

  @override
  Future<void> confirmEmail({
    required String email,
    required String code,
  }) async {
    await _wait();
    if (code != confirmationCode) {
      throw const AppFailure(FailureCode.codeWrong);
    }
    _setUser(me);
  }

  @override
  Future<void> resendConfirmation(String email) async {
    await _wait();
    confirmationsResent.add(email);
  }

  @override
  bool openedExpiredLink = false;

  @override
  Future<void> requestPasswordReset(String email) => _wait();

  /// What opening an emailed reset link does. There is no email in fixtures.
  void openResetLink() => _setUser(
    SessionUser(
      id: me.id,
      name: me.name,
      username: me.username,
      preferredLanguage: me.preferredLanguage,
      mustSetPassword: true,
    ),
  );

  @override
  Future<void> setNewPassword(String password) async {
    await _wait();
    _setUser(me);
  }

  @override
  Future<void> signOut() async => _setUser(null);

  @override
  Future<void> savePreferredLanguage(AppLanguage language) async {
    final user = _user;
    if (user == null) return;
    _user = _changed(language: language);
  }

  // Feed -------------------------------------------------------------------

  @override
  Future<String> upload(Uint8List jpeg) async {
    await _wait();
    final id = 'dev-photo-${_photoFiles.length}';
    _photoFiles[id] = jpeg;
    return id;
  }

  @override
  Future<Uint8List> download(String id) async => _photoFiles[id]!;

  final themes = <String, ChatTheme>{};
  bool refuseTheme = false;

  final _voiceFiles = <String, Uint8List>{};

  @override
  Future<String> uploadVoice(Uint8List recording) async {
    await _wait();
    final id = 'dev-voice-${_voiceFiles.length}';
    _voiceFiles[id] = recording;
    return id;
  }

  @override
  Future<Uint8List> downloadVoice(String id) async => _voiceFiles[id]!;

  VoiceNote? _note(String? id) => id == null
      ? null
      : VoiceNote(id: id, seconds: voiceSeconds(_voiceFiles[id]!));

  /// Refuses what has neither words nor anything attached.
  void _checkComplete(String body, List<String> photos, [String? sticker]) {
    if (body.trim().isEmpty && photos.isEmpty && sticker == null) {
      throw const AppFailure(FailureCode.tooLong);
    }
  }

  void _attach(UserContent content, List<String> photos) =>
      _photosOf[content.ref.id] = [
        for (final id in photos)
          Photo(id: id, width: photoShape.$1, height: photoShape.$2),
      ];

  /// How long authors may edit. Tests shorten it.
  Duration editWindow = const Duration(minutes: 5);

  UserContent _shown(UserContent content, DateTime createdAt) {
    final current = _edited[content.ref.id] ?? content;
    return UserContent(
      ref: current.ref,
      text: _deleted.contains(content.ref.id) ? '' : current.text,
      language: current.language,
      edited:
          _edited.containsKey(content.ref.id) &&
          !_deleted.contains(content.ref.id),
      editableUntil: createdAt.add(editWindow),
    );
  }

  /// Everything the signed-in student wrote: its text and when.
  Map<String, (UserContent, DateTime)> _mine() {
    final me = _user!.id;
    return {
      for (final p in _posts)
        if (p.author.id == me) p.content.ref.id: (p.content, p.createdAt),
      for (final c in _comments.values.expand((c) => c))
        if (c.author.id == me) c.content.ref.id: (c.content, c.createdAt),
      for (final t in _threads)
        if (_aliases[t.id]?[me] == 0)
          t.content.ref.id: (t.content, t.createdAt),
      for (final MapEntry(key: thread, value: list)
          in _anonymousComments.entries)
        for (final c in list)
          if (_aliases[thread]?[me] == c.aliasNumber)
            c.content.ref.id: (c.content, c.createdAt),
    }..removeWhere((id, _) => _deleted.contains(id));
  }

  @override
  Future<void> edit(ContentRef item, String text) async {
    await _wait();
    final mine = _mine()[item.id];
    if (mine == null) throw const AppFailure(FailureCode.permission);
    final current = _shown(mine.$1, mine.$2);
    if (!current.canEdit) throw const AppFailure(FailureCode.editExpired);
    if (current.ref != item) throw const AppFailure(FailureCode.editConflict);
    final next = UserContent(
      ref: ContentRef(item.type, item.id, version: item.version + 1),
      text: text,
      language: detectByScript(text),
    );
    _edited[item.id] = next;
    _contents[next.ref] = next;
  }

  final _reported = <String>{};

  /// Someone else reports [item]; [resolveReports] is what a moderator does.
  void receiveReport(ContentRef item) => _reported.add(item.id);
  void resolveReports() => _reported.clear();

  @override
  Future<void> delete(ContentRef item) async {
    await _wait();
    if (!_mine().containsKey(item.id)) {
      throw const AppFailure(FailureCode.permission);
    }
    if ({
      item.id,
      if (item.type == ContentType.post)
        for (final c in _comments[item.id] ?? const <PostComment>[]) c.id,
      if (item.type == ContentType.anonymousThread)
        for (final c
            in _anonymousComments[item.id] ?? const <AnonymousComment>[])
          c.id,
    }.any(_reported.contains)) {
      throw const AppFailure(FailureCode.underReview);
    }
    switch (item.type) {
      case ContentType.post:
        _posts.removeWhere((p) => p.content.ref.id == item.id);
        _comments.remove(item.id);
      case ContentType.anonymousThread:
        _threads.removeWhere((t) => t.content.ref.id == item.id);
        _anonymousComments.remove(item.id);
      default:
        _photosOf.remove(item.id);
        stickers._sent.remove(item.id);
        _votes.remove(item.id);
        _deleted.add(item.id);
        for (final list in _comments.values) {
          _prune(list, (c) => c.id, (c) => c.parentId, (c) => c.content);
        }
        for (final list in _anonymousComments.values) {
          _prune(list, (c) => c.id, (c) => c.parentId, (c) => c.content);
        }
    }
  }

  /// Placeholders stay only while something answers them.
  void _prune<T>(
    List<T> list,
    String Function(T) id,
    String? Function(T) parent,
    UserContent Function(T) content,
  ) {
    var before = -1;
    while (before != list.length) {
      before = list.length;
      final answered = {for (final c in list) parent(c)};
      list.removeWhere(
        (c) =>
            _deleted.contains(content(c).ref.id) && !answered.contains(id(c)),
      );
    }
  }

  Votes _votesOn(UserContent content) =>
      _votes[content.ref.id] ?? const Votes();

  @override
  Future<void> cast(ContentRef item, Vote? vote) async {
    _votes[item.id] = (_votes[item.id] ?? const Votes()).after(vote);
  }

  Post _withCount(Post p) => Post(
    id: p.id,
    author: p.author,
    content: _shown(p.content, p.createdAt),
    createdAt: p.createdAt,
    commentCount: (_comments[p.id] ?? const [])
        .where((c) => !_deleted.contains(c.content.ref.id))
        .length,
    votes: _votesOn(p.content),
    photos: _photosOf[p.content.ref.id] ?? const [],
  );

  @override
  Future<List<Post>> fetchPosts() async {
    await _wait();
    return [
      for (final p in _posts)
        if (!_blocked.contains(p.author.id)) _withCount(p),
    ];
  }

  @override
  Future<Post> fetchPost(String postId) async {
    await _wait();
    return _withCount(
      _posts.firstWhere(
        (p) => p.id == postId,
        orElse: () => throw const AppFailure(FailureCode.gone),
      ),
    );
  }

  @override
  Future<void> createPost(String body, {List<String> photos = const []}) async {
    await _wait();
    _checkComplete(body, photos);
    final content = _add(ContentType.post, body);
    _attach(content, photos);
    _posts.insert(
      0,
      Post(
        id: content.ref.id,
        author: _user!,
        content: content,
        createdAt: DateTime.now(),
        commentCount: 0,
      ),
    );
  }

  @override
  Future<List<PostComment>> fetchComments(String postId) async {
    await _wait();
    return [
      for (final c in _comments[postId] ?? const <PostComment>[])
        if (!_blocked.contains(c.author.id))
          PostComment(
            id: c.id,
            parentId: c.parentId,
            deleted: _deleted.contains(c.content.ref.id),
            author: c.author,
            content: _shown(c.content, c.createdAt),
            createdAt: c.createdAt,
            votes: _votesOn(c.content),
            photos: _photosOf[c.content.ref.id] ?? const [],
            sticker: stickers._sent[c.content.ref.id]?.$1,
          ),
    ];
  }

  @override
  Future<void> addComment(
    String postId,
    String body, {
    String? parentId,
    List<String> photos = const [],
    String? sticker,
  }) async {
    await _wait();
    _checkComplete(body, photos, sticker);
    stickers._check(sticker);
    final content = _add(ContentType.comment, body);
    _attach(content, photos);
    stickers._send(content.ref, sticker);
    (_comments[postId] ??= []).add(
      PostComment(
        id: content.ref.id,
        parentId: parentId,
        author: _user!,
        content: content,
        createdAt: DateTime.now(),
      ),
    );
  }

  // Messaging --------------------------------------------------------------

  @override
  Future<List<Conversation>> fetchConversations() async {
    await _wait();
    return [
      for (final c in _conversations)
        if (!_blocked.contains(c.other.id)) c,
    ];
  }

  @override
  Future<String> requestConversation(String userId) async {
    await _wait();
    for (final c in _conversations) {
      if (c.other.id == userId) return c.id;
    }
    final id = 'dev-chat-${_nextId++}';
    _conversations.insert(
      0,
      Conversation(
        id: id,
        other: _people.firstWhere((p) => p.id == userId),
        status: ConversationStatus.pending,
        requestedByMe: true,
      ),
    );
    return id;
  }

  @override
  Future<void> acceptConversation(String conversationId) async {
    await _wait();
    final i = _conversations.indexWhere((c) => c.id == conversationId);
    _conversations[i] = Conversation(
      id: conversationId,
      other: _conversations[i].other,
      status: ConversationStatus.accepted,
      requestedByMe: _conversations[i].requestedByMe,
    );
  }

  @override
  Stream<List<ChatMessage>> watchMessages(String conversationId) async* {
    List<ChatMessage> current() => [...?_messages[conversationId]];
    yield current();
    yield* _messageChanges.stream.map((_) => current());
  }

  @override
  Future<void> sendMessage(
    String conversationId,
    String body, {
    String? replyTo,
    List<String> photos = const [],
    String? voice,
  }) async {
    if (voice == null) _checkComplete(body, photos);
    final content = _add(ContentType.message, body);
    _attach(content, photos);
    (_messages[conversationId] ??= []).add(
      ChatMessage(
        id: content.ref.id,
        senderId: _user!.id,
        content: content,
        sentAt: DateTime.now(),
        replyTo: replyTo,
        photos: _photosOf[content.ref.id]!,
        voice: _note(voice),
      ),
    );
    _messageChanges.add(null);
  }

  // Profile and safety -----------------------------------------------------

  @override
  Future<Profile> fetchProfile(String userId) async {
    await _wait();
    if (userId == _user!.id) {
      return Profile(
        person: _user!,
        biography: _biography!,
        interests: interests,
      );
    }
    return Profile(
      person: _people.firstWhere((p) => p.id == userId),
      biography: UserContent(
        ref: ContentRef(ContentType.biography, userId),
        text: FixtureTexts.biography.original,
        language: FixtureTexts.biography.source,
      ),
      interests: const [Interest.photography, Interest.coffee],
    );
  }

  /// The signed-in student's own.
  List<Interest> interests = const [];

  @override
  Future<void> updateInterests(List<Interest> interests) => _changeProfile(() {
    this.interests = [...interests];
    return _user!;
  });

  /// Makes the next change of the profile picture or name fail.
  AppFailure? profileFailure;

  Future<void> _changeProfile(SessionUser Function() change) async {
    await _wait();
    if (profileFailure case final failure?) {
      profileFailure = null;
      throw failure;
    }
    _user = change();
  }

  @override
  Future<void> updateDisplayName(String name) =>
      _changeProfile(() => _changed(name: name));

  @override
  Future<void> uploadAvatar(Uint8List jpeg) => _changeProfile(() {
    final id = 'dev-avatar-${_photoFiles.length}';
    _photoFiles[id] = jpeg;
    return _changed(avatar: (id,));
  });

  @override
  Future<void> removeAvatar() =>
      _changeProfile(() => _changed(avatar: (null,)));

  @override
  Future<Uint8List> downloadAvatar(String avatar) async => _photoFiles[avatar]!;

  @override
  Future<void> updateBiography(String text) async {
    await _wait();
    final old = _biography!.ref;
    _contents.remove(old);
    _biography = UserContent(
      ref: ContentRef(old.type, old.id, version: old.version + 1),
      text: text,
      language: detectByScript(text),
    );
    _contents[_biography!.ref] = _biography!;
  }

  @override
  Future<List<Post>> fetchMyPosts() async {
    await _wait();
    final me = _user!.id;
    return [
      for (final p in _posts)
        if (p.author.id == me) _withCount(p),
    ];
  }

  @override
  Future<List<MyComment>> fetchMyComments() async {
    await _wait();
    final me = _user!.id;
    final mine = <MyComment>[];
    for (final entry in _comments.entries) {
      final post = _posts.where((p) => p.id == entry.key).firstOrNull;
      // Like the database, hide comments under posts the reader cannot see.
      if (post == null || _blocked.contains(post.author.id)) continue;
      for (final c in entry.value) {
        if (c.author.id != me || _deleted.contains(c.content.ref.id)) continue;
        mine.add(
          MyComment(
            id: c.id,
            postId: entry.key,
            content: _shown(c.content, c.createdAt),
            createdAt: c.createdAt,
            postPreview: _shown(post.content, post.createdAt).text,
            hasSticker: stickers._sent.containsKey(c.content.ref.id),
          ),
        );
      }
    }
    mine.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return mine;
  }

  /// Same rule as `my_anonymous_activity()`: only entries whose alias in that
  /// thread belongs to the signed-in student. Nothing here takes a user id.
  @override
  Future<List<MyAnonymousActivity>> fetchMyAnonymousActivity() async {
    await _wait();
    final me = _user!.id;
    final mine = <MyAnonymousActivity>[];
    for (final thread in _threads) {
      final alias = _aliases[thread.id]?[me];
      if (alias == null) continue;
      if (alias == 0) {
        mine.add(
          MyAnonymousActivity(
            kind: AnonymousActivityKind.thread,
            id: thread.id,
            threadId: thread.id,
            content: _shown(thread.content, thread.createdAt),
            createdAt: thread.createdAt,
            threadPreview: _shown(thread.content, thread.createdAt).text,
          ),
        );
      }
      for (final c in _anonymousComments[thread.id] ?? const []) {
        if (c.aliasNumber != alias || _deleted.contains(c.content.ref.id)) {
          continue;
        }
        mine.add(
          MyAnonymousActivity(
            kind: AnonymousActivityKind.comment,
            id: c.id,
            threadId: thread.id,
            content: _shown(c.content, c.createdAt),
            createdAt: c.createdAt,
            threadPreview: _shown(thread.content, thread.createdAt).text,
            hasSticker: stickers._sent.containsKey(c.content.ref.id),
          ),
        );
      }
    }
    mine.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return mine;
  }

  @override
  Future<void> report(ContentRef content, ReportReason reason) => _wait();

  @override
  Future<void> block(String userId) async {
    await _wait();
    _blocked.add(userId);
  }

  // Translation ------------------------------------------------------------

  /// Knows only the hand-written fixture translations. Anything typed during
  /// development fails, which also exercises the error and Retry states.
  @override
  Future<Translation> translate(TranslationRequest request) async {
    await _wait();
    translationCalls++;
    final content = _contents[request.content];
    if (content == null) throw const AppFailure(FailureCode.permission);
    for (final text in FixtureTexts.all) {
      if (text.original == content.text) {
        return Translation(
          text: text.into(request.target),
          source: text.source,
          target: request.target,
          engine: 'fixture/1',
        );
      }
    }
    throw const AppFailure(FailureCode.translationUnavailable);
  }
}

class _FriendRecord {
  _FriendRecord({
    required this.id,
    required this.other,
    required this.sentByMe,
    required this.createdAt,
    this.accepted = false,
  });

  final String id;
  final Person other;
  final bool sentByMe;
  final DateTime createdAt;
  bool accepted;
}

/// Follows the same rules as the database functions, for one signed-in student.
/// Sample data only. The rules that matter are the server's, in the migration,
/// with their own tests.
class FixtureSearch implements SearchRepository {
  FixtureSearch(this._store);
  final FixtureBackend _store;
  bool _findable = true;

  /// Students who chose not to be found, by id.
  final hidden = <String>{};

  /// What the app asked for.
  final asked = <(SearchKind, String)>[];

  bool _has(String text, String query) =>
      searchWords(query).every((word) => matchesIn(text, word).isNotEmpty);

  @override
  Future<List<SearchHit>> find(
    SearchKind kind,
    String query, {
    int limit = SearchRepository.pageSize,
    int offset = 0,
  }) async {
    asked.add((kind, query));
    await _store._wait();
    if (!canSearch(query) && !(kind == SearchKind.groups && query.isEmpty)) {
      return const [];
    }
    final mine = await _store.groups.mine();
    final hits = switch (kind) {
      SearchKind.people => [
        for (final p in FixtureBackend._people)
          if (!hidden.contains(p.id) &&
              !_store._blocked.contains(p.id) &&
              _has('${p.name} ${p.username}', query))
            PersonHit(p),
      ],
      SearchKind.groups => [
        for (final g in [...mine, ...await _store.groups.discover('')])
          if (!g.restricted && _has('${g.name} ${g.description}', query))
            GroupHit(g),
      ],
      SearchKind.posts => [
        for (final p in await _store.fetchPosts())
          if (_has(p.content.text, query))
            PostHit(
              id: p.id,
              text: p.content.text,
              createdAt: p.createdAt,
              author: p.author,
            ),
      ],
      SearchKind.topics => [
        for (final g in mine)
          for (final space in GroupSpace.values)
            for (final p in await _store.groups.posts(g.id, space))
              if (_has(p.content.text, query))
                TopicHit(
                  id: p.id,
                  groupId: g.id,
                  groupName: g.name,
                  space: space,
                  text: p.content.text,
                  createdAt: p.createdAt,
                  author: p.author,
                  alias: p.alias,
                ),
      ],
    };
    return hits.skip(offset).take(limit).toList();
  }

  @override
  Future<bool> findable() async => _findable;

  @override
  Future<void> setFindable(bool value) async => _findable = value;
}

class _FixtureFriends implements FriendsRepository {
  _FixtureFriends(this._store);
  final FixtureBackend _store;

  _FriendRecord _mine(String requestId) => _store._friendRecords.firstWhere(
    (r) => r.id == requestId,
    orElse: () => throw const AppFailure(FailureCode.permission),
  );

  @override
  Future<FriendsOverview> fetchFriends() async {
    await _store._wait();
    final visible = [
      for (final r in _store._friendRecords)
        if (!_store._blocked.contains(r.other.id)) r,
    ];
    FriendRequest request(_FriendRecord r) =>
        FriendRequest(id: r.id, person: r.other, createdAt: r.createdAt);
    return FriendsOverview(
      incoming: [
        for (final r in visible)
          if (!r.accepted && !r.sentByMe) request(r),
      ],
      outgoing: [
        for (final r in visible)
          if (!r.accepted && r.sentByMe) request(r),
      ],
      friends: [
        for (final r in visible)
          if (r.accepted) Friend(id: r.id, person: r.other),
      ],
    );
  }

  @override
  Future<void> sendRequest(String userId) async {
    await _store._wait();
    final other = FixtureBackend._people
        .where((p) => p.id == userId)
        .firstOrNull;
    // Unknown people stand for another campus. Yourself is not in the list.
    if (other == null || _store._blocked.contains(userId)) {
      throw const AppFailure(FailureCode.permission);
    }
    final existing = _store._friendRecords
        .where((r) => r.other.id == userId)
        .firstOrNull;
    if (existing == null) {
      _store._friendRecords.insert(
        0,
        _FriendRecord(
          id: 'dev-fr-${_store._nextId++}',
          other: other,
          sentByMe: true,
          createdAt: DateTime.now(),
        ),
      );
    } else if (!existing.sentByMe) {
      // They asked first: the two requests become one friendship.
      existing.accepted = true;
    }
  }

  @override
  Future<void> acceptRequest(String requestId) async {
    await _store._wait();
    final r = _mine(requestId);
    if (r.sentByMe || _store._blocked.contains(r.other.id)) {
      throw const AppFailure(FailureCode.permission);
    }
    r.accepted = true;
  }

  @override
  Future<void> declineRequest(String requestId) async {
    await _store._wait();
    final r = _mine(requestId);
    if (r.sentByMe || r.accepted) {
      throw const AppFailure(FailureCode.permission);
    }
    _store._friendRecords.remove(r);
  }

  @override
  Future<void> cancelRequest(String requestId) async {
    await _store._wait();
    final r = _mine(requestId);
    if (!r.sentByMe || r.accepted) {
      throw const AppFailure(FailureCode.permission);
    }
    _store._friendRecords.remove(r);
  }
}

class _AliasRecord {
  _AliasRecord({
    required this.id,
    required this.threadId,
    required this.other,
    required this.fromMe,
  });

  final String id;
  final String threadId;
  final Person other;
  final bool fromMe;
  AliasChatStatus? opened;
  bool askedByMe = false;
  bool askedByThem = false;
  final messages = <AliasMessage>[];

  AliasChatStatus get status =>
      opened ?? (fromMe ? AliasChatStatus.outgoing : AliasChatStatus.incoming);
}

/// Follows the same rules as the database functions, for one signed-in student.
class _FixtureAliasChats implements AliasChatsRepository {
  _FixtureAliasChats(this._store);
  final FixtureBackend _store;

  _AliasRecord _open(String id) => _store._aliasChats.firstWhere(
    (c) => c.id == id && c.opened == AliasChatStatus.open,
    orElse: () => throw const AppFailure(FailureCode.permission),
  );

  @override
  Future<List<AliasChat>> fetchChats() async {
    await _store._wait();
    return [
      for (final c in _store._aliasChats)
        AliasChat(
          id: c.id,
          status: c.status,
          aliasNumber: _store._aliases[c.threadId]![c.other.id]!,
          myAliasNumber: _store._aliases[c.threadId]![_store._user!.id]!,
          threadId: c.threadId,
          threadStart:
              _store._threads
                  .where((t) => t.id == c.threadId)
                  .firstOrNull
                  ?.content
                  .text ??
              '',
          threadDeleted: !_store._threads.any((t) => t.id == c.threadId),
          close: c.askedByMe && c.askedByThem
              ? CloseFriendState.friends
              : c.askedByMe
              ? CloseFriendState.askedByMe
              : c.askedByThem
              ? CloseFriendState.askedByThem
              : CloseFriendState.none,
          friend: c.askedByMe && c.askedByThem ? c.other : null,
        ),
    ];
  }

  @override
  Future<void> requestChat(String threadId, int aliasNumber) async {
    await _store._wait();
    final aliases = _store._aliases[threadId]!;
    final otherId = aliases.entries
        .where((e) => e.value == aliasNumber)
        .firstOrNull
        ?.key;
    if (otherId == null || otherId == _store._user!.id) {
      throw const AppFailure(FailureCode.permission);
    }
    aliases[_store._user!.id] ??= aliases.length;
    final existing = _store._aliasChats
        .where((c) => c.threadId == threadId && c.other.id == otherId)
        .firstOrNull;
    if (existing == null) {
      _store._aliasChats.insert(
        0,
        _AliasRecord(
          id: 'dev-alias-${_store._nextId++}',
          threadId: threadId,
          other: FixtureBackend._people.firstWhere((p) => p.id == otherId),
          fromMe: true,
        ),
      );
    } else if (existing.status == AliasChatStatus.incoming) {
      existing.opened = AliasChatStatus.open;
    }
  }

  @override
  Future<void> answerRequest(String chatId, {required bool accept}) async {
    await _store._wait();
    final c = _store._aliasChats.firstWhere(
      (c) => c.id == chatId && c.status == AliasChatStatus.incoming,
      orElse: () => throw const AppFailure(FailureCode.permission),
    );
    accept ? c.opened = AliasChatStatus.open : _store._aliasChats.remove(c);
  }

  @override
  Future<void> cancelRequest(String chatId) async {
    await _store._wait();
    _store._aliasChats.removeWhere(
      (c) => c.id == chatId && c.status == AliasChatStatus.outgoing,
    );
  }

  @override
  Future<List<AliasMessage>> fetchMessages(String chatId) async {
    await _store._wait();
    return [..._store._aliasChats.firstWhere((c) => c.id == chatId).messages];
  }

  @override
  Future<void> sendMessage(
    String chatId,
    String body, {
    String? replyTo,
    List<String> photos = const [],
    String? voice,
  }) async {
    await _store._wait();
    _store._addAliasMessage(
      _open(chatId),
      body,
      mine: true,
      replyTo: replyTo,
      photos: photos,
      voice: voice,
    );
  }

  @override
  Future<void> endChat(String chatId) async {
    await _store._wait();
    _store._aliasChats.removeWhere((c) => c.id == chatId);
  }

  @override
  Future<void> askCloseFriend(String chatId) async {
    await _store._wait();
    final c = _open(chatId)..askedByMe = true;
    _store._befriendIfAgreed(c);
  }

  @override
  Future<void> dismissCloseFriend(String chatId) async {
    await _store._wait();
    _open(chatId).askedByThem = false;
  }
}

class _FixtureReceipts implements ChatReceiptsRepository {
  _FixtureReceipts(this._store);
  final FixtureBackend _store;

  @override
  Stream<List<ChatSummary>> watchChats() async* {
    yield _current();
    yield* _store._messageChanges.stream.map((_) => _current());
  }

  List<ChatSummary> _current() => [
    for (final c in _store._conversations)
      if (c.status == ConversationStatus.accepted &&
          !_store._blocked.contains(c.other.id))
        _summary(c.id, named: true),
    for (final c in _store._aliasChats)
      if (c.opened != null) _summary(c.id, named: false),
  ];

  ChatSummary _summary(String chatId, {required bool named}) {
    final all = _store._written(chatId);
    final read = _store._readUntil[chatId] ?? _store._started;
    final received = all.where((m) => !m.mine);
    return ChatSummary(
      chatId: chatId,
      lastText: all.lastOrNull?.text,
      lastAt: all.lastOrNull?.at,
      lastMine: all.lastOrNull?.mine ?? false,
      lastVoice: all.lastOrNull?.voice ?? false,
      unread: received.where((m) => m.at.isAfter(read)).length,
      toConfirm: named ? received.lastOrNull?.id : null,
      otherDeliveredUntil: named ? _store._otherDelivered[chatId] : null,
      otherReadUntil: _store._otherRead[chatId],
      otherTyping: _store._otherTyping[chatId],
      theme: _store.themes[chatId] ?? ChatTheme.campus,
    );
  }

  @override
  Future<void> setTyping(String chatId, {required bool typing}) async =>
      _store.typed.add((chatId, typing));

  @override
  Future<void> setTheme(String chatId, ChatTheme theme) async {
    await _store._wait();
    if (_store.refuseTheme) throw const AppFailure(FailureCode.network);
    _store.themes[chatId] = theme;
    _store._messageChanges.add(null);
  }

  @override
  Future<void> confirmDelivery(List<String> messageIds) async =>
      _store.confirmed.addAll(messageIds);

  @override
  Future<void> markRead(String messageId) async {
    for (final chatId in [
      ..._store._messages.keys,
      for (final c in _store._aliasChats) c.id,
    ]) {
      for (final m in _store._written(chatId)) {
        if (m.id != messageId || m.mine) continue;
        final before = _store._readUntil[chatId] ?? _store._started;
        if (m.at.isAfter(before)) _store._readUntil[chatId] = m.at;
        _store._messageChanges.add(null);
      }
    }
  }
}

class _FixturePush implements PushRepository {
  _FixturePush(this._store);
  final FixtureBackend _store;

  @override
  Future<String?> publicKey() async => 'fixture-key';
  @override
  Future<void> save(PushSubscription subscription) async =>
      _store.pushDevices.add(subscription.endpoint);
  @override
  Future<void> remove(String endpoint) async =>
      _store.pushDevices.remove(endpoint);
}

class _FixtureNotifications implements NotificationsRepository {
  _FixtureNotifications(this._store);
  final FixtureBackend _store;

  @override
  Stream<List<AppNotification>> watchNotifications() async* {
    List<AppNotification> current() => [
      for (final n in _store._notifications)
        if (!_store._blocked.contains(n.actor?.id)) n,
    ];
    yield current();
    yield* _store._notificationChanges.stream.map((_) => current());
  }

  @override
  Future<void> markAllRead() async {
    await _store._wait();
    final items = _store._notifications;
    for (final (i, n) in items.indexed) {
      items[i] = n.asRead();
    }
    _store._notificationChanges.add(null);
  }

  @override
  Future<AppNotification?> open(String id) async {
    await _store._wait();
    final items = _store._notifications;
    final i = items.indexWhere(
      (n) => n.id == id && !_store._blocked.contains(n.actor?.id),
    );
    if (i < 0) return null;
    items[i] = items[i].asRead();
    _store._notificationChanges.add(null);
    return items[i];
  }
}

/// Follows the same rules as the server.
class FixtureStickers implements StickersRepository {
  FixtureStickers(this._store);
  final FixtureBackend _store;

  /// The last used one last.
  final _mine = <String, Uint8List>{};

  /// What comments show, by their id, and the picture of someone's own.
  final _sent = <String, (Sticker, Uint8List?)>{};

  /// Width and height given to stickers that are listed or sent from now on.
  (int, int) shape = (1, 1);
  int _added = 0;

  /// Why the server does not accept a picture, for tests.
  AppFailure? refuses;

  void _check(String? sticker) {
    if (sticker != null &&
        !packStickers.contains(sticker) &&
        !_mine.containsKey(sticker)) {
      throw const AppFailure(FailureCode.stickerGone);
    }
  }

  void _send(ContentRef comment, String? sticker) {
    if (sticker == null) return;
    if (packStickers.contains(sticker)) {
      _sent[comment.id] = (Sticker.pack(sticker), null);
      return;
    }
    final picture = _mine.remove(sticker)!;
    _mine[sticker] = picture;
    _sent[comment.id] = (
      Sticker.picture(
        (comment: comment.type, id: comment.id),
        width: shape.$1,
        height: shape.$2,
      ),
      picture,
    );
  }

  @override
  Future<List<Sticker>> fetchMine() async {
    await _store._wait();
    return [
      for (final id in _mine.keys.toList().reversed)
        Sticker.picture(
          (comment: null, id: id),
          width: shape.$1,
          height: shape.$2,
        ),
    ];
  }

  @override
  Future<void> add(Uint8List picture) async {
    await _store._wait();
    if (refuses case final failure?) throw failure;
    if (_mine.length >= 60) throw const AppFailure(FailureCode.stickersFull);
    _mine['dev-sticker-${_added++}'] = picture;
  }

  @override
  Future<void> remove(String id) async {
    await _store._wait();
    _mine.remove(id);
  }

  @override
  Future<Uint8List> open(StickerFile file) async =>
      (file.comment == null ? _mine[file.id] : _sent[file.id]?.$2) ??
      (throw const AppFailure(FailureCode.gone));
}

class _FixtureAnonymous implements AnonymousRepository {
  _FixtureAnonymous(this._store);
  final FixtureBackend _store;

  AnonymousThread _withCount(AnonymousThread t) => AnonymousThread(
    id: t.id,
    content: _store._shown(t.content, t.createdAt),
    isMine: _store._aliases[t.id]?[_store._user!.id] == 0,
    createdAt: t.createdAt,
    commentCount: (_store._anonymousComments[t.id] ?? const [])
        .where((c) => !_store._deleted.contains(c.content.ref.id))
        .length,
    votes: _store._votesOn(t.content),
    photos: _store._photosOf[t.content.ref.id] ?? const [],
  );

  @override
  Future<List<AnonymousThread>> fetchThreads() async {
    await _store._wait();
    return _store._threads.map(_withCount).toList();
  }

  @override
  Future<AnonymousThread> fetchThread(String threadId) async {
    await _store._wait();
    return _withCount(
      _store._threads.firstWhere(
        (t) => t.id == threadId,
        orElse: () => throw const AppFailure(FailureCode.gone),
      ),
    );
  }

  @override
  Future<void> createThread(
    String body, {
    List<String> photos = const [],
  }) async {
    await _store._wait();
    _store._checkComplete(body, photos);
    final content = _store._add(ContentType.anonymousThread, body);
    _store._attach(content, photos);
    _store._aliases[content.ref.id] = {_store._user!.id: 0};
    _store._threads.insert(
      0,
      AnonymousThread(
        id: content.ref.id,
        content: content,
        createdAt: DateTime.now(),
        commentCount: 0,
      ),
    );
  }

  @override
  Future<List<AnonymousComment>> fetchComments(String threadId) async {
    await _store._wait();
    return [
      for (final c
          in _store._anonymousComments[threadId] ?? const <AnonymousComment>[])
        AnonymousComment(
          id: c.id,
          parentId: c.parentId,
          aliasNumber: c.aliasNumber,
          mentions: _store._mentions(
            threadId,
            _store._shown(c.content, c.createdAt).text,
            c.aliasNumber,
          ),
          deleted: _store._deleted.contains(c.content.ref.id),
          content: _store._shown(c.content, c.createdAt),
          createdAt: c.createdAt,
          votes: _store._votesOn(c.content),
          photos: _store._photosOf[c.content.ref.id] ?? const [],
          sticker: _store.stickers._sent[c.content.ref.id]?.$1,
        ),
    ];
  }

  @override
  Future<int?> myAlias(String threadId) async =>
      _store._aliases[threadId]?[_store._user!.id];

  @override
  Future<void> addComment(
    String threadId,
    String body, {
    String? parentId,
    List<String> photos = const [],
    String? sticker,
    String? key,
  }) async {
    await _store._wait();
    _store._checkComplete(body, photos, sticker);
    _store.stickers._check(sticker);
    if (key != null && !_store._commentKeys.add(key)) return;
    final aliases = _store._aliases[threadId]!;
    final alias = aliases[_store._user!.id] ??=
        [
          ...aliases.values,
          for (final c
              in _store._anonymousComments[threadId] ??
                  const <AnonymousComment>[])
            c.aliasNumber,
        ].fold(0, math.max) +
        1;
    if (_store._mentions(threadId, body, alias).length > maxMentions) {
      throw const AppFailure(FailureCode.tooManyMentions);
    }
    final content = _store._add(ContentType.anonymousComment, body);
    _store._attach(content, photos);
    _store.stickers._send(content.ref, sticker);
    (_store._anonymousComments[threadId] ??= []).add(
      AnonymousComment(
        id: content.ref.id,
        parentId: parentId,
        aliasNumber: alias,
        content: content,
        createdAt: DateTime.now(),
      ),
    );
  }
}
