import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/errors/app_failure.dart';
import '../../core/localization/app_language.dart';
import '../../features/admin/domain/admin_repository.dart';
import '../../features/alias_chats/domain/alias_chats_repository.dart';
import '../../features/anonymous/domain/anonymous_repository.dart';
import '../../features/authentication/domain/auth_repository.dart';
import '../../features/authoring/domain/authoring_repository.dart';
import '../../features/campus_feed/domain/feed_repository.dart';
import '../../features/friends/domain/friends_repository.dart';
import '../../features/groups/domain/group_chats.dart';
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
import '../../features/stickers/domain/stickers.dart';
import '../../features/translation/domain/translation_provider.dart';
import '../../features/translation/models/translation.dart';
import '../../features/voice/domain/voice.dart';
import '../../features/voting/domain/votes.dart';
import '../../shared/live/live_updates.dart';
import '../../shared/models/content.dart';
import '../../shared/models/person.dart';
import '../backend_providers.dart';
import '../on_device/on_device_translation.dart';

typedef _Row = Map<String, dynamic>;

Future<Backend> connectSupabase({
  required String url,
  required String publishableKey,
}) async {
  // Read first: Supabase removes its parameters from the address.
  final expiredLink = Uri.base.fragment.contains('error_code=');
  await Supabase.initialize(
    url: url,
    publishableKey: publishableKey,
    // Emailed links must work in another browser or on another device than the
    // one that asked for them. The default (PKCE) allows only the same browser.
    authOptions: const FlutterAuthClientOptions(
      authFlowType: AuthFlowType.implicit,
    ),
  );
  final client = Supabase.instance.client;
  return Backend(
    auth: _SupabaseAuth(client, openedExpiredLink: expiredLink),
    feed: _SupabaseFeed(client),
    anonymous: _SupabaseAnonymous(client),
    votes: _SupabaseVotes(client),
    authoring: _SupabaseAuthoring(client),
    photos: _SupabasePhotos(client),
    voice: _SupabaseVoice(client),
    stickers: SupabaseStickers(client),
    aliasChats: _SupabaseAliasChats(client),
    messaging: _SupabaseMessaging(client),
    receipts: _SupabaseReceipts(client),
    friends: _SupabaseFriends(client),
    groups: _SupabaseGroups(client),
    groupChats: _SupabaseGroupChats(client),
    notifications: _SupabaseNotifications(client),
    live: SupabaseLive(client),
    push: _SupabasePush(client),
    profiles: _SupabaseProfiles(client),
    safety: _SupabaseSafety(client),
    translation: OnDeviceTranslationProvider.isSupported
        ? OnDeviceTranslationProvider()
        : SupabaseTranslationProvider(client),
    admin: _SupabaseAdmin(client),
  );
}

/// Turns provider exceptions into [AppFailure] in one place.
Future<T> _guard<T>(Future<T> Function() run) async {
  try {
    return await run();
  } on AppFailure {
    rethrow;
  } on AuthRetryableFetchException catch (e) {
    // With a status code the server did answer, so the connection is fine.
    throw AppFailure(
      e.statusCode == null ? FailureCode.network : FailureCode.unknown,
      e.message,
    );
  } on AuthException catch (e) {
    throw AppFailure(switch (e.code) {
      'invalid_credentials' => FailureCode.credentials,
      'email_not_confirmed' => FailureCode.confirmEmail,
      'same_password' => FailureCode.samePassword,
      // The server does not tell a wrong code from an old one.
      'otp_expired' => FailureCode.codeWrong,
      'over_request_rate_limit' ||
      'over_email_send_rate_limit' => FailureCode.rateLimited,
      _ => FailureCode.unknown,
    }, e.message);
  } on PostgrestException catch (e) {
    throw AppFailure(switch (e.code) {
      '42501' || 'PGRST116' => FailureCode.permission,
      'P0429' => FailureCode.rateLimited,
      'P0410' => FailureCode.photoGone,
      'P0412' => FailureCode.voiceGone,
      'P0411' => FailureCode.stickerGone,
      'P0408' => FailureCode.editExpired,
      'P0409' => FailureCode.editConflict,
      'P0413' => FailureCode.tooManyMentions,
      'P0423' => FailureCode.underReview,
      // What was being answered has been deleted meanwhile.
      '23503' => FailureCode.gone,
      '23514' => FailureCode.tooLong,
      _ => FailureCode.unknown,
    }, e.message);
  } on TimeoutException catch (e) {
    throw AppFailure(FailureCode.network, '$e');
  } catch (e) {
    // Socket and browser fetch errors have different types per platform.
    final text = '$e';
    final offline =
        text.contains('SocketException') || text.contains('ClientException');
    throw AppFailure(offline ? FailureCode.network : FailureCode.unknown, text);
  }
}

UserContent _content(ContentType type, _Row row) => UserContent(
  ref: ContentRef(type, row['id'] as String, version: row['version'] as int),
  text: row['body'] as String,
  language: AppLanguage.tryParse(row['lang'] as String?),
  edited: row['edited'] == true,
  editableUntil: switch (row['edit_seconds']) {
    final int seconds => DateTime.now().add(Duration(seconds: seconds)),
    _ => null,
  },
);

const _personColumns = 'id, display_name, username, avatar';

/// From a row of profiles.
Person _person(_Row r) => Person(
  id: r['id'] as String,
  name: r['display_name'] as String,
  username: r['username'] as String?,
  avatar: r['avatar'] as String?,
);

/// From a post or a comment that is not anonymous.
Person _author(_Row r) => Person(
  id: r['author_id'] as String,
  name: r['author_name'] as String,
  username: r['author_username'] as String?,
  avatar: r['author_avatar'] as String?,
);

/// Deleted, or hidden from this reader.
_Row _found(_Row? row) => row ?? (throw const AppFailure(FailureCode.gone));

DateTime _date(_Row row) =>
    DateTime.parse(row['created_at'] as String).toLocal();

class _SupabaseAuth implements AuthRepository {
  _SupabaseAuth(this._db, {required this.openedExpiredLink});
  final SupabaseClient _db;

  @override
  final bool openedExpiredLink;

  /// The username was chosen, so the account must be loaded again.
  final _chosen = StreamController<void>.broadcast();

  @override
  Stream<SessionUser?> watchSession() {
    var resetting = false;
    var choices = 0;
    String? id;
    final states = StreamController<(String?, bool, int)>();
    final signIn = _db.auth.onAuthStateChange.listen((state) {
      resetting = switch (state.event) {
        AuthChangeEvent.passwordRecovery => true,
        AuthChangeEvent.userUpdated || AuthChangeEvent.signedOut => false,
        _ => resetting,
      };
      id = state.session?.user.id;
      states.add((id, resetting, choices));
    }, onError: states.addError);
    final chosen = _chosen.stream.listen(
      (_) => states.add((id, resetting, ++choices)),
    );
    states.onCancel = () => (signIn.cancel(), chosen.cancel()).wait;
    return states.stream.distinct().asyncMap(_load);
  }

