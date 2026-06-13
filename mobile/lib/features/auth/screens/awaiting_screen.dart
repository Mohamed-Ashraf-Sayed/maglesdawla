import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/models/user.dart';
import '../auth_controller.dart';
import 'email_verification_screen.dart';

class AwaitingApprovalScreen extends ConsumerStatefulWidget {
  const AwaitingApprovalScreen({super.key});

  @override
  ConsumerState<AwaitingApprovalScreen> createState() => _AwaitingApprovalScreenState();
}

class _AwaitingApprovalScreenState extends ConsumerState<AwaitingApprovalScreen>
    with TickerProviderStateMixin {
  late final AnimationController _pulseCtrl;
  Timer? _pollTimer;
  bool _refreshing = false;

  @override
  void initState() {
    super.initState();
    _pulseCtrl = AnimationController(
      duration: const Duration(milliseconds: 1600),
      vsync: this,
    )..repeat(reverse: true);
    // Auto-check status: approval logs the user straight in (router redirect),
    // rejection flips this screen to the rejected view — no manual tap needed.
    _pollTimer = Timer.periodic(const Duration(seconds: 10), (_) {
      ref.read(authControllerProvider.notifier).refreshMe();
    });
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _pulseCtrl.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    if (_refreshing) return;
    setState(() => _refreshing = true);
    await ref.read(authControllerProvider.notifier).refreshMe();
    if (mounted) setState(() => _refreshing = false);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(authControllerProvider);
    final isRejected = state.user?.status == UserStatus.rejected;
    if (isRejected) return _buildRejected(context, state);
    return Scaffold(
      backgroundColor: AppColors.surface,
      body: SingleChildScrollView(
        child: Column(
          children: [
            // --- Navy hero with the club logo + status pill ---
            Container(
              width: double.infinity,
              padding: EdgeInsets.fromLTRB(
                24,
                MediaQuery.of(context).padding.top + 36,
                24,
                36,
              ),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                  colors: [AppColors.primary, AppColors.primaryDark],
                ),
                borderRadius: BorderRadius.vertical(
                  bottom: Radius.circular(28),
                ),
              ),
              child: Column(
                children: [
                  // Logo in a soft white disc with a subtle pulsing ring.
                  AnimatedBuilder(
                    animation: _pulseCtrl,
                    builder: (_, child) {
                      final t = _pulseCtrl.value;
                      return Container(
                        padding: const EdgeInsets.all(5),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: AppColors.accent
                                .withValues(alpha: 0.25 + 0.35 * t),
                            width: 2,
                          ),
                        ),
                        child: child,
                      );
                    },
                    child: Container(
                      width: 96,
                      height: 96,
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                      ),
                      padding: const EdgeInsets.all(10),
                      child: Image.asset(
                        'assets/images/logo.png',
                        fit: BoxFit.contain,
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  const Text(
                    'طلبك قيد المراجعة',
                    style: TextStyle(
                      fontSize: 21,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'إدارة النادي تراجع طلبك الآن\nستصلك رسالة بمجرد الموافقة',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.82),
                      height: 1.6,
                      fontSize: 13,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),
                  // Animated "under review" pill.
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                    decoration: BoxDecoration(
                      color: AppColors.accent.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: AppColors.accent.withValues(alpha: 0.5),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AnimatedBuilder(
                          animation: _pulseCtrl,
                          builder: (_, __) => Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: AppColors.accent.withValues(
                                  alpha: 0.5 + 0.5 * _pulseCtrl.value),
                              shape: BoxShape.circle,
                            ),
                          ),
                        ),
                        const SizedBox(width: 7),
                        const Text(
                          'قيد المراجعة',
                          style: TextStyle(
                            color: Color(0xFFE8CF8F),
                            fontWeight: FontWeight.w800,
                            fontSize: 12.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
              child: Column(
                children: [
                  // Account identifier card (national ID or email)
                  if (state.user != null)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(9),
                            decoration: BoxDecoration(
                              color: AppColors.primary.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(11),
                            ),
                            child: Icon(
                              state.user!.hasRealEmail
                                  ? Icons.email_outlined
                                  : Icons.badge_outlined,
                              color: AppColors.primary,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  state.user!.hasRealEmail
                                      ? 'البريد الإلكتروني'
                                      : 'الرقم القومي',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  state.user!.hasRealEmail
                                      ? state.user!.email
                                      : (state.user!.nationalId ?? ''),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 15,
                                  ),
                                  textDirection: TextDirection.ltr,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),

                // Email verification CTA (only if user registered with real email)
                if (state.user != null &&
                    state.user!.hasRealEmail &&
                    !state.user!.emailVerified) ...[
                  const SizedBox(height: 12),
                  InkWell(
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const EmailVerificationScreen(),
                      ),
                    ),
                    borderRadius: BorderRadius.circular(14),
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.warning.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: AppColors.warning.withValues(alpha: 0.4),
                        ),
                      ),
                      child: const Row(
                        children: [
                          Icon(Icons.mark_email_unread_outlined,
                              color: AppColors.warning, size: 22),
                          SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'تأكد من بريدك الإلكتروني',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 13,
                                  ),
                                ),
                                SizedBox(height: 2),
                                Text(
                                  'أرسلنا إليك كود تأكيد، اضغط هنا لإدخاله',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Icon(Icons.chevron_left,
                              color: AppColors.warning),
                        ],
                      ),
                    ),
                  ),
                ],

                const SizedBox(height: 14),

                // Status timeline
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    children: [
                      const _StatusStep(
                        icon: Icons.check,
                        label: 'تم استلام الطلب',
                        subtitle: 'بياناتك مسجلة',
                        isDone: true,
                        isLast: false,
                      ),
                      _StatusStep(
                        icon: Icons.hourglass_top,
                        label: 'مراجعة من الإدارة',
                        subtitle: 'جاري الفحص الآن',
                        isDone: false,
                        isCurrent: true,
                        pulseController: _pulseCtrl,
                        isLast: false,
                      ),
                      const _StatusStep(
                        icon: Icons.notifications_active_outlined,
                        label: 'إخطار بالنتيجة',
                        subtitle: 'ستصلك رسالة',
                        isDone: false,
                        isLast: true,
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 20),

                // Refresh button
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    icon: _refreshing
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.refresh, size: 20),
                    label: Text(_refreshing ? 'جاري التحقق...' : 'تحديث الحالة'),
                    onPressed: _refreshing ? null : _refresh,
                  ),
                ),
                const SizedBox(height: 4),
                TextButton(
                  onPressed: () async {
                    await ref.read(authControllerProvider.notifier).logout();
                    if (context.mounted) context.go('/login');
                  },
                  child: const Text(
                    'تسجيل خروج',
                    style: TextStyle(color: AppColors.danger),
                  ),
                ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Rejection view — shown when the admin declines the membership request.
  Widget _buildRejected(BuildContext context, AuthState state) {
    final reason = state.user?.rejectionReason;
    return Scaffold(
      backgroundColor: AppColors.surface,
      body: SingleChildScrollView(
        child: Column(
          children: [
            Container(
              width: double.infinity,
              padding: EdgeInsets.fromLTRB(
                24,
                MediaQuery.of(context).padding.top + 40,
                24,
                40,
              ),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                  colors: [Color(0xFFC0392B), Color(0xFF922B21)],
                ),
                borderRadius: BorderRadius.vertical(
                  bottom: Radius.circular(28),
                ),
              ),
              child: Column(
                children: [
                  Container(
                    width: 92,
                    height: 92,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.15),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.cancel_outlined,
                        color: Colors.white, size: 50),
                  ),
                  const SizedBox(height: 18),
                  const Text(
                    'لم يتم قبول طلبك',
                    style: TextStyle(
                      fontSize: 21,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'للأسف لم توافق إدارة النادي على طلب عضويتك',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.85),
                      height: 1.6,
                      fontSize: 13,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
              child: Column(
                children: [
                  if (reason != null && reason.isNotEmpty)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Row(
                            children: [
                              Icon(Icons.info_outline,
                                  size: 18, color: AppColors.danger),
                              SizedBox(width: 6),
                              Text(
                                'سبب الرفض',
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            reason,
                            style: const TextStyle(
                              fontSize: 13.5,
                              height: 1.6,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.04),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: AppColors.primary.withValues(alpha: 0.15),
                      ),
                    ),
                    child: const Row(
                      children: [
                        Icon(Icons.support_agent_outlined,
                            size: 20, color: AppColors.primary),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'إن كان لديك استفسار، تواصل مع إدارة النادي لمراجعة طلبك',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: AppColors.textSecondary,
                              height: 1.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () async {
                        await ref
                            .read(authControllerProvider.notifier)
                            .logout();
                        if (context.mounted) context.go('/login');
                      },
                      child: const Text('الرجوع لتسجيل الدخول'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}


class _StatusStep extends StatelessWidget {
  final IconData icon;
  final String label;
  final String subtitle;
  final bool isDone;
  final bool isCurrent;
  final bool isLast;
  final AnimationController? pulseController;

  const _StatusStep({
    required this.icon,
    required this.label,
    required this.subtitle,
    required this.isDone,
    this.isCurrent = false,
    required this.isLast,
    this.pulseController,
  });

  @override
  Widget build(BuildContext context) {
    final activeColor =
        isDone ? AppColors.success : (isCurrent ? AppColors.primary : AppColors.textSecondary);

    Widget circle = Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        color: activeColor.withValues(alpha: 0.12),
        shape: BoxShape.circle,
        border: Border.all(color: activeColor.withValues(alpha: 0.4), width: 1.5),
      ),
      child: Icon(icon, color: activeColor, size: 18),
    );

    if (isCurrent && pulseController != null) {
      circle = AnimatedBuilder(
        animation: pulseController!,
        builder: (_, child) {
          final scale = 1.0 + (pulseController!.value * 0.1);
          return Transform.scale(scale: scale, child: child);
        },
        child: circle,
      );
    }

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Column(
            children: [
              circle,
              if (!isLast)
                Expanded(
                  child: Container(
                    width: 2,
                    color: AppColors.border,
                    margin: const EdgeInsets.symmetric(vertical: 4),
                  ),
                ),
            ],
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: isLast ? 0 : 18, top: 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: isDone || isCurrent ? AppColors.textPrimary : AppColors.textSecondary,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
