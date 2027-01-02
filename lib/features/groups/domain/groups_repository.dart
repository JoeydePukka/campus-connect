import '../../../shared/models/content.dart';
import '../../../shared/models/person.dart';

/// In order of rank. Roles count only inside their own group.
enum GroupRole {
  owner,
  admin,
  moderator,
  member;

  /// Invites, edits the group and removes members.
  bool get manages => this == owner || this == admin;

  /// Removes what others wrote.
  bool get moderates => this != member;
}

class Group {
  const Group({
    required this.id,
    required this.name,
    required this.description,
    required this.restricted,
    required this.members,
    this.role,
    this.invited = false,
    this.invitedBy,
  });
  final String id;
  final String name;
  final String description;

  /// Only invited students, and those with its QR code, can join or find out that
  /// it exists.
  final bool restricted;
  final int members;

  /// The reader's own. Null when they are not in the group.
  final GroupRole? role;
  final bool invited;

  /// A username.
  final String? invitedBy;

  /// Whether the reader has a QR code to show.
  bool get shares => role != null && (!restricted || role!.manages);
}

class GroupMember {
  const GroupMember(this.person, this.role);
  final Person person;
  final GroupRole role;
}

/// Where in a group something is written. Membership is the same for both.
enum GroupSpace { official, anonymous }

class GroupPost {
  const GroupPost({
    required this.content,
    required this.groupId,
    required this.space,
    required this.createdAt,
    required this.mine,
    required this.comments,
    this.author,
    this.alias,
  });
  final UserContent content;
  final String groupId;
  final GroupSpace space;

  /// To the minute on the anonymous side.
  final DateTime createdAt;
  final bool mine;
  final int comments;

  /// On the official side only.
  final Person? author;

  /// On the anonymous side only: the author's name today, whenever they wrote.
  final String? alias;

  String get id => content.ref.id;
}

class GroupComment {
  const GroupComment({
    required this.content,
    required this.createdAt,
    required this.mine,
    required this.removed,
    this.parentId,
    this.author,
    this.alias,
  });
  final UserContent content;
  final DateTime createdAt;
  final bool mine;

  /// An empty place, or someone the reader has blocked.
  final bool removed;
  final String? parentId;
  final Person? author;
  final String? alias;

  String get id => content.ref.id;
}

enum InviteResult { invited, member, unknown }

/// Opens one group for whoever has it, until [until].
typedef GroupCode = ({String code, DateTime until});

/// The server decides who may do each of these. Anonymous entries never come
/// with an account, not even for the people who look after the group.
abstract interface class GroupsRepository {
  static const pageSize = 30;

  Future<List<Group>> mine();
  Future<List<Group>> invitations();

  /// Open groups the reader is not in.
  Future<List<Group>> discover(String search);

  /// Fails as "gone" also for a group the reader may not know about.
  Future<Group> details(String group);

  /// Whether the platform lets this account create invitation-only groups.
  Future<bool> mayCreateRestricted();

  /// Returns the new group's id.
  Future<String> create({
    required String name,
    required String description,
    required bool restricted,
  });
  Future<void> edit(
    String group, {
    required String name,
    required String description,
  });
  Future<void> delete(String group);

  /// Also accepts an invitation.
  Future<void> join(String group);
  Future<void> declineInvitation(String group);
  Future<void> leave(String group);

  /// The reader's own code, which stays the same for a day. Any member of a public
  /// group has one; in an invitation-only group its owner and admins.
  Future<GroupCode> code(String group);

  /// Every code of the group stops working.
  Future<void> resetCodes(String group);

  /// Fails as "gone" for a code that does not work, whatever the reason.
  Future<Group> byCode(String code);

  /// Returns the group's id.
  Future<String> joinByCode(String code);

  Future<List<GroupMember>> members(String group);
  Future<List<Person>> invited(String group);
  Future<Map<String, InviteResult>> invite(String group, List<String> names);
  Future<void> withdrawInvitation(String group, String username);
  Future<void> removeMember(String group, String user);

  /// [GroupRole.owner] hands the group over.
  Future<void> setRole(String group, String user, GroupRole role);

  /// Newest first, [pageSize] at a time, continuing after the post [before].
  Future<List<GroupPost>> posts(
    String group,
    GroupSpace space, {
    String? before,
  });
  Future<GroupPost> post(String id);
  Future<List<GroupComment>> comments(String post);
  Future<void> addPost(String group, GroupSpace space, String text);

  /// On the side the post is on.
  Future<void> addComment(String post, String text, {String? parentId});
  Future<void> remove(ContentRef item);

  /// The reader's own alias today, or null before they have one.
  Future<String?> myAlias(String group);
}