  Future<SessionUser?> _load((String?, bool, int) state) async {
    final (id, resetting, _) = state;
    if (id == null) return null;
    return _guard(() async {
      final (profile, settings) = await (
        _db.from('profiles').select(_personColumns).eq('id', id).single(),
        _db
            .from('user_settings')
            .select('preferred_language')
            .eq('user_id', id)
            .maybeSingle(),
      ).wait;
      return SessionUser(
        id: id,
        name: profile['display_name'] as String,
        username: profile['username'] as String?,
        avatar: profile['avatar'] as String?,
        mustChooseUsername: profile['username'] == null,
        preferredLanguage: AppLanguage.tryParse(
          settings?['preferred_language'] as String?,
        ),
        mustSetPassword: resetting,
      );
    });
  }

  @override
  Future<void> signIn({required String email, required String password}) =>
      _guard(
        () => _db.auth.signInWithPassword(email: email, password: password),
      );

  @override
  Future<void> signUp({
    required String email,
    required String password,
    required String displayName,
    required String username,
    required AppLanguage language,
  }) => _guard(() async {
    try {
      final result = await _db.auth.signUp(
        email: email,
        password: password,
        data: {
          'display_name': displayName,
          'username': username,
          'preferred_language': language.tag,
        },
      );
      if (result.session != null) return;
    } on AuthException catch (e) {
      // When the database refuses an account, this is all the sign-in service
      // says, so ask whether the username was the reason.
      if (e.statusCode == '500') {
        switch (await checkUsername(username)) {
          case UsernameStatus.taken:
            throw const AppFailure(FailureCode.usernameTaken);
          case UsernameStatus.invalid:
            throw const AppFailure(FailureCode.usernameNotAllowed);
          case UsernameStatus.available || UsernameStatus.busy:
        }
      }
      // This wording means this address was sent an email less than a minute
      // ago. The limit for the whole project is worded differently.
      if (e.code != 'over_email_send_rate_limit' ||
          !e.message.startsWith('For security purposes')) {
        rethrow;
      }
    }
    throw const AppFailure(FailureCode.confirmEmail);
  });

  @override
  Future<UsernameStatus> checkUsername(String username) => _guard(
    () async => UsernameStatus.values.byName(
      await _db
          .rpc<String>('username_status', params: {'p_username': username})
          .timeout(const Duration(seconds: 10)),
    ),
  );

  @override
  Future<void> chooseUsername(String username) => _guard(() async {
    try {
      await _db.rpc<void>('choose_username', params: {'p_username': username});
    } on PostgrestException catch (e) {
      final failure = switch (e.code) {
        '23505' => const AppFailure(FailureCode.usernameTaken),
        '22023' => const AppFailure(FailureCode.usernameNotAllowed),
        // Already chosen, on another device perhaps. Loading again shows it.
        '42501' => null,
        _ => e,
      };
      if (failure != null) throw failure;
    }
    _chosen.add(null);
  });

  @override
  Future<void> requestPasswordReset(String email) =>
      _guard(() => _db.auth.resetPasswordForEmail(email));

  @override
  Future<void> confirmEmail({required String email, required String code}) =>
      _guard(
        () =>
            _db.auth.verifyOTP(email: email, token: code, type: OtpType.signup),
      );

  @override
  Future<void> resendConfirmation(String email) =>
      _guard(() => _db.auth.resend(email: email, type: OtpType.signup));

  @override
  Future<void> setNewPassword(String password) =>
      _guard(() => _db.auth.updateUser(UserAttributes(password: password)));

  @override
  Future<void> signOut() => _guard(() => _db.auth.signOut());

  @override
  Future<void> savePreferredLanguage(AppLanguage language) => _guard(
    () => _db.from('user_settings').upsert({
      'user_id': _db.auth.currentUser!.id,
      'preferred_language': language.tag,
    }),
  );
}

class _SupabaseFeed implements FeedRepository {
  _SupabaseFeed(this._db);
  final SupabaseClient _db;

  Post _post(_Row r) => Post(
    id: r['id'] as String,
    author: _author(r),
    content: _content(ContentType.post, r),
    createdAt: _date(r),
    commentCount: r['comment_count'] as int,
    votes: _votes(r),
    photos: _photos(r),
  );

  @override
  Future<List<Post>> fetchPosts() => _guard(() async {
    final rows = await _db
        .from('post_feed')
        .select()
        .order('created_at', ascending: false)
        .limit(50);
    return rows.map(_post).toList();
  });

  @override
  Future<Post> fetchPost(String postId) => _guard(
    () async => _post(
      _found(
        await _db.from('post_feed').select().eq('id', postId).maybeSingle(),
      ),
    ),
  );

  @override
  Future<void> createPost(String body, {List<String> photos = const []}) =>
      _guard(
        () => _db.rpc<void>(
          'create_post',
          params: {'p_body': body, 'p_photos': photos},
        ),
      );

  @override
  Future<List<PostComment>> fetchComments(String postId) => _guard(() async {
    final rows = await _db
        .from('comment_feed')
        .select()
        .eq('post_id', postId)
        .order('created_at');
    return [
      for (final r in rows)
        PostComment(
          id: r['id'] as String,
          parentId: r['parent_id'] as String?,
          author: _author(r),
          content: _content(ContentType.comment, r),
          deleted: r['deleted'] as bool,
          createdAt: _date(r),
          votes: _votes(r),
          photos: _photos(r),
          sticker: _sticker(ContentType.comment, r),
        ),
    ];
  });

  @override
  Future<void> addComment(
    String postId,
    String body, {
    String? parentId,
    List<String> photos = const [],
    String? sticker,
  }) => _guard(
    () => _db.rpc<void>(
      'add_comment',
      params: {
        'p_post': postId,
        'p_body': body,
        'p_parent': parentId,
        'p_photos': photos,
        'p_sticker': ?sticker,
      },
    ),
  );
}

List<Photo> _photos(_Row r) => [
  // Absent from messages until the server has them.
  for (final p in (r['photos'] as List? ?? const []).cast<_Row>())
    Photo(
      id: p['id'] as String,
      width: p['width'] as int,
      height: p['height'] as int,
    ),
];

VoiceNote? _voice(_Row r) => switch (r['voice'] as _Row?) {
  null => null,
  final v => VoiceNote(id: v['id'] as String, seconds: v['seconds'] as int),
};

class _SupabaseAuthoring implements AuthoringRepository {
  _SupabaseAuthoring(this._db);
  final SupabaseClient _db;

  @override
  Future<void> edit(ContentRef item, String text) => _guard(
    () => _db.rpc<void>(
      'edit_content',
      params: {
        'p_type': item.type.wireName,
        'p_id': item.id,
        'p_version': item.version,
        'p_body': text,
      },
    ),
  );

