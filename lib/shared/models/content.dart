import '../../core/localization/app_language.dart';

/// Every kind of text users can write. Marketplace, event and restaurant text
/// join this list when those modules are built.
enum ContentType {
  post('post'),
  comment('comment'),
  anonymousThread('anonymous_thread'),
  anonymousComment('anonymous_comment'),
  message('message'),
  anonymousMessage('anonymous_message'),
  biography('biography'),
  groupPost('group_post'),
  groupComment('group_comment'),
  groupMessage('group_message');

  const ContentType(this.wireName);
  final String wireName;
}

/// Points at one exact version of a piece of user content.
class ContentRef {
  const ContentRef(this.type, this.id, {this.version = 1});

  final ContentType type;
  final String id;
  final int version;

  @override
  bool operator ==(Object other) =>
      other is ContentRef &&
      other.type == type &&
      other.id == id &&
      other.version == version;

  @override
  int get hashCode => Object.hash(type, id, version);

  @override
  String toString() => '${type.wireName}/$id@$version';
}

/// Original text exactly as its author wrote it. Never replaced by a
/// translation.
class UserContent {
  const UserContent({
    required this.ref,
    required this.text,
    this.language,
    this.edited = false,
    this.editableUntil,
  });

  final ContentRef ref;
  final String text;

  /// Null until detected.
  final AppLanguage? language;
  final bool edited;

  /// By this device's clock, worked out from the seconds the server says are
  /// left. Only the author may use it.
  final DateTime? editableUntil;

  bool get canEdit => editableUntil?.isAfter(DateTime.now()) ?? false;
}
