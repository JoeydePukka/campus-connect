import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/config/app_config.dart';
import '../features/admin/domain/admin_repository.dart';
import '../features/alias_chats/domain/alias_chats_repository.dart';
import '../features/anonymous/domain/anonymous_repository.dart';
import '../features/authentication/domain/auth_repository.dart';
import '../features/authoring/domain/authoring_repository.dart';
import '../features/campus_feed/domain/feed_repository.dart';
import '../features/friends/domain/friends_repository.dart';
import '../features/groups/domain/group_chats.dart';
import '../features/groups/domain/groups_repository.dart';
import '../features/messaging/domain/chat_receipts.dart';
import '../features/messaging/domain/messaging_repository.dart';
import '../features/notifications/domain/notifications_repository.dart';
import '../features/photos/domain/photos.dart';
import '../features/profile/domain/profile_repository.dart';
import '../features/push/domain/push.dart';
import '../features/safety/domain/safety_repository.dart';
import '../features/stickers/domain/stickers.dart';
import '../features/translation/domain/translation_provider.dart';
import '../features/voice/domain/voice.dart';
import '../features/voting/domain/votes.dart';
import '../shared/live/live_updates.dart';
import '../shared/models/person.dart';

/// Everything the app needs from a backend. Moving to a China-hosted backend
/// means writing another one of these; no screen changes.
class Backend {
  const Backend({
    required this.auth,
    required this.feed,
    required this.anonymous,
    required this.votes,
    required this.authoring,
    required this.photos,
    required this.voice,
    required this.stickers,
    required this.aliasChats,
    required this.messaging,
    required this.receipts,
    required this.friends,
    required this.groups,
    required this.groupChats,
    required this.notifications,
    required this.live,
    required this.push,
    required this.profiles,
    required this.safety,
    required this.translation,
    required this.admin,
  });

  final AuthRepository auth;
  final FeedRepository feed;
  final AnonymousRepository anonymous;
  final VotesRepository votes;
  final AuthoringRepository authoring;
  final PhotosRepository photos;
  final VoiceRepository voice;
  final StickersRepository stickers;
  final AliasChatsRepository aliasChats;
  final MessagingRepository messaging;
  final ChatReceiptsRepository receipts;
  final FriendsRepository friends;
  final GroupsRepository groups;
  final GroupChatsRepository groupChats;
  final NotificationsRepository notifications;
  final LiveUpdates live;
  final PushRepository push;
  final ProfileRepository profiles;
  final SafetyRepository safety;
  final TranslationProvider translation;
  final AdminRepository admin;
}

final appConfigProvider = Provider((ref) => const AppConfig());

/// Overridden in `main` with the backend for this build.
final backendProvider = Provider<Backend>(
  (ref) => throw UnimplementedError('Overridden at startup'),
);

final authRepositoryProvider = Provider(
  (ref) => ref.watch(backendProvider).auth,
);

final sessionProvider = StreamProvider<SessionUser?>(
  (ref) => ref.watch(authRepositoryProvider).watchSession(),
);

/// Changes only when a different person signs in. Providers holding user data
/// watch this so nothing leaks from one account to the next.
final currentUserIdProvider = Provider<String?>(
  (ref) => ref.watch(sessionProvider.select((s) => s.value?.id)),
);
