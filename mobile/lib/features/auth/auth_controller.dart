import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/models/user.dart';
import '../../data/models/member.dart';
import '../../data/providers/providers.dart';
import '../../data/services/biometric_service.dart';
import '../../data/services/push_service.dart';
import '../../data/services/user_cache.dart';
import '../../shared/widgets/auth_image.dart';
import 'biometric_lock_controller.dart';

class AuthState {
  final bool loading;
  final AppUser? user;
  final Member? member;
  final String? error;
  final bool initialized;

  const AuthState({
    this.loading = false,
    this.user,
    this.member,
    this.error,
    this.initialized = false,
  });

  AuthState copyWith({
    bool? loading,
    AppUser? user,
    Member? member,
    String? error,
    bool? initialized,
    bool clearUser = false,
    bool clearError = false,
  }) {
    return AuthState(
      loading: loading ?? this.loading,
      user: clearUser ? null : (user ?? this.user),
      member: clearUser ? null : (member ?? this.member),
      error: clearError ? null : (error ?? this.error),
      initialized: initialized ?? this.initialized,
    );
  }
}

class AuthController extends StateNotifier<AuthState> {
  final Ref ref;
  AuthController(this.ref) : super(const AuthState());

  Future<void> bootstrap() async {
    final tokens = ref.read(tokenStorageProvider);
    final cache = ref.read(userCacheProvider);
    String? access;
    try {
      access = await tokens
          .getAccess()
          .timeout(const Duration(seconds: 5), onTimeout: () => null);
    } catch (_) {
      access = null;
    }
    if (access == null) {
      state = state.copyWith(initialized: true);
      return;
    }

    // Retry me() with backoff so a single network blip doesn't kick the user
    // back to the login screen. Tokens are KEPT on transient failure so the
    // background retry — and the next API call after the user touches the app —
    // can recover the session.
    const delays = [
      Duration(seconds: 2),
      Duration(seconds: 4),
      Duration(seconds: 8),
    ];
    for (var attempt = 0; attempt <= delays.length; attempt++) {
      try {
        final me = await ref
            .read(authRepositoryProvider)
            .me()
            .timeout(const Duration(seconds: 12));
        state = state.copyWith(
            user: me.user, member: me.member, initialized: true);
        // Snapshot the response so the app can boot offline next time.
        cache.save(me.raw);
        await ref.read(pushServiceProvider).setup(me.user.id);
        return;
      } catch (e) {
        final isUnauthorized = e is DioException
            ? e.response?.statusCode == 401
            : e.toString().contains('401');
        if (isUnauthorized) {
          // Permanent auth failure — tokens are bad, force re-login.
          await tokens.clear();
          await cache.clear();
          state = state.copyWith(initialized: true, clearUser: true);
          return;
        }
        // Transient — wait then retry (unless this was the last attempt).
        if (attempt < delays.length) {
          await Future.delayed(delays[attempt]);
        }
      }
    }

    // All retries failed with a network/server error (not 401). Fall back to
    // the cached /me response so the user stays logged in offline. A live
    // refresh will run automatically on the next API call once the network
    // comes back.
    final cached = await cache.load();
    if (cached != null) {
      state = state.copyWith(
        user: cached.user,
        member: cached.member,
        initialized: true,
      );
      // Best-effort push setup — silently ignore if it fails offline.
      ref.read(pushServiceProvider).setup(cached.user.id).catchError((_) {});
      return;
    }
    // No cache and we can't reach the server — give up and show login.
    state = state.copyWith(initialized: true);
  }

  Future<bool> login(String email, String password) async {
    state = state.copyWith(loading: true, clearError: true);
    try {
      await ref
          .read(authRepositoryProvider)
          .login(email, password)
          .timeout(const Duration(seconds: 20));
      final me = await ref
          .read(authRepositoryProvider)
          .me()
          .timeout(const Duration(seconds: 15));
      state = state.copyWith(loading: false, user: me.user, member: me.member);
      ref.read(userCacheProvider).save(me.raw);
      // Fresh password login → app is unlocked for this session.
      ref.read(biometricLockProvider.notifier).markUnlocked();
      // Don't block UI on push service - run in background
      ref.read(pushServiceProvider).setup(me.user.id);
      return true;
    } catch (e) {
      state = state.copyWith(loading: false, error: _extractError(e));
      return false;
    }
  }

  Future<bool> register(
    Map<String, dynamic> body, {
    required String idFrontPath,
    required String idBackPath,
    String? membershipCardPath,
    String? profilePhotoPath,
  }) async {
    state = state.copyWith(loading: true, clearError: true);
    try {
      final res = await ref.read(authRepositoryProvider).register(
            body,
            idFrontPath: idFrontPath,
            idBackPath: idBackPath,
            membershipCardPath: membershipCardPath,
            profilePhotoPath: profilePhotoPath,
          );
      state = state.copyWith(loading: false, user: res.user);
      await ref.read(pushServiceProvider).setup(res.user.id);
      return true;
    } catch (e) {
      state = state.copyWith(loading: false, error: _extractError(e));
      return false;
    }
  }

