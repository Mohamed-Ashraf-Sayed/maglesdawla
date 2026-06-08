enum UserRole { member, editor, admin, superAdmin }

enum UserStatus { pending, approved, rejected, suspended }

UserRole _parseRole(String? s) {
  switch (s) {
    case 'ADMIN':
      return UserRole.admin;
    case 'SUPER_ADMIN':
      return UserRole.superAdmin;
    case 'EDITOR':
      return UserRole.editor;
    default:
      return UserRole.member;
  }
}

UserStatus _parseStatus(String? s) {
  switch (s) {
    case 'APPROVED':
      return UserStatus.approved;
    case 'REJECTED':
      return UserStatus.rejected;
    case 'SUSPENDED':
      return UserStatus.suspended;
    default:
      return UserStatus.pending;
  }
}

class AppUser {
  final String id;
  final String email;
  final String? nationalId;
  final UserRole role;
  final UserStatus status;
  final bool emailVerified;
  final String? rejectionReason;

  AppUser({
    required this.id,
    required this.email,
    this.nationalId,
    required this.role,
    required this.status,
    this.emailVerified = false,
    this.rejectionReason,
  });

  bool get isAdmin => role == UserRole.admin || role == UserRole.superAdmin;
  bool get isEditor => role == UserRole.editor;

  /// Whether the user can add/edit/delete events and contracts.
  bool get canManageContent => isAdmin || isEditor;

  /// True if the user registered with national ID and the email is auto-generated.
  bool get hasRealEmail =>
      email.isNotEmpty && !email.endsWith('@maglesdawla.local');

  factory AppUser.fromJson(Map<String, dynamic> json) => AppUser(
        id: json['id'] as String,
        email: json['email'] as String,
        nationalId: json['nationalId'] as String?,
        role: _parseRole(json['role'] as String?),
        status: _parseStatus(json['status'] as String?),
        emailVerified: json['emailVerified'] as bool? ?? false,
        rejectionReason: json['rejectionReason'] as String?,
      );
}
