import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/providers/providers.dart';
import '../../../data/repositories/admin_repository.dart';
import '../../../shared/widgets/app_snackbar.dart';

final suspendedProvider = FutureProvider.autoDispose<List<PendingRequest>>((ref) {
  return ref.read(adminRepositoryProvider).suspended();
});

class SuspendedMembersScreen extends ConsumerWidget {
  const SuspendedMembersScreen({super.key});

  Future<void> _reactivate(BuildContext context, WidgetRef ref, PendingRequest user) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('إعادة تفعيل العضو'),
        content: Text('هل تريد إعادة تفعيل حساب ${user.fullNameAr}؟'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('تفعيل', style: TextStyle(color: Colors.green)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(adminRepositoryProvider).reactivate(user.userId);
      ref.invalidate(suspendedProvider);
      if (context.mounted) AppSnackbar.success(context, 'تم تفعيل العضو');
    } catch (_) {
      if (context.mounted) AppSnackbar.error(context, 'فشلت العملية');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(suspendedProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('الحسابات المعلقة')),
      body: RefreshIndicator(
        onRefresh: () async => ref.refresh(suspendedProvider),
        child: async.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, __) => Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.error_outline, size: 56, color: AppColors.textSecondary),
                const SizedBox(height: 12),
                const Text('تعذر تحميل البيانات'),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  icon: const Icon(Icons.refresh),
                  label: const Text('إعادة المحاولة'),
                  onPressed: () => ref.invalidate(suspendedProvider),
                ),
              ],
            ),
          ),
          data: (items) => items.isEmpty
              ? _empty(context)
              : ListView.builder(
                  padding: const EdgeInsets.all(12),
                  itemCount: items.length,
                  itemBuilder: (_, i) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _SuspendedCard(
                      user: items[i],
                      onTapDetails: () => context.push('/member/${items[i].memberId}'),
                      onReactivate: () => _reactivate(context, ref, items[i]),
                    ),
                  ),
                ),
        ),
      ),
    );
  }

  Widget _empty(BuildContext context) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        SizedBox(
          height: MediaQuery.of(context).size.height * 0.6,
          child: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.08),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.block_outlined, size: 56, color: AppColors.primary),
                ),
                const SizedBox(height: 16),
                const Text(
                  'لا توجد حسابات معلقة',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 6),
                const Text(
                  'جميع الأعضاء مفعّلون حاليًا',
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

class _SuspendedCard extends StatelessWidget {
  final PendingRequest user;
  final VoidCallback onTapDetails;
  final VoidCallback onReactivate;

  const _SuspendedCard({
    required this.user,
    required this.onTapDetails,
    required this.onReactivate,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: InkWell(
        onTap: user.memberId != null ? onTapDetails : null,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.orange.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.block, color: Colors.orange, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      user.fullNameAr.isEmpty ? user.email : user.fullNameAr,
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    if (user.judicialRank.isNotEmpty)
                      Text(
                        user.judicialRank,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    const SizedBox(height: 4),
                    Text(
                      user.email,
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.textSecondary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Material(
                color: Colors.green,
                borderRadius: BorderRadius.circular(8),
                child: InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: onReactivate,
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.check, size: 16, color: Colors.white),
                        SizedBox(width: 4),
                        Text(
                          'تفعيل',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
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
