import 'package:dio/dio.dart';
import '../../core/constants/api_constants.dart';
import '../../core/network/dio_client.dart';
import '../../core/network/upload_helpers.dart';
import '../models/user.dart';
import '../models/member.dart';

class AuthRepository {
  final DioClient client;
  final TokenStorage tokens;
  AuthRepository(this.client, this.tokens);

  Future<({AppUser user, String? message})> register(
    Map<String, dynamic> body, {
    required String idFrontPath,
    required String idBackPath,
    String? membershipCardPath,
    String? profilePhotoPath,
  }) async {
    final form = FormData.fromMap({
      ...body,
      'idFront': await imageMultipart(idFrontPath),
      'idBack': await imageMultipart(idBackPath),
      if (membershipCardPath != null)
        'membershipCard': await imageMultipart(membershipCardPath),
      if (profilePhotoPath != null)
        'profilePhoto': await imageMultipart(profilePhotoPath),
    });
    final res = await client.dio.post(ApiConstants.register, data: form);
    // Registration now returns a session so the pending member can poll their
    // approval status without being logged out.
    final access = res.data['accessToken'] as String?;
    final refresh = res.data['refreshToken'] as String?;
    if (access != null && refresh != null) {
      await tokens.save(access, refresh);
    }
    return (
      user: AppUser.fromJson(res.data['user'] as Map<String, dynamic>),
      message: res.data['message'] as String?,
    );
  }

  Future<AppUser> login(String identifier, String password) async {
    // identifier can be either email or national ID
    final isNationalId = RegExp(r'^\d{8,16}$').hasMatch(identifier);
    final res = await client.dio.post(
      ApiConstants.login,
      data: {
        if (isNationalId) 'nationalId': identifier else 'email': identifier,
        'password': password,
      },
    );
    final access = res.data['accessToken'] as String;
    final refresh = res.data['refreshToken'] as String;
    await tokens.save(access, refresh);
    return AppUser.fromJson(res.data['user'] as Map<String, dynamic>);
  }

  Future<void> serverLogout() async {
    final refresh = await tokens.getRefresh();
    if (refresh != null) {
      try {
        await client.dio.post(ApiConstants.logout, data: {'refreshToken': refresh});
      } catch (_) {}
    }
  }

  Future<void> requestPasswordReset(String email) async {
    await client.dio.post(ApiConstants.passwordRequest, data: {'email': email});
  }

  Future<void> verifyResetCode(String email, String code) async {
    await client.dio.post(
      ApiConstants.passwordVerify,
      data: {'email': email, 'code': code},
    );
  }

  Future<void> resetPassword(String email, String code, String newPassword) async {
    await client.dio.post(
      ApiConstants.passwordReset,
      data: {'email': email, 'code': code, 'newPassword': newPassword},
    );
  }

  // --- Admin-mediated reset by national ID + registered mobile ---

  /// Sends a reset request to the admins. Returns the request status
  /// ('PENDING' or 'APPROVED').
  Future<String> requestResetByNationalId(
    String nationalId,
    String mobile,
    String fullName,
  ) async {
    final res = await client.dio.post(
      '/password/request-by-id',
      data: {
        'nationalId': nationalId,
        'mobile': mobile,
        'fullName': fullName,
      },
    );
    return res.data['status'] as String? ?? 'PENDING';
  }

  /// Polls the request status: PENDING | APPROVED | EXPIRED | NONE.
  Future<String> resetRequestStatus(String nationalId, String mobile) async {
    final res = await client.dio.get(
      '/password/request-status',
      queryParameters: {'nationalId': nationalId, 'mobile': mobile},
    );
    return res.data['status'] as String? ?? 'NONE';
  }

  /// Sets a new password after admin approval.
  Future<void> resetByApproval(
    String nationalId,
    String mobile,
    String newPassword,
  ) async {
    await client.dio.post(
      '/password/reset-by-approval',
      data: {
        'nationalId': nationalId,
        'mobile': mobile,
        'newPassword': newPassword,
      },
    );
  }

  Future<void> requestEmailVerification() async {
    await client.dio.post(ApiConstants.emailRequestCode);
  }

  Future<void> confirmEmail(String code) async {
    await client.dio.post(ApiConstants.emailConfirm, data: {'code': code});
  }

  Future<void> deleteAccount(String password) async {
    await client.dio.delete(ApiConstants.me, data: {'password': password});
    await tokens.clear();
  }

  Future<({AppUser user, Member? member, Map<String, dynamic> raw})> me() async {
    final res = await client.dio.get(ApiConstants.me);
    final raw = res.data as Map<String, dynamic>;
    final memberJson = raw['member'] as Map<String, dynamic>?;
    return (
      user: AppUser.fromJson(raw['user'] as Map<String, dynamic>),
      member: memberJson != null ? Member.fromJson(memberJson) : null,
      raw: raw,
    );
  }

  Future<void> logout() => tokens.clear();

  String? extractError(DioException e) {
    final data = e.response?.data;
    if (data is Map && data['error'] is String) return data['error'] as String;
    return null;
  }
}
