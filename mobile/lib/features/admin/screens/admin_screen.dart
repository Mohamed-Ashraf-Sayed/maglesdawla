import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_theme.dart';
import '../../../data/providers/providers.dart';
import '../../../data/repositories/admin_repository.dart';
import '../../../shared/widgets/app_snackbar.dart';
// ignore: unused_import
import '../../../shared/widgets/auth_image.dart' show AuthImage;

final pendingProvider = FutureProvider.autoDispose<List<PendingRequest>>((ref) {
  return ref.read(adminRepositoryProvider).pending();
});

class AdminScreen extends ConsumerWidget {
  const AdminScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(pendingProvider);
    final pendingCount =
        async.maybeWhen(data: (l) => l.length, orElse: () => 0);

    return Scaffold(
      appBar: AppBar(
        title: const Text('لوحة الإدارة'),
        actions: [
          IconButton(
            icon: const Icon(Icons.campaign_outlined),
            tooltip: 'إشعار جماعي',
            onPressed: () => _showBroadcast(context, ref),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async => ref.refresh(pendingProvider),
        child: ListView(
          padding: const EdgeInsets.all(12),
          children: [
            _AdminHeader(pendingCount: pendingCount),
            const SizedBox(height: 16),
            const _SectionTitle(title: 'الإجراءات السريعة'),
            const SizedBox(height: 8),
            _ActionsGrid(
              onApprovals: null, // current screen
              pendingCount: pendingCount,
              resetCount: ref.watch(resetRequestsCountProvider).maybeWhen(
                    data: (c) => c,
                    orElse: () => 0,
                  ),
              onStats: () => context.push('/admin/stats'),
              onSuggestions: () => context.push('/suggestions'),
              onAddEvent: () => context.push('/events/new'),
              onAddContract: () => context.push('/contracts/new'),
              onSuspended: () => context.push('/admin/suspended'),
              onLogs: () => context.push('/admin/logs'),
              onResetRequests: () => context.push('/admin/reset-requests'),
            ),
            const SizedBox(height: 20),
            const _SectionTitle(title: 'طلبات تنتظر الموافقة'),
            const SizedBox(height: 8),
            _PendingList(async: async, ref: ref),
          ],
        ),
      ),
    );
  }

  Future<void> _showBroadcast(BuildContext ctx, WidgetRef ref) async {
    final result = await showDialog<({String title, String body})?>(
      context: ctx,
      builder: (c) => const _BroadcastDialog(),
    );
    if (result == null) return;
    await ref.read(adminRepositoryProvider).broadcast(
          title: result.title,
          body: result.body,
        );
    if (ctx.mounted) {
      AppSnackbar.success(ctx, 'تم إرسال الإشعار لجميع الأعضاء');
    }
  }
}

// --- Header card ---

class _AdminHeader extends StatelessWidget {
  final int pendingCount;
  const _AdminHeader({required this.pendingCount});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [AppColors.primary, AppColors.primaryDark],
        ),
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.28),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Stack(
        children: [
          // Subtle decorative circles for depth.
          Positioned(
            top: -28,
            left: -20,
            child: Container(
              width: 110,
              height: 110,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.05),
              ),
            ),
          ),
          Positioned(
            bottom: -36,
            left: 40,
            child: Container(
              width: 90,
              height: 90,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.accent.withValues(alpha: 0.08),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(18),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.12),
                    ),
                  ),
                  child: const Icon(
                    Icons.admin_panel_settings_outlined,
                    color: Colors.white,
                    size: 28,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'لوحة الإدارة',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 6),
                      if (pendingCount > 0)
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: AppColors.accent.withValues(alpha: 0.22),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: AppColors.accent.withValues(alpha: 0.5),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.notifications_active,
                                  size: 13, color: AppColors.primary),
                              const SizedBox(width: 5),
                              Text(
                                '$pendingCount ${pendingCount == 1 ? "طلب" : "طلبات"} في الانتظار',
                                style: const TextStyle(
                                  color: AppColors.primary,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        )
                      else
                        Text(
                          'لا توجد طلبات معلقة',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.8),
                            fontSize: 12.5,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String title;
  const _SectionTitle({required this.title});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Row(
        children: [
          Container(
            width: 4,
            height: 16,
            decoration: BoxDecoration(
              color: AppColors.accent,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            title,
            style: const TextStyle(
              fontWeight: FontWeight.w900,
              fontSize: 15,
            ),
          ),
        ],
      ),
    );
  }
}

