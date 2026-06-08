import '../../core/constants/api_constants.dart';
import '../../core/network/dio_client.dart';
import '../models/admin_stats.dart';
import '../models/member.dart';

class PendingRequest {
  final String userId;
  final String? memberId;
  final String email;
  final String? nationalId;
  final String fullNameAr;
  final String? fullNameEn;
  final String judicialRank;
  final String currentCourt;
  final String? workPlace;
  final String? accountingUnit;
  final String mobile;
  final String? secondaryMobile;
  final String? homePhone;
  final String? whatsapp;
  final String? address;
  final String? correspondenceAddress;
  final String? governorate;
  final String? idFrontUrl;
  final String? idBackUrl;
  final String? membershipCardUrl;
  final String? photoUrl;
  final DateTime createdAt;

  PendingRequest({
    required this.userId,
    required this.memberId,
    required this.email,
    this.nationalId,
    required this.fullNameAr,
    this.fullNameEn,
    required this.judicialRank,
    required this.currentCourt,
    this.workPlace,
    this.accountingUnit,
    required this.mobile,
    this.secondaryMobile,
    this.homePhone,
    this.whatsapp,
    this.address,
    this.correspondenceAddress,
    this.governorate,
    this.idFrontUrl,
    this.idBackUrl,
    this.membershipCardUrl,
    this.photoUrl,
    required this.createdAt,
  });

  /// Returns true when the email is real (not auto-generated from nationalId).
  bool get hasRealEmail =>
      email.isNotEmpty && !email.endsWith('@maglesdawla.local');

  /// Best identifier to show: nationalId if no real email, otherwise email.
  String get displayIdentifier =>
      hasRealEmail ? email : (nationalId ?? email);

  factory PendingRequest.fromJson(Map<String, dynamic> json) {
    final m = json['member'] as Map<String, dynamic>?;
    return PendingRequest(
      userId: json['id'] as String,
      memberId: m?['id'] as String?,
      email: json['email'] as String,
      nationalId: json['nationalId'] as String?,
      fullNameAr: m?['fullNameAr'] as String? ?? '',
      fullNameEn: m?['fullNameEn'] as String?,
      judicialRank: m?['judicialRank'] as String? ?? '',
      currentCourt: m?['currentCourt'] as String? ?? '',
      workPlace: m?['workPlace'] as String?,
      accountingUnit: m?['accountingUnit'] as String?,
      mobile: m?['mobile'] as String? ?? '',
      secondaryMobile: m?['secondaryMobile'] as String?,
      homePhone: m?['homePhone'] as String?,
      whatsapp: m?['whatsapp'] as String?,
      address: m?['address'] as String?,
      correspondenceAddress: m?['correspondenceAddress'] as String?,
      governorate: m?['governorate'] as String?,
      idFrontUrl: m?['idFrontUrl'] as String?,
      idBackUrl: m?['idBackUrl'] as String?,
      membershipCardUrl: m?['membershipCardUrl'] as String?,
      photoUrl: m?['photoUrl'] as String?,
      createdAt: DateTime.parse(json['createdAt'] as String),
    );
  }
}

class AdminRepository {
  final DioClient client;
  AdminRepository(this.client);