  Future<void> logout() async {
    final repo = ref.read(authRepositoryProvider);
    final biometricService = ref.read(biometricServiceProvider);
    final biometricEnabled = await biometricService.isEnabled();
    if (!biometricEnabled) {
      // Hard logout — drop tokens so the user is fully signed out.
      await repo.serverLogout();
      await repo.logout();
      await ref.read(userCacheProvider).clear();
      // Reset the "prompted" flag so the next user who logs in on this device
      // gets the Face ID offer dialog.
      await biometricService.reset();
    }
    // Else: keep refresh+access tokens locally so the user can sign back in
    // with Face ID. We still tear down push so they don't get notifications
    // until they re-authenticate.
    await ref.read(pushServiceProvider).teardown();
    invalidateAuthImageCache();
    ref.read(biometricLockProvider.notifier).reset();
    state = const AuthState(initialized: true);
  }

  /// Re-authenticates a previously logged-out user via biometric.
  /// Used by the "Login with Face ID" button on the login screen when the
  /// user has Face ID enabled.
  Future<bool> loginWithBiometric() async {
    try {
      final bio = ref.read(biometricServiceProvider);
      final ok = await bio.authenticate(reason: 'سجّل الدخول ببصمتك');
      if (!ok) return false;
      // Tokens are still in storage (logout didn't clear them).
      final me = await ref
          .read(authRepositoryProvider)
          .me()
          .timeout(const Duration(seconds: 15));
      state = state.copyWith(user: me.user, member: me.member);
      ref.read(userCacheProvider).save(me.raw);
      ref.read(biometricLockProvider.notifier).markUnlocked();
      ref.read(pushServiceProvider).setup(me.user.id);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Fully logs out and clears all stored tokens. Called when the user
  /// wants to sign in as a different account from the login screen.
  Future<void> hardLogout() async {
    final repo = ref.read(authRepositoryProvider);
    await repo.serverLogout();
    await repo.logout();
    await ref.read(userCacheProvider).clear();
    await ref.read(biometricServiceProvider).setEnabled(false);
    await ref.read(pushServiceProvider).teardown();
    invalidateAuthImageCache();
    ref.read(biometricLockProvider.notifier).reset();
    state = const AuthState(initialized: true);
  }

  /// Called by DioClient when refresh token fails permanently.
  /// Clears user state so router redirects to /login.
  void clearOnAuthFailure() {
    if (state.user != null) {
      state = const AuthState(initialized: true);
    }
  }

  Future<void> refreshMe() async {
    try {
      final wasApproved = state.user?.status == UserStatus.approved;
      final me = await ref.read(authRepositoryProvider).me();
      // When a pending account just got approved, the cached access token still
      // carries the old PENDING status → rotate it so approved-only routes
      // (directory, etc.) stop returning 403.
      if (!wasApproved && me.user.status == UserStatus.approved) {
        await ref.read(dioClientProvider).forceRefresh();
      }
      state = state.copyWith(user: me.user, member: me.member);
      ref.read(userCacheProvider).save(me.raw);
      await ref.read(pushServiceProvider).setup(me.user.id);
    } catch (_) {}
  }

  String _extractError(Object e) {
    if (e is DioException) {
      // Network / timeout errors first
      switch (e.type) {
        case DioExceptionType.connectionTimeout:
        case DioExceptionType.sendTimeout:
        case DioExceptionType.receiveTimeout:
          return 'الاتصال بطيء. تأكد من الإنترنت وحاول مرة أخرى';
        case DioExceptionType.connectionError:
          return 'تعذر الاتصال بالخادم. راجع الإنترنت';
        case DioExceptionType.badCertificate:
          return 'مشكلة في شهادة الأمان';
        case DioExceptionType.cancel:
          return 'تم إلغاء الطلب';
        default:
          break;
      }

      final status = e.response?.statusCode;
      final data = e.response?.data;
      String? code;
      String? reason;
      List<dynamic>? details;
      if (data is Map) {
        code = data['error']?.toString();
        reason = data['reason']?.toString();
        if (data['details'] is List) {
          details = data['details'] as List;
        }
      }

      // Specific known codes
      switch (code) {
        case 'invalid_credentials':
          return 'البريد الإلكتروني أو كلمة المرور غير صحيحة';
        case 'email_taken':
          return 'هذا البريد الإلكتروني مسجل بالفعل';
        case 'rejected':
          return reason != null && reason.isNotEmpty
              ? 'تم رفض طلبك: $reason'
              : 'تم رفض طلبك من إدارة النادي';
        case 'suspended':
          return 'الحساب معلق. تواصل مع إدارة النادي';
        case 'too_many_attempts':
          return 'محاولات كثيرة. انتظر قليلًا وحاول مرة أخرى';
        case 'invalid_password':
          return 'كلمة المرور غير صحيحة';
        case 'invalid_code':
          return 'الكود غير صحيح أو منتهي الصلاحية';
        case 'token_reused':
        case 'invalid_token':
          return 'انتهت صلاحية الجلسة. سجل دخول مرة أخرى';
        case 'last_super_admin':
          return 'لا يمكن حذف آخر مدير عام';
        case 'validation_error':
          return _formatValidationDetails(details);
      }

      // HTTP-status-based fallbacks (don't assume 401 = bad credentials)
      if (status == 401) return 'انتهت صلاحية الجلسة. سجل دخول مرة أخرى';
      if (status == 403) return 'غير مسموح بهذا الإجراء';
      if (status == 404) return 'البيانات غير موجودة';
      if (status == 409) return 'البيانات موجودة بالفعل';
      if (status == 413) return 'حجم الملف كبير جدًا';
      if (status == 429) return 'محاولات كثيرة. انتظر قليلًا وحاول مرة أخرى';
      if (status != null && status >= 500) {
        return 'مشكلة في الخادم. حاول بعد دقيقة';
      }
      if (status != null) {
        // Surface unknown codes with a distinct message
        if (code != null) return 'حدث خطأ: $code';
        return 'حدث خطأ ($status)';
      }
    }
    return 'حدث خطأ غير متوقع. حاول مرة أخرى';
  }

  String _formatValidationDetails(List<dynamic>? details) {
    if (details == null || details.isEmpty) return 'تأكد من البيانات المدخلة';

    // Specific server message codes → friendly Arabic (highest priority).
    const msgLabels = <String, String>{
      'password_min_8': 'كلمة المرور يجب أن تتكون من 8 أحرف على الأقل',
      'password_needs_letter': 'كلمة المرور يجب أن تحتوي على حرف',
      'password_needs_number': 'كلمة المرور يجب أن تحتوي على رقم',
      'full_name_must_be_4_words': 'الاسم يجب أن يكون رباعيًا (4 أسماء على الأقل)',
      'invalid_id': 'معرف غير صحيح',
    };

    // Per-field requirement, used when the server sends a generic message
    // (e.g. express-validator's default "Invalid value") so the user always
    // gets a clear Arabic explanation of what to fix.
    const fieldRequirement = <String, String>{
      'nationalId': 'الرقم القومي يجب أن يتكون من 14 رقمًا',
      'password': 'كلمة المرور يجب أن تتكون من 8 أحرف على الأقل وتحتوي على حرف ورقم',
      'fullNameAr': 'الاسم يجب أن يكون رباعيًا (4 أسماء على الأقل)',
      'fullNameEn': 'تأكد من اسم الشهرة',
      'judicialRank': 'الدرجة الوظيفية مطلوبة',
      'workPlace': 'جهة العمل مطلوبة',
      'accountingUnit': 'تأكد من جهة الانتداب',
      'mobile': 'رقم الهاتف غير صحيح',
      'secondaryMobile': 'رقم الهاتف الإضافي غير صحيح',
      'homePhone': 'رقم هاتف المنزل غير صحيح',
      'whatsapp': 'رقم الواتساب غير صحيح',
      'address': 'محل الإقامة مطلوب',
      'correspondenceAddress': 'عنوان المراسلات غير صحيح',
      'governorate': 'المحافظة مطلوبة',
      'email': 'البريد الإلكتروني غير صحيح',
      'newPassword': 'كلمة المرور الجديدة غير صحيحة',
      'code': 'الكود غير صحيح',
      'title': 'العنوان مطلوب',
      'body': 'النص مطلوب',
    };

    final issues = details.take(3).map((d) {
      if (d is! Map) return d.toString();
      final fieldKey = d['field']?.toString() ?? '';
      final msgKey = d['msg']?.toString() ?? '';
      // 1) Specific message code wins.
      if (msgLabels.containsKey(msgKey)) return '• ${msgLabels[msgKey]}';
      // 2) Fall back to the field-level requirement.
      if (fieldRequirement.containsKey(fieldKey)) {
        return '• ${fieldRequirement[fieldKey]}';
      }
      // 3) Last resort — keep it Arabic and generic.
      return '• تأكد من البيانات المدخلة';
    }).toSet().join('\n');

    return issues;
  }
}

final authControllerProvider =
    StateNotifierProvider<AuthController, AuthState>((ref) => AuthController(ref));
