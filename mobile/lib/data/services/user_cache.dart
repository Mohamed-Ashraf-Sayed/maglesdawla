import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/member.dart';
import '../models/user.dart';

/// Caches the most recent `/me` response on-device so the app can boot
/// even when there's no internet — the user lands on the home screen with
/// their cached profile instead of being kicked back to /login.
class UserCacheService {
  static const _key = 'cached_me_response_v1';

  Future<void> save(Map<String, dynamic> raw) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, jsonEncode(raw));
    } catch (_) {}
  }

  Future<({AppUser user, Member? member})?> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key);
      if (raw == null || raw.isEmpty) return null;
      final json = jsonDecode(raw) as Map<String, dynamic>;
      final userJson = json['user'] as Map<String, dynamic>?;
      if (userJson == null) return null;
      final memberJson = json['member'] as Map<String, dynamic>?;
      return (
        user: AppUser.fromJson(userJson),
        member: memberJson != null ? Member.fromJson(memberJson) : null,
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> clear() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_key);
    } catch (_) {}
  }
}

final userCacheProvider = Provider<UserCacheService>((_) => UserCacheService());
