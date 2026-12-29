import '../../../shared/models/person.dart';

/// A pending request. [person] is always the other student.
class FriendRequest {
  const FriendRequest({
    required this.id,
    required this.person,
    required this.createdAt,
  });

  final String id;
  final Person person;
  final DateTime createdAt;
}

/// An accepted friendship. [id] is the id of the request it came from.
class Friend {
  const Friend({required this.id, required this.person});

  final String id;
  final Person person;
}

class FriendsOverview {
  const FriendsOverview({
    this.incoming = const [],
    this.outgoing = const [],
    this.friends = const [],
  });

  final List<FriendRequest> incoming;
  final List<FriendRequest> outgoing;
  final List<Friend> friends;

  bool get isEmpty => incoming.isEmpty && outgoing.isEmpty && friends.isEmpty;
}

/// Every method throws a permission failure when the action is not allowed:
/// yourself, another campus, a blocked student (either direction), or a
/// request that is not yours to act on.
abstract interface class FriendsRepository {
  Future<FriendsOverview> fetchFriends();

  /// Repeating a request is harmless. If the other student already asked you,
  /// both requests become one friendship.
  Future<void> sendRequest(String userId);

  /// Only the recipient. Accepting twice is harmless.
  Future<void> acceptRequest(String requestId);

  /// Only the recipient, only while pending.
  Future<void> declineRequest(String requestId);

  /// Only the sender, only while pending.
  Future<void> cancelRequest(String requestId);
}