  @override
  Future<void> delete(ContentRef item) => _guard(
    () => _db.rpc<void>(
      'delete_content',
      params: {'p_type': item.type.wireName, 'p_id': item.id},
    ),
  );
}

class _SupabasePhotos implements PhotosRepository {
  _SupabasePhotos(this._db);
  final SupabaseClient _db;

  @override
  Future<String> upload(Uint8List jpeg) => _uploadPicture(_db, jpeg);

  @override
  Future<Uint8List> download(String id) =>
      _guard(() => _db.storage.from('photos').download('$id.jpg'));
}

Future<String> _uploadPicture(
  SupabaseClient db,
  Uint8List jpeg, {
  bool avatar = false,
}) => _guard(() async {
  try {
    final response = await db.functions
        .invoke(
          'photos',
          body: jpeg,
          headers: {'Content-Type': 'image/jpeg'},
          queryParameters: avatar ? {'avatar': '1'} : null,
        )
        .timeout(const Duration(minutes: 2));
    return (response.data as _Row)['id'] as String;
  } on FunctionException catch (e) {
    throw AppFailure(switch (e.status) {
      401 || 403 => FailureCode.permission,
      413 || 415 => FailureCode.photoUnreadable,
      429 => FailureCode.rateLimited,
      507 => FailureCode.photoFull,
      _ => FailureCode.unknown,
    }, 'photos: ${e.status}');
  }
});

class _SupabaseVoice implements VoiceRepository {
  _SupabaseVoice(this._db);
  final SupabaseClient _db;

  @override
  Future<String> uploadVoice(Uint8List recording) => _guard(() async {
    try {
      final response = await _db.functions
          .invoke(
            'photos',
            body: recording,
            headers: {'Content-Type': 'application/octet-stream'},
            queryParameters: {'voice': '1'},
          )
          .timeout(const Duration(minutes: 2));
      return (response.data as _Row)['id'] as String;
    } on FunctionException catch (e) {
      throw AppFailure(switch (e.status) {
        401 || 403 => FailureCode.permission,
        413 || 415 => FailureCode.voiceEmpty,
        429 => FailureCode.rateLimited,
        507 => FailureCode.voiceFull,
        _ => FailureCode.unknown,
      }, 'voice: ${e.status}');
    }
  });

  @override
  Future<Uint8List> downloadVoice(String id) =>
      _guard(() => _db.storage.from('voice').download('$id.bin'));
}

Sticker? _sticker(ContentType type, _Row r) => switch (r['sticker'] as _Row?) {
  null => null,
  {'pack': final String key} => Sticker.pack(key),
  final own => Sticker.picture(
    (comment: type, id: r['id'] as String),
    width: own['width'] as int,
    height: own['height'] as int,
  ),
};

class SupabaseStickers implements StickersRepository {
  SupabaseStickers(this._db);
  final SupabaseClient _db;

  Future<T> _call<T>(Future<FunctionResponse> Function() send) =>
      _guard(() async {
        try {
          final response = await send().timeout(const Duration(minutes: 1));
          return response.data as T;
        } on FunctionException catch (e) {
          throw AppFailure(switch (e.status) {
            401 || 403 => FailureCode.permission,
            404 => FailureCode.gone,
            409 => FailureCode.stickersFull,
            413 || 415 => FailureCode.photoUnreadable,
            429 => FailureCode.rateLimited,
            507 => FailureCode.photoFull,
            _ => FailureCode.unknown,
          }, 'stickers: ${e.status}');
        }
      });

  @override
  Future<List<Sticker>> fetchMine() => _guard(() async {
    final rows = await _db.rpc<List<dynamic>>('my_stickers');
    return [
      for (final r in rows.cast<_Row>())
        Sticker.picture(
          (comment: null, id: r['id'] as String),
          width: r['width'] as int,
          height: r['height'] as int,
        ),
    ];
  });

  @override
  Future<void> add(Uint8List picture) => _call<Object?>(
    () => _db.functions.invoke(
      'stickers',
      body: picture,
      headers: {'Content-Type': 'application/octet-stream'},
    ),
  );

  @override
  Future<void> remove(String id) =>
      _guard(() => _db.rpc<void>('remove_sticker', params: {'p_id': id}));

  @override
  Future<Uint8List> open(StickerFile file) => _call(
    () => _db.functions.invoke(
      'stickers',
      method: HttpMethod.get,
      queryParameters: {'type': file.comment?.wireName ?? 'own', 'id': file.id},
    ),
  );
}

Votes _votes(_Row r) =>
    Votes(score: r['score'] as int, mine: Vote.of(r['my_vote'] as int));

class _SupabaseVotes implements VotesRepository {
  _SupabaseVotes(this._db);
  final SupabaseClient _db;

  @override
  Future<void> cast(ContentRef item, Vote? vote) => _guard(
    () => _db.rpc<void>(
      'cast_vote',
      params: {
        'p_type': item.type.wireName,
        'p_id': item.id,
        'p_value': vote?.value ?? 0,
      },
    ),
  );
}

class _SupabaseAnonymous implements AnonymousRepository {
  _SupabaseAnonymous(this._db);
  final SupabaseClient _db;

  AnonymousThread _thread(_Row r) => AnonymousThread(
    id: r['id'] as String,
    content: _content(ContentType.anonymousThread, r),
    isMine: r['mine'] as bool,
    createdAt: _date(r),
    commentCount: r['comment_count'] as int,
    votes: _votes(r),
    photos: _photos(r),
  );

  @override
  Future<List<AnonymousThread>> fetchThreads() => _guard(() async {
    final rows = await _db
        .from('anonymous_feed')
        .select()
        .order('created_at', ascending: false)
        .limit(50);
    return rows.map(_thread).toList();
  });

  @override
  Future<AnonymousThread> fetchThread(String threadId) => _guard(
    () async => _thread(
      _found(
        await _db
            .from('anonymous_feed')
            .select()
            .eq('id', threadId)
            .maybeSingle(),
      ),
    ),
  );

  @override
  Future<void> createThread(String body, {List<String> photos = const []}) =>
      _guard(
        () => _db.rpc<void>(
          'create_anonymous_thread',
          params: {'p_body': body, 'p_photos': photos},
        ),
      );

  @override
  Future<List<AnonymousComment>> fetchComments(String threadId) =>
      _guard(() async {
        final rows = await _db
            .from('anonymous_comment_feed')
            .select()
            .eq('thread_id', threadId)
            .order('created_at');
        return [
          for (final r in rows)
            AnonymousComment(
              id: r['id'] as String,
              parentId: r['parent_id'] as String?,
              aliasNumber: r['alias_no'] as int,
              mentions: {...(r['mentions'] as List).cast<int>()},
              content: _content(ContentType.anonymousComment, r),
              deleted: r['deleted'] as bool,
              createdAt: _date(r),
              votes: _votes(r),
              photos: _photos(r),
              sticker: _sticker(ContentType.anonymousComment, r),
            ),
        ];
      });