// --- Quick actions grid ---

class _ActionsGrid extends StatelessWidget {
  final VoidCallback? onApprovals;
  final int pendingCount;
  final int resetCount;
  final VoidCallback onStats;
  final VoidCallback onSuggestions;
  final VoidCallback onAddEvent;
  final VoidCallback onAddContract;
  final VoidCallback onSuspended;
  final VoidCallback onLogs;
  final VoidCallback onResetRequests;

  const _ActionsGrid({
    required this.onApprovals,
    required this.pendingCount,
    required this.resetCount,
    required this.onStats,
    required this.onSuggestions,
    required this.onAddEvent,
    required this.onAddContract,
    required this.onSuspended,
    required this.onLogs,
    required this.onResetRequests,
  });

  @override
  Widget build(BuildContext context) {
    return GridView.count(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisCount: 3,
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
      childAspectRatio: 0.92,
      children: [
        _ActionTile(
          icon: Icons.event_outlined,
          label: 'إضافة خبر / مناسبة',
          color: AppColors.primary,
          onTap: onAddEvent,
        ),
        _ActionTile(
          icon: Icons.upload_file_outlined,
          label: 'رفع تعاقد',
          color: const Color(0xFF2563EB),
          onTap: onAddContract,
        ),
        _ActionTile(
          icon: Icons.bar_chart_outlined,
          label: 'الإحصائيات',
          color: const Color(0xFF7C3AED),
          onTap: onStats,
        ),
        _ActionTile(
          icon: Icons.feedback_outlined,
          label: 'الاقتراحات',
          color: AppColors.accent,
          onTap: onSuggestions,
        ),
        _ActionTile(
          icon: Icons.lock_reset,
          label: 'استعادة كلمات المرور',
          color: const Color(0xFF0EA5A4),
          onTap: onResetRequests,
          badgeCount: resetCount,
        ),
        _ActionTile(
          icon: Icons.block_outlined,
          label: 'الحسابات المعلقة',
          color: AppColors.warning,
          onTap: onSuspended,
        ),
        _ActionTile(
          icon: Icons.history,
          label: 'سجل النشاط',
          color: AppColors.textSecondary,
          onTap: onLogs,
        ),
      ],
    );
  }
}

class _ActionTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;
  final int badgeCount;

  const _ActionTile({
    required this.icon,
    required this.label,
    required this.onTap,
    this.color = AppColors.primary,
    this.badgeCount = 0,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        splashColor: color.withValues(alpha: 0.10),
        highlightColor: color.withValues(alpha: 0.05),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.04),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          padding: const EdgeInsets.all(12),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          color.withValues(alpha: 0.18),
                          color.withValues(alpha: 0.08),
                        ],
                      ),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(icon, color: color, size: 23),
                  ),
                  if (badgeCount > 0)
                    Positioned(
                      top: -6,
                      right: -6,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 5, vertical: 1),
                        constraints:
                            const BoxConstraints(minWidth: 18, minHeight: 18),
                        decoration: BoxDecoration(
                          color: const Color(0xFFE53935),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: Colors.white, width: 1.5),
                        ),
                        child: Text(
                          badgeCount > 99 ? '99+' : '$badgeCount',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w900,
                            height: 1.1,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                label,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                  height: 1.2,
                ),
                textAlign: TextAlign.center,
                maxLines: 2,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// --- Pending requests list ---

class _PendingList extends StatelessWidget {
  final AsyncValue<List<PendingRequest>> async;
  final WidgetRef ref;
  const _PendingList({required this.async, required this.ref});

  @override
  Widget build(BuildContext context) {
    return async.when(
      loading: () => const Padding(
        padding: EdgeInsets.all(24),
        child: Center(child: CircularProgressIndicator()),
      ),
      error: (e, _) => const Padding(
        padding: EdgeInsets.all(24),
        child: Center(child: Text('تعذر التحميل')),
      ),
      data: (items) {
        if (items.isEmpty) {
          return Container(
            padding: const EdgeInsets.all(24),
            margin: const EdgeInsets.only(top: 8),
            decoration: BoxDecoration(
              color: AppColors.success.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(14),
              border:
                  Border.all(color: AppColors.success.withValues(alpha: 0.25)),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.success.withValues(alpha: 0.15),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.check_circle_outline,
                      color: AppColors.success),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text(
                    'لا توجد طلبات معلقة',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
          );
        }
        return Column(
          children: items
              .map((r) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _PendingCard(request: r, ref: ref),
                  ))
              .toList(),
        );
      },
    );
  }
}

