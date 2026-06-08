import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../constants/api_constants.dart';

/// Token storage with shared_preferences as the primary (reliable) backend
/// and flutter_secure_storage as a defensive fallback. Some Android devices
/// (notably Samsung Knox) make secure storage hang for many seconds, so we
/// avoid it on the hot path while still keeping it as a secondary cache.
class TokenStorage {
  static const _accessKey = 'access_token';
  static const _refreshKey = 'refresh_token';
  final _secure = const FlutterSecureStorage();

  Future<String?> getAccess() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(_accessKey);
    } catch (_) {
      try {
        return await _secure.read(key: _accessKey);
      } catch (_) {
        return null;
      }
    }
  }

  Future<String?> getRefresh() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(_refreshKey);
    } catch (_) {
      try {
        return await _secure.read(key: _refreshKey);
      } catch (_) {
        return null;
      }
    }
  }

  Future<void> save(String access, String refresh) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_accessKey, access);
      await prefs.setString(_refreshKey, refresh);
    } catch (_) {}
  }

  Future<void> saveAccess(String access) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_accessKey, access);
    } catch (_) {}
  }

  Future<void> saveBoth(String access, String refresh) => save(access, refresh);

  Future<void> clear() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_accessKey);
      await prefs.remove(_refreshKey);
    } catch (_) {}
    try {
      await _secure.delete(key: _accessKey);
      await _secure.delete(key: _refreshKey);
    } catch (_) {}
  }
}

/// Notified when refresh fails permanently and user must re-login.
typedef OnAuthFailed = void Function();

class DioClient {
  final TokenStorage tokens;
  late final Dio dio;
  OnAuthFailed? onAuthFailed;

  // Single in-flight refresh to prevent race conditions
  Future<String?>? _refreshFuture;

  DioClient(this.tokens) {
    dio = Dio(
      BaseOptions(
        baseUrl: '${ApiConstants.baseUrl}${ApiConstants.apiPath}',
        connectTimeout: const Duration(seconds: 15),
        receiveTimeout: const Duration(seconds: 30),
        sendTimeout: const Duration(seconds: 30),
        headers: {'Accept': 'application/json'},
      ),
    );

    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          final token = await tokens.getAccess();
          if (token != null && token.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          handler.next(options);
        },
        onError: (err, handler) async {
          final isAuthEndpoint =
              err.requestOptions.path == ApiConstants.refresh ||
                  err.requestOptions.path == ApiConstants.login;
          if (err.response?.statusCode != 401 || isAuthEndpoint) {
            return handler.next(err);
          }

          // Don't retry FormData/multipart - the body stream is consumed
          if (err.requestOptions.data is FormData) {
            return handler.next(err);
          }

          String? newAccess;
          try {
            newAccess = await _refreshIfNeeded();
          } on _TransientRefreshError {
            // Network blip on refresh — propagate original 401 but DO NOT
            // clear auth state. The next request can retry refresh again.
            return handler.next(err);
          }
          if (newAccess == null) {
            // Permanent failure (no refresh token, or refresh returned 401).
            // Tokens already cleared in _doRefresh.
            onAuthFailed?.call();
            return handler.next(err);
          }

          // Retry original request with new token
          try {
            final retry = err.requestOptions;
            retry.headers['Authorization'] = 'Bearer $newAccess';
            final response = await dio.fetch(retry);
            return handler.resolve(response);
          } catch (e) {
            return handler.next(err);
          }
        },
      ),
    );
  }

  /// Forces an access-token rotation (re-reads the user's current status on
  /// the server). Used right after a pending account is approved, so the new
  /// token carries the APPROVED status. Returns true on success.
  Future<bool> forceRefresh() async {
    try {
      final newAccess = await _refreshIfNeeded();
      return newAccess != null;
    } catch (_) {
      return false;
    }
  }

  /// Returns new access token, or null if refresh failed.
  /// Coalesces concurrent calls into a single in-flight refresh.
  Future<String?> _refreshIfNeeded() {
    return _refreshFuture ??= _doRefresh().whenComplete(() {
      _refreshFuture = null;
    });
  }

  Future<String?> _doRefresh() async {
    final refresh = await tokens.getRefresh();
    if (refresh == null || refresh.isEmpty) {
      // No way to refresh — clear access too so next launch goes to login.
      await tokens.clear();
      return null;
    }
    try {
      final freshDio = Dio(
        BaseOptions(
          connectTimeout: const Duration(seconds: 15),
          receiveTimeout: const Duration(seconds: 15),
        ),
      );
      final res = await freshDio.post(
        '${ApiConstants.baseUrl}${ApiConstants.apiPath}${ApiConstants.refresh}',
        data: {'refreshToken': refresh},
      );
      final newAccess = res.data['accessToken'] as String;
      final newRefresh = res.data['refreshToken'] as String?;
      if (newRefresh != null) {
        await tokens.saveBoth(newAccess, newRefresh);
      } else {
        await tokens.saveAccess(newAccess);
      }
      return newAccess;
    } on DioException catch (e) {
      // Server replied with 401/403 → refresh token is actually invalid.
      // Clear tokens so user has to re-login.
      final status = e.response?.statusCode;
      if (status == 401 || status == 403) {
        await tokens.clear();
        return null;
      }
      // Anything else (timeout, 5xx, no internet) → transient.
      // KEEP tokens so the next attempt can retry refresh.
      throw _TransientRefreshError();
    } catch (_) {
      // Unknown error — treat as transient (safer than logging user out).
      throw _TransientRefreshError();
    }
  }
}

class _TransientRefreshError implements Exception {}
