import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/providers/providers.dart';
import '../../../data/repositories/admin_repository.dart';
import '../../../shared/widgets/app_snackbar.dart';

final resetRequestsProvider =
    FutureProvider.autoDispose<List<ResetRequest>>((ref) {
  return ref.read(adminRepositoryProvider).resetRequests();
});

class ResetRequestsScreen extends ConsumerWidget {
  const ResetRequestsScreen({super.key});

  Future<void> _approve(
      BuildContext context, WidgetRef ref, ResetRequest r) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('الموافقة على الاستعادة'),
        content: Text(
          'هل تأكدت من هوية "${r.name ?? 'العضو'}"؟ بعد الموافقة سيتمكن من تعيين كلمة مرور جديدة خلال ساعة.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('إلغاء'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.success),
            child: const Text('موافقة'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(adminRepositoryProvider).approveResetRequest(r.id);
      ref.invalidate(resetRequestsProvider);
      ref.invalidate(resetRequestsCountProvider);
      if (context.mounted) AppSnackbar.success(context, 'تمت الموافقة');
    } catch (_) {
      if (context.mounted) AppSnackbar.error(context, 'فشل الإجراء');
    }
  }

  Future<void> _reject(
      BuildContext context, WidgetRef ref, ResetRequest r) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('رفض الطلب'),
        content: Text('رفض طلب استعادة كلمة المرور لـ "${r.name ?? 'العضو'}"؟'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('إلغاء'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.danger),
            child: const Text('رفض'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(adminRepositoryProvider).rejectResetRequest(r.id);
      ref.invalidate(resetRequestsProvider);
      ref.invalidate(resetRequestsCountProvider);
      if (context.mounted) AppSnackbar.success(context, 'تم الرفض');
    } catch (_) {
      if (context.mounted) AppSnackbar.error(context, 'فشل الإجراء');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(resetRequestsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('طلبات استعادة كلمة المرور')),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, __) => _ErrorBox(
          onRetry: () => ref.invalidate(resetRequestsProvider),
        ),
        data: (items) {
          if (items.isEmpty) return const _EmptyState();
          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(resetRequestsProvider),
            child: ListView.separated(
              padding: const EdgeInsets.all(12),
              itemCount: items.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (_, i) => _RequestTile(
                request: items[i],
                onApprove: () => _approve(context, ref, items[i]),
                onReject: () => _reject(context, ref, items[i]),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _RequestTile extends StatelessWidget {
  final ResetRequest request;
  final VoidCallback onApprove;
  final VoidCallback onReject;
  const _RequestTile({
    required this.request,
    required this.onApprove,
    required this.onReject,
  });

  @override
  Widget build(BuildContext context) {
    final date =
        DateFormat('dd MMM yyyy - hh:mm a', 'ar').format(request.createdAt);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(9),
                  decoration: BoxDecoration(
                    color: AppColors.warning.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.lock_reset,
                      color: AppColors.warning, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        request.name ?? 'عضو',
                        style: const TextStyle(
                            fontWeight: FontWeight.w800, fontSize: 14.5),
                      ),
                      const SizedBox(height: 2),
                      if (request.nationalId != null)
                        Text(
                          'الرقم القومي: ${request.nationalId}',
                          style: const TextStyle(
                              fontSize: 12, color: AppColors.textSecondary),
                        ),
                      if (request.mobile != null)
                        Text(
                          'الموبايل: ${request.mobile}',
                          style: const TextStyle(
                              fontSize: 12, color: AppColors.textSecondary),
                        ),
                      const SizedBox(height: 2),
                      Text(
                        date,
                        style: const TextStyle(
                            fontSize: 11, color: AppColors.textSecondary),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: onReject,
                    icon: const Icon(Icons.close, size: 18),
                    label: const Text('رفض'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.danger,
                      side: const BorderSide(color: AppColors.danger),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: onApprove,
                    icon: const Icon(Icons.check, size: 18),
                    label: const Text('موافقة'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.success,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return ListView(
      children: [
        SizedBox(
          height: MediaQuery.of(context).size.height * 0.6,
          child: const Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.lock_reset, size: 56, color: AppColors.textSecondary),
                SizedBox(height: 8),
                Text(
                  'لا توجد طلبات استعادة',
                  style: TextStyle(color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _ErrorBox extends StatelessWidget {
  final VoidCallback onRetry;
  const _ErrorBox({required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.cloud_off, size: 48, color: AppColors.textSecondary),
          const SizedBox(height: 8),
          const Text('تعذر تحميل الطلبات',
              style: TextStyle(color: AppColors.textSecondary)),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh),
            label: const Text('إعادة المحاولة'),
          ),
        ],
      ),
    );
  }
}
