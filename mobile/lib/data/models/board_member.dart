class BoardMember {
  final String id;
  final String name;
  final String clubRole;
  final String? courtRole;
  final String? photoUrl;
  final int order;

  BoardMember({
    required this.id,
    required this.name,
    required this.clubRole,
    this.courtRole,
    this.photoUrl,
    required this.order,
  });

  factory BoardMember.fromJson(Map<String, dynamic> json) => BoardMember(
        id: json['id'] as String,
        name: json['name'] as String,
        clubRole: json['clubRole'] as String,
        courtRole: json['courtRole'] as String?,
        photoUrl: json['photoUrl'] as String?,
        order: json['order'] as int? ?? 0,
      );
}