  @override
  Future<int?> myAlias(String threadId) => _guard(
    () => _db.rpc<int?>('my_anonymous_alias', params: {'p_thread': threadId}),
  );

  @override
  Future<void> addComment(
    String threadId,
    String body, {
    String? parentId,
    List<String> photos = const [],
    String? sticker,
    String? key,
  }) => _guard(
    () => _db.rpc<void>(
      'add_anonymous_comment',
      params: {
        'p_thread': threadId,
        'p_body': body,
        'p_parent': parentId,
        'p_photos': photos,
        'p_key': key,
        'p_sticker': ?sticker,
      },
    ),
  );
}

class _SupabaseAliasChats implements AliasChatsRepository {
  _SupabaseAliasChats(this._db);
  final SupabaseClient _db;

  Future<void> _call(String function, Map<String, Object?> params) =>
      _guard(() => _db.rpc<void>(function, params: params));

  @override
  Future<List<AliasChat>> fetchChats() => _guard(() async {
    final rows = await _db.rpc<List<dynamic>>('my_alias_chats');
    return [
      for (final r in rows.cast<_Row>())
        AliasChat(
          id: r['id'] as String,
          status: AliasChatStatus.values.byName(r['status'] as String),
          aliasNumber: r['alias_no'] as int,
          myAliasNumber: r['my_alias_no'] as int,
          threadId: r['thread_id'] as String,
          threadStart: r['thread_start'] as String,
          threadDeleted: r['thread_deleted'] as bool,
          close: CloseFriendState.values.firstWhere(
            (s) => s.wireName == r['close'],
          ),
          friend: r['friend_id'] == null
              ? null
              : Person(
                  id: r['friend_id'] as String,
                  name: r['friend_name'] as String,
                ),
        ),
    ];
  });

  @override
  Future<void> requestChat(String threadId, int aliasNumber) => _call(
    'request_alias_chat',
    {'p_thread': threadId, 'p_alias': aliasNumber},
  );

  @override
  Future<void> answerRequest(String chatId, {required bool accept}) =>
      _call('answer_alias_chat', {'p_chat': chatId, 'p_accept': accept});

  @override
  Future<void> cancelRequest(String chatId) =>
      _call('cancel_alias_chat', {'p_chat': chatId});

  @override
  Future<List<AliasMessage>> fetchMessages(String chatId) => _guard(() async {
    final rows = await _db.rpc<List<dynamic>>(
      'alias_chat_messages',
      params: {'p_chat': chatId},
    );
    return [
      for (final r in rows.cast<_Row>())
        AliasMessage(
          id: r['id'] as String,
          mine: r['mine'] as bool,
          content: UserContent(
            ref: ContentRef(ContentType.anonymousMessage, r['id'] as String),
            text: r['body'] as String,
          ),
          sentAt: _date(r),
          replyTo: r['reply_to'] as String?,
          photos: _photos(r),
          voice: _voice(r),
        ),
    ];
  });

  @override
  Future<void> sendMessage(
    String chatId,
    String body, {
    String? replyTo,
    List<String> photos = const [],
    String? voice,
  }) => _call('send_alias_message', {
    'p_chat': chatId,
    'p_body': body,
    'p_reply_to': replyTo,
    if (photos.isNotEmpty) 'p_photos': photos,
    'p_voice': ?voice,
  });

  @override
  Future<void> endChat(String chatId) =>
      _call('end_alias_chat', {'p_chat': chatId});

  @override
  Future<void> askCloseFriend(String chatId) =>
      _call('ask_close_friend', {'p_chat': chatId});

  @override
  Future<void> dismissCloseFriend(String chatId) =>
      _call('dismiss_close_friend', {'p_chat': chatId});
}

class _SupabaseMessaging implements MessagingRepository {
  _SupabaseMessaging(this._db);
  final SupabaseClient _db;

  String get _me => _db.auth.currentUser!.id;

  @override
  Future<List<Conversation>> fetchConversations() => _guard(() async {
    final rows = await _db
        .from('conversations')
        .select(
          'id, accepted_at, requester:profiles!requester_id($_personColumns), '
          'recipient:profiles!recipient_id($_personColumns)',
        )
        .order('created_at', ascending: false);
    return [
      for (final r in rows)
        () {
          final requester = r['requester'] as _Row;
          final mine = requester['id'] == _me;
          final other = mine ? r['recipient'] as _Row : requester;
          return Conversation(
            id: r['id'] as String,
            other: _person(other),
            status: r['accepted_at'] == null
                ? ConversationStatus.pending
                : ConversationStatus.accepted,
            requestedByMe: mine,
          );
        }(),
    ];
  });

  @override
  Future<String> requestConversation(String userId) => _guard(
    () => _db.rpc<String>('request_conversation', params: {'p_other': userId}),
  );

  @override
  Future<void> acceptConversation(String conversationId) => _guard(
    () => _db.rpc<void>(
      'accept_conversation',
      params: {'p_conversation': conversationId},
    ),
  );

  @override
  Stream<List<ChatMessage>> watchMessages(String conversationId) => _db
      .from('messages')
      .stream(primaryKey: ['id'])
      .eq('conversation_id', conversationId)
      .order('created_at', ascending: false)
      .limit(200)
      .map(
        (rows) => [
          for (final r in rows)
            ChatMessage(
              id: r['id'] as String,
              senderId: r['sender_id'] as String,
              content: _content(ContentType.message, r),
              sentAt: _date(r),
              replyTo: r['reply_to'] as String?,
              photos: _photos(r),
              voice: _voice(r),
            ),
        ],
      );

  @override
  Future<void> sendMessage(
    String conversationId,
    String body, {
    String? replyTo,
    List<String> photos = const [],
    String? voice,
  }) => _guard(
    () => photos.isEmpty && voice == null
        ? _db.from('messages').insert({
            'conversation_id': conversationId,
            'body': body,
            'reply_to': replyTo,
          })
        : _db.rpc<void>(
            'send_message',
            params: {
              'p_conversation': conversationId,
              'p_body': body,
              'p_photos': photos,
              'p_reply_to': replyTo,
              'p_voice': ?voice,
            },
          ),
  );
}

class _SupabaseReceipts implements ChatReceiptsRepository {
  _SupabaseReceipts(this._db);
  final SupabaseClient _db;

  static DateTime? _time(Object? value) =>
      value == null ? null : DateTime.parse(value as String).toLocal();

