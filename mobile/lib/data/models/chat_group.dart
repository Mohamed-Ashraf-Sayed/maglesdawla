class ChatGroup {
  final String id;
  final String name;
  final String? description;
  final String? photoUrl;
  final int? membersCount;
  final bool isGroupAdmin;
  final String? lastMessageBody;
  final DateTime? lastMessageAt;
  final int unreadCount;
  final bool hasUnread;
  final DateTime createdAt;

  ChatGroup({
    required this.id,
    required this.name,
    this.description,
    this.photoUrl,
    this.membersCount,
    this.isGroupAdmin = false,
    this.lastMessageBody,
    this.lastMessageAt,
    this.unreadCount = 0,
    this.hasUnread = false,
    required this.createdAt,
  });

  factory ChatGroup.fromJson(Map<String, dynamic> json) {
    final last = json['lastMessage'] as Map<String, dynamic>?;
    return ChatGroup(
      id: json['id'] as String,
      name: json['name'] as String,
      description: json['description'] as String?,
      photoUrl: json['photoUrl'] as String?,
      membersCount: json['membersCount'] as int?,
      isGroupAdmin: json['isGroupAdmin'] as bool? ?? false,
      lastMessageBody: last?['body'] as String?,
      lastMessageAt: json['lastMessageAt'] != null
          ? DateTime.parse(json['lastMessageAt'] as String).toLocal()
          : null,
      unreadCount: json['unreadCount'] as int? ?? 0,
      hasUnread: json['hasUnread'] as bool? ?? false,
      createdAt: DateTime.parse(json['createdAt'] as String).toLocal(),
    );
  }
}

class ChatGroupMemberInfo {
  final String userId;
  final bool isAdmin;
  final String name;
  final String? photoUrl;
  final DateTime? lastReadAt;
  final DateTime? lastSeenAt;
  final bool online;

  ChatGroupMemberInfo({
    required this.userId,
    required this.isAdmin,
    required this.name,
    this.photoUrl,
    this.lastReadAt,
    this.lastSeenAt,
    this.online = false,
  });

  factory ChatGroupMemberInfo.fromJson(Map<String, dynamic> json) =>
      ChatGroupMemberInfo(
        userId: json['userId'] as String,
        isAdmin: json['isAdmin'] as bool? ?? false,
        name: (json['name'] as String?) ?? '—',
        photoUrl: json['photoUrl'] as String?,
        lastReadAt: json['lastReadAt'] != null
            ? DateTime.parse(json['lastReadAt'] as String).toLocal()
            : null,
        lastSeenAt: json['lastSeenAt'] != null
            ? DateTime.parse(json['lastSeenAt'] as String).toLocal()
            : null,
        online: json['online'] as bool? ?? false,
      );
}

class ChatGroupDetail {
  final String id;
  final String name;
  final String? description;
  final String? photoUrl;
  final bool isGroupAdmin;
  final List<ChatGroupMemberInfo> members;
  final DateTime createdAt;

  ChatGroupDetail({
    required this.id,
    required this.name,
    this.description,
    this.photoUrl,
    required this.isGroupAdmin,
    required this.members,
    required this.createdAt,
  });

  factory ChatGroupDetail.fromJson(Map<String, dynamic> json) =>
      ChatGroupDetail(
        id: json['id'] as String,
        name: json['name'] as String,
        description: json['description'] as String?,
        photoUrl: json['photoUrl'] as String?,
        isGroupAdmin: json['isGroupAdmin'] as bool? ?? false,
        members: ((json['members'] as List?) ?? [])
            .map((e) => ChatGroupMemberInfo.fromJson(e as Map<String, dynamic>))
            .toList(),
        createdAt: DateTime.parse(json['createdAt'] as String).toLocal(),
      );
}
