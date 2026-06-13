class ChatMessage {
  final String id;
  final String groupId;
  final String body;
  final DateTime createdAt;
  final String authorId;
  final String authorName;
  final String? authorPhotoUrl;
  final String? attachmentUrl;
  final String? attachmentType; // 'image' or 'pdf'
  final String? attachmentName;

  ChatMessage({
    required this.id,
    required this.groupId,
    required this.body,
    required this.createdAt,
    required this.authorId,
    required this.authorName,
    this.authorPhotoUrl,
    this.attachmentUrl,
    this.attachmentType,
    this.attachmentName,
  });

  bool get hasAttachment => attachmentUrl != null && attachmentUrl!.isNotEmpty;
  bool get isImage => attachmentType == 'image';
  bool get isPdf => attachmentType == 'pdf';

  factory ChatMessage.fromJson(Map<String, dynamic> json) {
    final author = json['author'] as Map<String, dynamic>?;
    return ChatMessage(
      id: json['id'] as String,
      groupId: json['groupId'] as String,
      body: (json['body'] as String?) ?? '',
      createdAt: DateTime.parse(json['createdAt'] as String).toLocal(),
      authorId: (author?['id'] as String?) ?? '',
      authorName: (author?['name'] as String?) ?? '—',
      authorPhotoUrl: author?['photoUrl'] as String?,
      attachmentUrl: json['attachmentUrl'] as String?,
      attachmentType: json['attachmentType'] as String?,
      attachmentName: json['attachmentName'] as String?,
    );
  }
}