  /// The table announces changes and holds the positions; messages and counts
  /// come from a function, asked again only when those can have changed.
  @override
  Stream<List<ChatSummary>> watchChats() {
    var seen = '';
    var details = const <String, _Row>{};
    return _db
        .from('chat_states')
        .stream(primaryKey: ['id'])
        .eq('user_id', _db.auth.currentUser!.id)
        .asyncMap(
          (states) => _guard(() async {
            final now = [
              for (final s in states)
                '${s['id']} ${s['changed_at']} ${s['read_until']}',
            ].join();
            if (now != seen) {
              final rows = await _db.rpc<List<dynamic>>('my_chat_summaries');
              details = {for (final r in rows.cast<_Row>()) _chatId(r): r};
              seen = now;
            }
            return [
              for (final s in states)
                if (details[_chatId(s)] case final r?)
                  ChatSummary(
                    chatId: _chatId(s),
                    lastText: r['last_body'] as String?,
                    lastAt: _time(r['last_at']),
                    lastMine: r['last_mine'] == true,
                    lastVoice: r['last_voice'] == true,
                    unread: r['unread'] as int,
                    toConfirm: r['incoming_id'] as String?,
                    otherDeliveredUntil: _time(s['other_delivered_until']),
                    otherReadUntil: _time(s['other_read_until']),
                    otherTyping: _time(s['other_typing']),
                    theme: ChatTheme.named(s['theme'] as String?),
                  ),
            ];
          }),
        );
  }

  static String _chatId(_Row r) =>
      (r['conversation_id'] ?? r['alias_chat_id']) as String;

  @override
  Future<void> setTyping(String chatId, {required bool typing}) => _guard(
    () => _db.rpc<void>(
      'chat_typing',
      params: {'p_chat': chatId, 'p_typing': typing},
    ),
  );

  @override
  Future<void> setTheme(String chatId, ChatTheme theme) => _guard(
    () => _db.rpc<void>(
      'set_chat_theme',
      params: {'p_chat': chatId, 'p_theme': theme.name},
    ),
  );

  @override
  Future<void> confirmDelivery(List<String> messageIds) => _guard(() async {
    // As many as the server looks at in one call.
    for (var i = 0; i < messageIds.length; i += 100) {
      final some = messageIds.skip(i).take(100).toList();
      await _db.rpc<void>('confirm_delivery', params: {'p_messages': some});
    }
  });

  @override
  Future<void> markRead(String messageId) => _guard(
    () => _db.rpc<void>('mark_chat_read', params: {'p_message': messageId}),
  );
}

class _SupabaseFriends implements FriendsRepository {
  _SupabaseFriends(this._db);
  final SupabaseClient _db;

  String get _me => _db.auth.currentUser!.id;

  @override
  Future<FriendsOverview> fetchFriends() => _guard(() async {
    final rows = await _db
        .from('friend_requests')
        .select(
          'id, status, created_at, '
          'requester:profiles!requester_id($_personColumns), '
          'recipient:profiles!recipient_id($_personColumns)',
        )
        .order('created_at', ascending: false);
    final incoming = <FriendRequest>[];
    final outgoing = <FriendRequest>[];
    final friends = <Friend>[];
    for (final r in rows) {
      final requester = r['requester'] as _Row;
      final sentByMe = requester['id'] == _me;
      final other = sentByMe ? r['recipient'] as _Row : requester;
      final person = _person(other);
      final id = r['id'] as String;
      if (r['status'] == 'accepted') {
        friends.add(Friend(id: id, person: person));
      } else {
        (sentByMe ? outgoing : incoming).add(
          FriendRequest(id: id, person: person, createdAt: _date(r)),
        );
      }
    }
    return FriendsOverview(
      incoming: incoming,
      outgoing: outgoing,
      friends: friends,
    );
  });

  @override
  Future<void> sendRequest(String userId) => _guard(
    () => _db.rpc<void>('send_friend_request', params: {'p_other': userId}),
  );

  @override
  Future<void> acceptRequest(String requestId) => _guard(
    () => _db.rpc<void>(
      'accept_friend_request',
      params: {'p_request': requestId},
    ),
  );

  @override
  Future<void> declineRequest(String requestId) => _guard(
    () => _db.rpc<void>(
      'decline_friend_request',
      params: {'p_request': requestId},
    ),
  );

  @override
  Future<void> cancelRequest(String requestId) => _guard(
    () => _db.rpc<void>(
      'cancel_friend_request',
      params: {'p_request': requestId},
    ),
  );
}

class _SupabasePush implements PushRepository {
  _SupabasePush(this._db);
  final SupabaseClient _db;

  @override
  Future<String?> publicKey() =>
      _guard(() => _db.rpc<String?>('push_public_key'));

  @override
  Future<void> save(PushSubscription s) => _guard(
    () => _db.rpc<void>(
      'save_push_subscription',
      params: {
        'p_endpoint': s.endpoint,
        'p_p256dh': s.p256dh,
        'p_auth': s.auth,
      },
    ),
  );

  @override
  Future<void> remove(String endpoint) => _guard(
    () => _db.rpc<void>(
      'remove_push_subscription',
      params: {'p_endpoint': endpoint},
    ),
  );
}

/// Public only so that a test can see what it asks the server for.
class SupabaseLive implements LiveUpdates {
  SupabaseLive(this._db);
  final SupabaseClient _db;

  static const _tables = {
    'posts': LiveArea.feed,
    'post_comments': LiveArea.feed,
    'anonymous_threads': LiveArea.anonymous,
    'anonymous_comments': LiveArea.anonymous,
  };

  /// Not deletions: Supabase announces those without checking access rules.
  /// A deleted item goes away on the next refresh.
  static const _events = [
    PostgresChangeEvent.insert,
    PostgresChangeEvent.update,
  ];

  @override
  Stream<LiveArea> watchChanges() {
    RealtimeChannel? channel;
    late final StreamController<LiveArea> changes;
    changes = StreamController.broadcast(
      onListen: () {
        var connected = false;
        var c = _db.channel('live-updates');
        for (final MapEntry(key: table, value: area) in _tables.entries) {
          for (final event in _events) {
            c = c.onPostgresChanges(
              event: event,
              schema: 'public',
              table: table,
              callback: (_) => changes.add(area),
            );
          }
        }
        channel = c.subscribe((status, _) {
          if (status != RealtimeSubscribeStatus.subscribed) return;
          // Connected again: something may have been missed meanwhile.
          if (connected) LiveArea.values.forEach(changes.add);
          connected = true;
        });
      },
      onCancel: () {
        if (channel case final c?) unawaited(_db.removeChannel(c));
        channel = null;
      },
    );
    return changes.stream;
  }
}

class _SupabaseNotifications implements NotificationsRepository {
  _SupabaseNotifications(this._db);
  final SupabaseClient _db;

  static const _limit = 50;

  /// Live rows carry no names, so a change only says when to read again.
  @override
  Stream<List<AppNotification>> watchNotifications() => _db
      .from('notifications')
      .stream(primaryKey: ['id'])
      .eq('user_id', _db.auth.currentUser!.id)
      .order('created_at')
      .limit(_limit)
      .asyncMap((_) => _fetch());

