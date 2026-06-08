import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:onesignal_flutter/onesignal_flutter.dart';

// TODO(maglesdawla): ضع OneSignal App ID الخاص بتطبيق مجلس الدولة هنا.
// لحد ما يتظبط، الـ push معطّل (initialize بيتخطّى لو القيمة فاضية).
const _oneSignalAppId = '';

class PushService {
  final Ref ref;
  PushService(this.ref);

  static void initialize() {
    if (_oneSignalAppId.isEmpty) return; // push not configured yet
    try {
      OneSignal.initialize(_oneSignalAppId);
    } catch (_) {
      // Never let push init block app start
    }
  }

  static Future<void> requestPermission() async {
    try {
      final granted = await OneSignal.Notifications.requestPermission(true);
      if (granted) {
        await OneSignal.User.pushSubscription.optIn();
      }
    } catch (_) {}
  }

  Future<void> setup(String userId) async {
    try {
      await OneSignal.login(userId);
      await OneSignal.User.pushSubscription.optIn();
    } catch (_) {}
  }

  Future<void> teardown() async {
    try {
      await OneSignal.logout();
    } catch (_) {}
  }
}

final pushServiceProvider = Provider<PushService>((ref) => PushService(ref));