class _PendingCard extends StatelessWidget {
  final PendingRequest request;
  final WidgetRef ref;
  const _PendingCard({required this.request, required this.ref});

  Widget _initialAvatar(String initial) {
    return Container(
      color: AppColors.primary.withValues(alpha: 0.12),
      alignment: Alignment.center,
      child: Text(
        initial,
        style: const TextStyle(
          color: AppColors.primary,
          fontWeight: FontWeight.w900,
          fontSize: 18,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final initial = request.fullNameAr.trim().isNotEmpty
        ? request.fullNameAr.trim()[0]
        : '؟';
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header: avatar + name + a gold "new request" strip.
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 0),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(2.5),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: AppColors.primary.withValues(alpha: 0.25),
                      width: 2,
                    ),
                  ),
                  child: ClipOval(
                    child: SizedBox(
                      width: 46,
                      height: 46,
                      child: request.photoUrl != null &&
                              request.photoUrl!.isNotEmpty
                          ? AuthImage(
                              url: request.photoUrl!,
                              fit: BoxFit.cover,
                              errorWidget: _initialAvatar(initial),
                            )
                          : _initialAvatar(initial),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        request.fullNameAr,
                        style: const TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 15,
                          height: 1.3,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 3),
                      Text(
                        request.judicialRank,
                        style: const TextStyle(
                          color: AppColors.primary,
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        request.currentCourt,
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 12,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.accent.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.schedule,
                          size: 11, color: Color(0xFF8B6914)),
                      const SizedBox(width: 3),
                      Text(
                        DateFormat('dd/MM').format(request.createdAt),
                        style: const TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF8B6914),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          // National ID / email row with a copy affordance.
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Container(
              padding: const EdgeInsets.fromLTRB(12, 8, 6, 8),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.border),
              ),
              child: Row(
                children: [
                  Icon(
                    request.hasRealEmail
                        ? Icons.email_outlined
                        : Icons.badge_outlined,
                    size: 16,
                    color: AppColors.primary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      request.displayIdentifier,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  InkWell(
                    onTap: () async {
                      await Clipboard.setData(
                          ClipboardData(text: request.displayIdentifier));
                      if (context.mounted) {
                        AppSnackbar.success(context, 'تم النسخ');
                      }
                    },
                    borderRadius: BorderRadius.circular(8),
                    child: const Padding(
                      padding: EdgeInsets.all(6),
                      child: Icon(Icons.copy_outlined,
                          size: 16, color: AppColors.textSecondary),
                    ),
                  ),
                ],
              ),
            ),
          ),
          // ID card images preview
          if (request.idFrontUrl != null || request.idBackUrl != null) ...[
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: _IdImagesRow(request: request),
            ),
          ],
          const SizedBox(height: 12),
          // Secondary actions (view / edit)
          if (request.memberId != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                children: [
                  Expanded(
                    child: _SecondaryBtn(
                      icon: Icons.visibility_outlined,
                      label: 'عرض البيانات',
                      onTap: () => context.push('/member/${request.memberId}'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _SecondaryBtn(
                      icon: Icons.edit_outlined,
                      label: 'تعديل',
                      onTap: () => context
                          .push('/admin/members/${request.memberId}/edit'),
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 12),
          // Primary actions — approve / reject as a footer bar.
          Row(
            children: [
              Expanded(
                child: InkWell(
                  onTap: () => _reject(context),
                  child: Container(
                    height: 50,
                    color: AppColors.danger.withValues(alpha: 0.06),
                    alignment: Alignment.center,
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.close, size: 18, color: AppColors.danger),
                        SizedBox(width: 6),
                        Text('رفض',
                            style: TextStyle(
                              color: AppColors.danger,
                              fontWeight: FontWeight.w800,
                              fontSize: 14,
                            )),
                      ],
                    ),
                  ),
                ),
              ),
              Expanded(
                child: InkWell(
                  onTap: () async {
                    await ref
                        .read(adminRepositoryProvider)
                        .approve(request.userId);
                    ref.invalidate(pendingProvider);
                  },
                  child: Container(
                    height: 50,
                    color: AppColors.success,
                    alignment: Alignment.center,
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.check, size: 18, color: Colors.white),
                        SizedBox(width: 6),
                        Text('موافقة',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 14,
                            )),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _reject(BuildContext context) async {
    final result = await showDialog<String?>(
      context: context,
      builder: (c) => const _RejectDialog(),
    );
    if (result != null) {
      await ref.read(adminRepositoryProvider).reject(request.userId, result);
      ref.invalidate(pendingProvider);
    }
  }
}

class _SecondaryBtn extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const _SecondaryBtn({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.primary.withValues(alpha: 0.06),
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          height: 40,
          alignment: Alignment.center,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 17, color: AppColors.primary),
              const SizedBox(width: 6),
              Text(
                label,
                style: const TextStyle(
                  color: AppColors.primary,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _IdImagesRow extends StatelessWidget {
  final PendingRequest request;
  const _IdImagesRow({required this.request});

  @override
  Widget build(BuildContext context) {
    final cards = <(String, String)>[
      if (request.idFrontUrl != null) ('وجه البطاقة', request.idFrontUrl!),
      if (request.idBackUrl != null) ('ظهر البطاقة', request.idBackUrl!),
      if (request.membershipCardUrl != null) ('بطاقة العضوية', request.membershipCardUrl!),
    ];
    if (cards.isEmpty) return const SizedBox.shrink();
    return Row(
      children: cards
          .asMap()
          .entries
          .map((e) => Expanded(
                child: Padding(
                  padding: EdgeInsets.only(
                    left: e.key < cards.length - 1 ? 6 : 0,
                  ),
                  child: _IdImageThumb(label: e.value.$1, url: e.value.$2),
                ),
              ))
          .toList(),
    );
  }
}

class _IdImageThumb extends StatelessWidget {
  final String label;
  final String url;
  const _IdImageThumb({required this.label, required this.url});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () {
        showDialog(
          context: context,
          builder: (_) => Dialog(
            backgroundColor: Colors.black,
            insetPadding: const EdgeInsets.all(8),
            child: Stack(
              children: [
                InteractiveViewer(child: AuthImage(url: url, fit: BoxFit.contain)),
                Positioned(
                  top: 8,
                  right: 8,
                  child: IconButton(
                    icon: const Icon(Icons.close, color: Colors.white),
                    onPressed: () => Navigator.pop(context),
                  ),
                ),
              ],
            ),
          ),
        );
      },
      borderRadius: BorderRadius.circular(8),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: SizedBox(
          height: 70,
          child: Stack(
            fit: StackFit.expand,
            children: [
              AuthImage(url: url, fit: BoxFit.cover),
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Colors.transparent, Colors.black.withValues(alpha: 0.6)],
                  ),
                ),
              ),
              Positioned(
                left: 4,
                right: 4,
                bottom: 3,
                child: Text(
                  label,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RejectDialog extends StatefulWidget {
  const _RejectDialog();
  @override
  State<_RejectDialog> createState() => _RejectDialogState();
}

class _RejectDialogState extends State<_RejectDialog> {
  final _reason = TextEditingController();
  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('سبب الرفض'),
      content: TextField(
        controller: _reason,
        maxLines: 3,
        decoration: const InputDecoration(hintText: 'اكتب السبب (اختياري)'),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('إلغاء'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, _reason.text.trim()),
          child: const Text('رفض', style: TextStyle(color: AppColors.danger)),
        ),
      ],
    );
  }
}

class _BroadcastDialog extends StatefulWidget {
  const _BroadcastDialog();
  @override
  State<_BroadcastDialog> createState() => _BroadcastDialogState();
}

class _BroadcastDialogState extends State<_BroadcastDialog> {
  final _title = TextEditingController();
  final _body = TextEditingController();

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('إشعار جماعي'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _title,
            decoration: const InputDecoration(labelText: 'العنوان'),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _body,
            maxLines: 3,
            decoration: const InputDecoration(labelText: 'النص'),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('إلغاء'),
        ),
        TextButton(
          onPressed: () {
            final t = _title.text.trim();
            final b = _body.text.trim();
            if (t.isEmpty || b.isEmpty) return;
            Navigator.pop(context, (title: t, body: b));
          },
          child: const Text('إرسال'),
        ),
      ],
    );
  }
}