  static const _columns =
      'id, kind, post_id, comment_id, conversation_id, alias_chat_id, alias_no, '
      'thread_id, anonymous_comment_id, answer_id, created_at, read_at, '
      'group_id, group_name, group_post_id, group_comment_id, group_alias, '
      'actor:profiles!actor_id($_personColumns)';

  Future<List<AppNotification>> _fetch() => _guard(() async {
    final rows = await _db
        .from('notifications')
        .select(_columns)
        .order('created_at', ascending: false)
        .limit(_limit);
    return [for (final r in rows) ?_notification(r)];
  });

  /// Null for a kind this version of the app does not know.
  AppNotification? _notification(_Row r) {
    final kind = NotificationKind.tryParse(r['kind'] as String);
    if (kind == null) return null;
    return AppNotification(
      id: r['id'] as String,
      kind: kind,
      actor: switch (r['actor']) {
        final _Row a => _person(a),
        _ => null,
      },
      aliasNumber: r['alias_no'] as int?,
      aliasChatId: r['alias_chat_id'] as String?,
      threadId: r['thread_id'] as String?,
      anonymousCommentId:
          (r['anonymous_comment_id'] ?? r['answer_id']) as String?,
      groupId: r['group_id'] as String?,
      groupName: r['group_name'] as String?,
      groupPostId: r['group_post_id'] as String?,
      groupCommentId: r['group_comment_id'] as String?,
      groupAlias: r['group_alias'] as String?,
      createdAt: _date(r),
      read: r['read_at'] != null,
      postId: r['post_id'] as String?,
      commentId: r['comment_id'] as String?,
      conversationId: r['conversation_id'] as String?,
    );
  }

  @override
  Future<void> markAllRead() =>
      _guard(() => _db.rpc<void>('mark_notifications_read'));

  @override
  Future<AppNotification?> open(String id) => _guard(() async {
    final row = await _db
        .from('notifications')
        .select(_columns)
        .eq('id', id)
        .maybeSingle();
    if (row == null) return null;
    // Where it leads matters more than whether it still counts as new.
    unawaited(
      _guard(
        () => _db.rpc<void>('mark_notification_read', params: {'p_id': id}),
      ).catchError((Object e) => debugPrint('mark read: ${e.runtimeType}')),
    );
    return _notification(row);
  });
}

class _SupabaseGroups implements GroupsRepository {
  _SupabaseGroups(this._db);
  final SupabaseClient _db;

  Future<List<_Row>> _rows(String name, [Map<String, Object?>? params]) async =>
      (await _db.rpc<List<dynamic>>(name, params: params)).cast<_Row>();

  Future<void> _run(String name, Map<String, Object?> params) =>
      _guard(() => _db.rpc<void>(name, params: params));

  static GroupRole _role(Object? name) => GroupRole.values.byName('$name');

  static Group _group(_Row r, {bool restricted = false}) => Group(
    id: r['id'] as String,
    name: r['name'] as String,
    description: r['description'] as String,
    restricted: r['restricted'] as bool? ?? restricted,
    members: (r['members'] as num).toInt(),
    role: r['role'] == null ? null : _role(r['role']),
    invited: r['invited'] as bool? ?? false,
    invitedBy: r['invited_by'] as String?,
  );

  @override
  Future<List<Group>> invitations() => _guard(
    () async => (await _rows('my_group_invitations')).map(_group).toList(),
  );

  @override
  Future<List<Group>> discover(String search) => _guard(
    () async => (await _rows('discover_groups', {
      'p_search': search,
    })).map(_group).toList(),
  );

  @override
  Future<Group> details(String group) => _guard(
    () async => _group(
      _found((await _rows('group_details', {'p_group': group})).firstOrNull),
    ),
  );

  @override
  Future<bool> mayCreateRestricted() =>
      _guard(() => _db.rpc<bool>('may_create_restricted_group'));

  @override
  Future<String> create({
    required String name,
    required String description,
    required bool restricted,
  }) => _guard(
    () => _db.rpc<String>(
      'create_group',
      params: {
        'p_name': name,
        'p_description': description,
        'p_restricted': restricted,
      },
    ),
  );

  @override
  Future<void> edit(
    String group, {
    required String name,
    required String description,
  }) => _run('edit_group', {
    'p_group': group,
    'p_name': name,
    'p_description': description,
  });

  @override
  Future<void> delete(String group) => _run('delete_group', {'p_group': group});

  @override
  Future<void> join(String group) => _run('join_group', {'p_group': group});

  @override
  Future<void> declineInvitation(String group) =>
      _run('decline_group_invitation', {'p_group': group});

  @override
  Future<void> leave(String group) => _run('leave_group', {'p_group': group});

  @override
  Future<List<GroupMember>> members(String group) => _guard(
    () async => [
      for (final r in await _rows('group_members', {'p_group': group}))
        GroupMember(
          Person(
            id: r['user_id'] as String,
            name: r['name'] as String,
            username: r['username'] as String?,
            avatar: r['avatar'] as String?,
          ),
          _role(r['role']),
        ),
    ],
  );

  @override
  Future<List<Person>> invited(String group) => _guard(
    () async => [
      for (final r in await _rows('group_invited', {'p_group': group}))
        Person(
          id: r['username'] as String,
          name: r['name'] as String,
          username: r['username'] as String,
        ),
    ],
  );

  @override
  Future<Map<String, InviteResult>> invite(String group, List<String> names) =>
      _guard(
        () async => {
          for (final r in await _rows('invite_to_group', {
            'p_group': group,
            'p_usernames': names,
          }))
            r['username'] as String: InviteResult.values.byName(
              r['result'] as String,
            ),
        },
      );

  @override
  Future<void> withdrawInvitation(String group, String username) => _run(
    'withdraw_group_invitation',
    {'p_group': group, 'p_username': username},
  );

  @override
  Future<void> removeMember(String group, String user) =>
      _run('remove_group_member', {'p_group': group, 'p_user': user});

  @override
  Future<void> setRole(String group, String user, GroupRole role) => _run(
    'set_group_role',
    {'p_group': group, 'p_user': user, 'p_role': role.name},
  );

  static UserContent _text(ContentType type, _Row r) => UserContent(
    ref: ContentRef(type, r['id'] as String),
    text: r['body'] as String,
  );

  static Person? _named(_Row r) => r['author_id'] == null ? null : _author(r);

  static GroupPost _post(_Row r) => GroupPost(
    content: _text(ContentType.groupPost, r),
    groupId: r['group_id'] as String,
    space: r['anonymous'] as bool ? GroupSpace.anonymous : GroupSpace.official,
    createdAt: _date(r),
    mine: r['mine'] as bool,
    comments: (r['comments'] as num).toInt(),
    author: _named(r),
    alias: r['alias'] as String?,
  );