  Future<List<PendingRequest>> pending() async {
    final res = await client.dio.get(ApiConstants.adminPending);
    return (res.data['items'] as List)
        .map((e) => PendingRequest.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<PendingRequest>> suspended() async {
    final res = await client.dio.get('/admin/suspended');
    return (res.data['items'] as List)
        .map((e) => PendingRequest.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> approve(String userId) async {
    await client.dio.post('/admin/members/$userId/approve');
  }

  Future<void> reject(String userId, String? reason) async {
    await client.dio.post('/admin/members/$userId/reject', data: {'reason': reason});
  }

  Future<Member> getMember(String memberId) async {
    final res = await client.dio.get('${ApiConstants.members}/$memberId');
    return Member.fromJson(res.data['member'] as Map<String, dynamic>);
  }

  Future<Member> updateMember(String memberId, Map<String, dynamic> data) async {
    final res = await client.dio.patch('/admin/members/$memberId', data: data);
    return Member.fromJson(res.data['member'] as Map<String, dynamic>);
  }

  Future<void> deleteMember(String memberId) async {
    await client.dio.delete('/admin/members/$memberId');
  }

  Future<void> setMemberPassword(String memberId, String newPassword) async {
    await client.dio.post(
      '/admin/members/$memberId/set-password',
      data: {'newPassword': newPassword},
    );
  }

  Future<void> suspend(String userId) async {
    await client.dio.post('/admin/members/$userId/suspend');
  }

  Future<void> reactivate(String userId) async {
    await client.dio.post('/admin/members/$userId/reactivate');
  }

  Future<void> broadcast({required String title, required String body}) async {
    await client.dio.post(ApiConstants.adminBroadcast, data: {
      'title': title,
      'body': body,
    });
  }

  Future<AdminStats> stats() async {
    final res = await client.dio.get(ApiConstants.adminStats);
    return AdminStats.fromJson(res.data as Map<String, dynamic>);
  }

  Future<List<MemberLog>> memberLogs(String memberId) async {
    final res = await client.dio.get('/admin/members/$memberId/logs');
    return (res.data['items'] as List)
        .map((e) => MemberLog.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<({List<MemberLog> items, String? nextCursor})> adminLogs({
    String? cursor,
    int limit = 30,
  }) async {
    final res = await client.dio.get(
      '/admin/logs',
      queryParameters: {
        'limit': limit,
        if (cursor != null) 'cursor': cursor,
      },
    );
    final items = (res.data['items'] as List)
        .map((e) => MemberLog.fromJson(e as Map<String, dynamic>))
        .toList();
    return (items: items, nextCursor: res.data['nextCursor'] as String?);
  }

  // --- Password reset requests ---

  Future<List<ResetRequest>> resetRequests() async {
    final res = await client.dio.get('/admin/reset-requests');
    return (res.data['items'] as List)
        .map((e) => ResetRequest.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<int> resetRequestsCount() async {
    final res = await client.dio.get('/admin/reset-requests/count');
    return res.data['count'] as int? ?? 0;
  }

  Future<void> approveResetRequest(String id) async {
    await client.dio.post('/admin/reset-requests/$id/approve');
  }

  Future<void> rejectResetRequest(String id) async {
    await client.dio.post('/admin/reset-requests/$id/reject');
  }
}

class ResetRequest {
  final String id;
  final String userId;
  final String? name;
  final String? nationalId;
  final String? mobile;
  final DateTime createdAt;

  ResetRequest({
    required this.id,
    required this.userId,
    this.name,
    this.nationalId,
    this.mobile,
    required this.createdAt,
  });

  factory ResetRequest.fromJson(Map<String, dynamic> json) => ResetRequest(
        id: json['id'] as String,
        userId: json['userId'] as String,
        name: json['name'] as String?,
        nationalId: json['nationalId'] as String?,
        mobile: json['mobile'] as String?,
        createdAt: DateTime.parse(json['createdAt'] as String),
      );
}

class MemberLog {
  final String id;
  final String action;
  final Map<String, dynamic>? details;
  final String? adminName;
  final String? targetName;
  final DateTime createdAt;

  MemberLog({
    required this.id,
    required this.action,
    this.details,
    this.adminName,
    this.targetName,
    required this.createdAt,
  });

  factory MemberLog.fromJson(Map<String, dynamic> json) => MemberLog(
        id: json['id'] as String,
        action: json['action'] as String,
        details: json['details'] as Map<String, dynamic>?,
        adminName: json['adminName'] as String?,
        targetName: json['targetName'] as String?,
        createdAt: DateTime.parse(json['createdAt'] as String),
      );

  String get actionLabel {
    switch (action) {
      case 'APPROVE_MEMBER':
        return 'وافق على العضوية';
      case 'REJECT_MEMBER':
        return 'رفض العضوية';
      case 'SUSPEND_MEMBER':
        return 'علّق الحساب';
      case 'REACTIVATE_MEMBER':
        return 'أعاد تفعيل الحساب';
      case 'UPDATE_MEMBER':
        return 'عدّل البيانات';
      case 'DELETE_MEMBER':
        return 'حذف العضو';
      case 'BROADCAST_NOTIFICATION':
        return 'أرسل إشعاراً جماعياً';
      case 'CREATE_EVENT':
        return 'أضاف خبر / مناسبة';
      case 'UPDATE_EVENT':
        return 'عدّل خبر / مناسبة';
      case 'DELETE_EVENT':
        return 'حذف خبر / مناسبة';
      case 'CREATE_CONTRACT':
        return 'رفع تعاقد';
      case 'UPDATE_CONTRACT':
        return 'عدّل تعاقد';
      case 'DELETE_CONTRACT':
        return 'حذف تعاقد';
      case 'CREATE_BOARD_MEMBER':
        return 'أضاف عضو لمجلس الإدارة';
      case 'UPDATE_BOARD_MEMBER':
        return 'عدّل عضو في مجلس الإدارة';
      case 'DELETE_BOARD_MEMBER':
        return 'حذف عضو من مجلس الإدارة';
      case 'CREATE_EMPLOYEE':
        return 'أضاف موظف';
      case 'UPDATE_EMPLOYEE':
        return 'عدّل موظف';
      case 'DELETE_EMPLOYEE':
        return 'حذف موظف';
      case 'APPROVE_PASSWORD_RESET':
        return 'وافق على استعادة كلمة المرور';
      case 'REJECT_PASSWORD_RESET':
        return 'رفض استعادة كلمة المرور';
      case 'SET_MEMBER_PASSWORD':
        return 'عيّن كلمة مرور للعضو';
      default:
        return action;
    }
  }
}
