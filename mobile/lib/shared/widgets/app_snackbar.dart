import 'package:flutter/material.dart';

enum _SnackType { success, error, info, warning }

class AppSnackbar {
  static void success(BuildContext context, String message) =>
      _show(context, message, _SnackType.success);

  static void error(BuildContext context, String message) =>
      _show(context, message, _SnackType.error);

  static void info(BuildContext context, String message) =>
      _show(context, message, _SnackType.info);

  static void warning(BuildContext context, String message) =>
      _show(context, message, _SnackType.warning);

  static void _show(BuildContext context, String message, _SnackType type) {
    final cfg = _config(type);
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.all(12),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        backgroundColor: cfg.bg,
        elevation: 6,
        duration: const Duration(seconds: 3),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        content: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.2),
                shape: BoxShape.circle,
              ),
              child: Icon(cfg.icon, color: Colors.white, size: 18),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  height: 1.4,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static _SnackConfig _config(_SnackType t) {
    switch (t) {
      case _SnackType.success:
        return const _SnackConfig(Color(0xFF16A34A), Icons.check_circle_outline);
      case _SnackType.error:
        return const _SnackConfig(Color(0xFFDC2626), Icons.error_outline);
      case _SnackType.warning:
        return const _SnackConfig(Color(0xFFEA580C), Icons.warning_amber_outlined);
      case _SnackType.info:
        return const _SnackConfig(Color(0xFF2563EB), Icons.info_outline);
    }
  }
}

class _SnackConfig {
  final Color bg;
  final IconData icon;
  const _SnackConfig(this.bg, this.icon);
}