  @override
  Future<List<GroupPost>> posts(
    String group,
    GroupSpace space, {
    String? before,
  }) => _guard(
    () async => (await _rows('group_posts', {
      'p_group': group,
      'p_anonymous': space == GroupSpace.anonymous,
      'p_before': before,
    })).map(_post).toList(),
  );

  @override
  Future<GroupPost> post(String id) => _guard(
    () async =>
        _post(_found((await _rows('group_post', {'p_post': id})).firstOrNull)),
  );

  @override
  Future<List<GroupComment>> comments(String post) => _guard(
    () async => [
      for (final r in await _rows('group_comments', {'p_post': post}))
        GroupComment(
          content: _text(ContentType.groupComment, r),
          createdAt: _date(r),
          mine: r['mine'] as bool,
          removed: r['removed'] as bool,
          parentId: r['parent_id'] as String?,
          author: _named(r),
          alias: r['alias'] as String?,
        ),
    ],
  );

  @override
  Future<void> addPost(String group, GroupSpace space, String text) =>
      _run('add_group_post', {
        'p_group': group,
        'p_anonymous': space == GroupSpace.anonymous,
        'p_body': text,
      });

  @override
  Future<void> addComment(String post, String text, {String? parentId}) => _run(
    'add_group_comment',
    {'p_post': post, 'p_body': text, 'p_parent': parentId},
  );

  @override
  Future<void> remove(ContentRef item) => _run('remove_group_content', {
    'p_type': item.type.wireName,
    'p_id': item.id,
  });

  @override
  Future<String?> myAlias(String group) => _guard(
    () => _db.rpc<String?>('my_group_alias', params: {'p_group': group}),
  );
}

class _SupabaseGroupChats implements GroupChatsRepository {
  _SupabaseGroupChats(this._db);
  final SupabaseClient _db;

  Future<List<_Row>> _rows(String name, [Map<String, Object?>? params]) async =>
      (await _db.rpc<List<dynamic>>(name, params: params)).cast<_Row>();

  Future<void> _run(String name, Map<String, Object?> params) =>
      _guard(() => _db.rpc<void>(name, params: params));

  static GroupSpace _space(_Row r) =>
      r['anonymous'] as bool ? GroupSpace.anonymous : GroupSpace.official;

  @override
  Stream<Map<GroupSide, GroupSignal>> watchSignals() => _db
      .from('group_chat_states')
      .stream(primaryKey: ['id'])
      .eq('user_id', _db.auth.currentUser!.id)
      .map(
        (rows) => {
          for (final r in rows)
            (r['group_id'] as String, _space(r)): (
              changes: r['changes'] as int,
              removals: r['removals'] as int,
            ),
        },
      );

  @override
  Future<List<GroupChat>> chats() => _guard(() async {
    final sides = <String, Map<GroupSpace, _Row>>{};
    for (final r in await _rows('my_group_chats')) {
      (sides[r['group_id'] as String] ??= {})[_space(r)] = r;
    }
    GroupChatSide side(_Row r) => GroupChatSide(
      lastText: r['last_body'] as String?,
      lastAt: r['last_at'] == null
          ? null
          : DateTime.parse(r['last_at'] as String).toLocal(),
      lastName: r['last_name'] as String?,
      lastMine: r['last_mine'] == true,
      lastVoice: r['last_voice'] == true,
      unread: r['unread'] as int,
    );
    return [
      for (final MapEntry(key: id, value: both) in sides.entries)
        GroupChat(
          id: id,
          name: both.values.first['name'] as String,
          restricted: both.values.first['restricted'] as bool,
          members: (both.values.first['members'] as num).toInt(),
          muted: both.values.first['muted'] as bool,
          official: side(both[GroupSpace.official]!),
          anonymous: side(both[GroupSpace.anonymous]!),
        ),
    ];
  });

  @override
  Future<List<GroupMessage>> messages(
    String group,
    GroupSpace space, {
    String? before,
    String? after,
  }) => _guard(
    () async => [
      for (final r in await _rows('group_messages', {
        'p_group': group,
        'p_anonymous': space == GroupSpace.anonymous,
        'p_before': ?before,
        'p_after': ?after,
      }))
        GroupMessage(
          content: _SupabaseGroups._text(ContentType.groupMessage, r),
          sentAt: _date(r),
          mine: r['mine'] as bool,
          author: _SupabaseGroups._named(r),
          alias: r['alias'] as String?,
          replyTo: r['reply_to'] as String?,
          photos: _photos(r),
          voice: _voice(r),
        ),
    ],
  );

  @override
  Future<void> send(
    String group,
    GroupSpace space,
    String text, {
    List<String> photos = const [],
    String? voice,
    String? replyTo,
  }) => _run('send_group_message', {
    'p_group': group,
    'p_anonymous': space == GroupSpace.anonymous,
    'p_body': text,
    'p_photos': photos,
    'p_reply_to': replyTo,
    'p_voice': voice,
  });

  @override
  Future<void> markRead(String messageId) =>
      _run('mark_group_read', {'p_message': messageId});

  @override
  Future<void> mute(String group, {required bool muted}) =>
      _run('mute_group', {'p_group': group, 'p_muted': muted});

  @override
  Future<bool> newToAnonymous() =>
      _guard(() => _db.rpc<bool>('new_to_anonymous_chat'));
}

class _SupabaseAdmin implements AdminRepository {
  _SupabaseAdmin(this._db);
  final SupabaseClient _db;

  static DateTime? _at(Object? value) =>
      value == null ? null : DateTime.parse(value as String).toLocal();

  static int _total(List<_Row> rows) =>
      rows.isEmpty ? 0 : (rows.first['total'] as num).toInt();

  Future<List<_Row>> _list(String name, Map<String, Object?> params) async =>
      (await _db.rpc<List<dynamic>>(name, params: params)).cast<_Row>();

  @override
  Future<void> stillHere() => _guard(() => _db.rpc<void>('still_here'));

  @override
  Future<bool> amAdmin() => _guard(() => _db.rpc<bool>('am_admin'));

  @override
  Future<AdminOverview> overview(int days) => _guard(() async {
    final r = await _db.rpc<_Row>('admin_overview', params: {'p_days': days});
    return AdminOverview(
      accounts: r['users'] as int,
      newAccounts: r['new_users'] as int,
      signedIn: r['signed_in'] as int,
      online: r['online'] as int,
      active: r['active'] as int,
    );
  });

  @override
  Future<AdminPage<AdminAccount>> accounts(AdminAccountQuery query) =>
      _guard(() async {
        final rows = await _list('admin_users', {
          'p_search': query.search,
          'p_sort': switch (query.order) {
            AdminOrder.created => 'created',
            AdminOrder.signedIn => 'signed_in',
            AdminOrder.email => 'email',
            AdminOrder.username => 'username',
          },
          'p_descending': query.descending,
          'p_offset': query.offset,
        });
        return AdminPage([
          for (final r in rows)
            AdminAccount(
              email: r['email'] as String?,
              username: r['username'] as String?,
              createdAt: _date(r),
              lastSignInAt: _at(r['last_sign_in_at']),
            ),
        ], _total(rows));
      });

