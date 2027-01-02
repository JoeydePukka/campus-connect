import 'dart:typed_data';

import '../../../shared/models/content.dart';
import '../../../shared/models/person.dart';
import '../../campus_feed/domain/feed_repository.dart';
import 'interest.dart';

class Profile {
  const Profile({
    required this.person,
    required this.biography,
    this.interests = const [],
  });
  final Person person;
  final UserContent biography;

  /// In the order in which they were chosen. Empty unless the reader is this
  /// person or a close friend.
  final List<Interest> interests;
}

/// A comment or reply written by the signed-in student.
class MyComment {
  const MyComment({
    required this.id,
    required this.postId,
    required this.content,
    required this.createdAt,
    this.postPreview,
    this.hasSticker = false,
  });

  final String id;
  final String postId;
  final UserContent content;
  final DateTime createdAt;

  /// Start of the post it was written under. Null when that post can no longer
  /// be shown to the reader, for example after blocking its author.
  final String? postPreview;
  final bool hasSticker;
}

enum AnonymousActivityKind { thread, comment }

/// One entry of the signed-in student's own anonymous history. Deliberately
/// carries no account fields and nothing about other people: it exists only
/// inside the private activity area of the account that wrote it.
class MyAnonymousActivity {
  const MyAnonymousActivity({
    required this.kind,
    required this.id,
    required this.threadId,
    required this.content,
    required this.createdAt,
    required this.threadPreview,
    this.hasSticker = false,
  });

  final AnonymousActivityKind kind;
  final String id;

  /// The discussion to open.
  final String threadId;
  final UserContent content;
  final DateTime createdAt;

  /// Start of the discussion the entry belongs to.
  final String threadPreview;
  final bool hasSticker;
}

abstract interface class ProfileRepository {
  Future<Profile> fetchProfile(String userId);
  Future<void> updateBiography(String text);
  Future<void> updateInterests(List<Interest> interests);
  Future<void> updateDisplayName(String name);

  /// A small square JPEG that replaces the caller's profile picture.
  Future<void> uploadAvatar(Uint8List jpeg);
  Future<void> removeAvatar();

  /// Only works for people whose profile the caller can read.
  Future<Uint8List> downloadAvatar(String avatar);

  /// Posts written by the caller, newest first. Takes no user id.
  Future<List<Post>> fetchMyPosts();

  /// Comments and replies written by the caller, newest first.
  Future<List<MyComment>> fetchMyComments();

  /// The caller's own anonymous threads and comments, newest first. Takes no
  /// user id: the server derives the caller from the session.
  Future<List<MyAnonymousActivity>> fetchMyAnonymousActivity();
}