  @override
  Future<(AdminPage<AdminSignIn>, DateTime?)> signIns(int offset) =>
      _guard(() async {
        final rows = await _list('admin_sign_ins', {'p_offset': offset});
        return (
          AdminPage([
            for (final r in rows)
              AdminSignIn(
                email: r['email'] as String?,
                username: r['username'] as String?,
                at: _at(r['at'])!,
                earlier: r['earlier'] == true,
              ),
          ], _total(rows)),
          rows.isEmpty ? null : _at(rows.first['recorded_since']),
        );
      });
}

class _SupabaseProfiles implements ProfileRepository {
  _SupabaseProfiles(this._db);
  final SupabaseClient _db;

  @override
  Future<Profile> fetchProfile(String userId) => _guard(() async {
    final (r, interests) = await (
      _db
          .from('profiles')
          .select('$_personColumns, body, version, lang')
          .eq('id', userId)
          .single(),
      // Empty unless this is the reader or a close friend.
      _db.rpc<List<dynamic>>('profile_interests', params: {'p_user': userId}),
    ).wait;
    return Profile(
      person: _person(r),
      biography: _content(ContentType.biography, r),
      interests: Interest.fromKeys(interests),
    );
  });

  @override
  Future<List<Post>> fetchMyPosts() => _guard(() async {
    final rows = await _db
        .from('post_feed')
        .select()
        .eq('author_id', _db.auth.currentUser!.id)
        .order('created_at', ascending: false)
        .limit(100);
    return [
      for (final r in rows)
        Post(
          id: r['id'] as String,
          author: _author(r),
          content: _content(ContentType.post, r),
          createdAt: _date(r),
          commentCount: r['comment_count'] as int,
          votes: _votes(r),
          photos: _photos(r),
        ),
    ];
  });

  @override
  Future<List<MyComment>> fetchMyComments() => _guard(() async {
    // Row-level security hides comments under posts the reader cannot see.
    final rows = await _db
        .from('post_comments')
        .select(
          'id, post_id, body, version, lang, created_at, sticker, '
          'post:posts!post_id(body)',
        )
        .isFilter('deleted_at', null)
        .eq('author_id', _db.auth.currentUser!.id)
        .order('created_at', ascending: false)
        .limit(100);
    return [
      for (final r in rows)
        MyComment(
          id: r['id'] as String,
          postId: r['post_id'] as String,
          content: _content(ContentType.comment, r),
          createdAt: _date(r),
          postPreview: (r['post'] as _Row?)?['body'] as String?,
          hasSticker: r['sticker'] != null,
        ),
    ];
  });

  /// The function takes no arguments: the server reads the caller from the
  /// session. The client never names a user.
  @override
  Future<List<MyAnonymousActivity>> fetchMyAnonymousActivity() =>
      _guard(() async {
        final rows = await _db.rpc<List<dynamic>>('my_anonymous_activity');
        return [
          for (final r in rows.cast<_Row>())
            () {
              final isThread = r['kind'] == 'thread';
              return MyAnonymousActivity(
                kind: isThread
                    ? AnonymousActivityKind.thread
                    : AnonymousActivityKind.comment,
                id: r['id'] as String,
                threadId: r['thread_id'] as String,
                content: _content(
                  isThread
                      ? ContentType.anonymousThread
                      : ContentType.anonymousComment,
                  r,
                ),
                createdAt: _date(r),
                threadPreview: r['thread_body'] as String,
                hasSticker: r['sticker'] as bool,
              );
            }(),
        ];
      });

  @override
  Future<void> updateBiography(String text) => _guard(
    () => _db
        .from('profiles')
        .update({'body': text})
        .eq('id', _db.auth.currentUser!.id),
  );

  @override
  Future<void> updateInterests(List<Interest> interests) => _guard(
    () => _db
        .from('profiles')
        .update({
          'interests': [for (final i in interests) i.key],
        })
        .eq('id', _db.auth.currentUser!.id),
  );

  @override
  Future<void> updateDisplayName(String name) => _guard(
    () => _db
        .from('profiles')
        .update({'display_name': name})
        .eq('id', _db.auth.currentUser!.id),
  );

  @override
  Future<void> uploadAvatar(Uint8List jpeg) =>
      _uploadPicture(_db, jpeg, avatar: true);

  @override
  Future<void> removeAvatar() => _guard(() => _db.rpc<void>('remove_avatar'));

  @override
  Future<Uint8List> downloadAvatar(String avatar) =>
      _guard(() => _db.storage.from('avatars').download('$avatar.jpg'));
}

class _SupabaseSafety implements SafetyRepository {
  _SupabaseSafety(this._db);
  final SupabaseClient _db;

  @override
  Future<void> report(ContentRef content, ReportReason reason) =>
      _guard(() async {
        try {
          await _db.from('reports').insert({
            'content_type': content.type.wireName,
            'content_id': content.id,
            'reason': reason.name,
          });
        } on PostgrestException catch (e) {
          // Reporting the same thing twice is fine.
          if (e.code != '23505') rethrow;
        }
      });

  @override
  Future<void> block(String userId) => _guard(() async {
    try {
      await _db.from('blocks').insert({
        'blocker_id': _db.auth.currentUser!.id,
        'blocked_id': userId,
      });
    } on PostgrestException catch (e) {
      if (e.code != '23505') rethrow;
    }
  });
}

/// Calls the `translate` server function. Sends ids, never text or keys.
class SupabaseTranslationProvider implements TranslationProvider {
  SupabaseTranslationProvider(this._db);
  final SupabaseClient _db;

  @override
  Future<Translation> translate(TranslationRequest request) => _guard(() async {
    try {
      final response = await _db.functions
          .invoke(
            'translate',
            body: {
              'content_type': request.content.type.wireName,
              'content_id': request.content.id,
              'target': request.target.tag,
            },
          )
          .timeout(const Duration(seconds: 30));
      return parseTranslation(response.data, request.target);
    } on FunctionException catch (e) {
      throw AppFailure(translationFailureFor(e.status), '${e.details}');
    }
  });
}

FailureCode translationFailureFor(int status) => switch (status) {
  401 || 403 || 404 => FailureCode.permission,
  413 => FailureCode.tooLong,
  429 => FailureCode.rateLimited,
  _ => FailureCode.translationUnavailable,
};

Translation parseTranslation(Object? data, AppLanguage target) {
  if (data case {
    'text': final String text,
    'source': final String source,
    'engine': final String engine,
  }) {
    return Translation(
      text: text,
      source: AppLanguage.tryParse(source),
      target: target,
      engine: engine,
    );
  }
  throw const AppFailure(
    FailureCode.translationUnavailable,
    'unexpected response shape',
  );
}
