import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/models/contract.dart';
import '../../../data/providers/providers.dart';
import '../../../shared/widgets/app_snackbar.dart';
import '../../auth/auth_controller.dart';
import 'pdf_viewer_screen.dart';

final contractsListProvider =
    FutureProvider.autoDispose<List<Contract>>((ref) {
  return ref.read(contractsRepositoryProvider).list();
});

class ContractsScreen extends ConsumerWidget {
  const ContractsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(contractsListProvider);
    final isAdmin = ref.watch(authControllerProvider).user?.canManageContent == true;

    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        title: const Text('التعاقدات'),
        actions: [
          if (isAdmin)
            IconButton(
              icon: const Icon(Icons.add),
              tooltip: 'رفع تعاقد',
              onPressed: () => context.push('/contracts/new'),
            ),
        ],
      ),
      body: async.when(
        loading: () => const Center(
          child: CircularProgressIndicator(color: AppColors.primary),
        ),
        error: (e, _) => _ErrorView(
          onRetry: () => ref.invalidate(contractsListProvider),
        ),
        data: (items) {
          if (items.isEmpty) return _emptyState(context, ref, isAdmin);

          // Group contracts by category for cleaner navigation
          final grouped = <String, List<Contract>>{};
          for (final c in items) {
            final key = (c.category != null && c.category!.isNotEmpty)
                ? c.category!
                : 'بدون فئة';
            grouped.putIfAbsent(key, () => []).add(c);
          }

          return RefreshIndicator(
            color: AppColors.primary,
            onRefresh: () async => ref.refresh(contractsListProvider),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 16, 32),
              children: [
                for (final entry in grouped.entries) ...[
                  _CategoryHeader(
                    title: entry.key,
                    count: entry.value.length,
                  ),
                  ...entry.value.map((c) => Padding(
                        padding: const EdgeInsetsDirectional.only(bottom: 10),
                        child: _ContractCard(
                          contract: c,
                          isAdmin: isAdmin,
                          onOpen: () => _open(context, c),
                          onDelete: () => _confirmDelete(context, ref, c),
                          onEdit: () async {
                            await context.push('/contracts/${c.id}/edit', extra: c);
                            ref.invalidate(contractsListProvider);
                          },
                        ),
                      )),
                  const SizedBox(height: 14),
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  void _open(BuildContext context, Contract contract) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PdfViewerScreen(
          fileUrl: contract.fileUrl,
          title: contract.title,
        ),
      ),
    );
  }

  Widget _emptyState(BuildContext context, WidgetRef ref, bool isAdmin) {
    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: () async => ref.refresh(contractsListProvider),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          SizedBox(
            height: MediaQuery.of(context).size.height * 0.6,
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.08),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.folder_outlined,
                        size: 52,
                        color: AppColors.primary,
                      ),
                    ),
                    const SizedBox(height: 18),
                    const Text(
                      'لا توجد تعاقدات حاليًا',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      isAdmin
                          ? 'اضغط زر + لرفع تعاقد جديد'
                          : 'ستظهر هنا التعاقدات عند رفعها من الإدارة',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmDelete(
      BuildContext context, WidgetRef ref, Contract c) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف التعاقد'),
        content: Text('هل أنت متأكد من حذف "${c.title}"؟'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('إلغاء')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('حذف', style: TextStyle(color: AppColors.danger)),
          ),
        ],
      ),
    );
    if (ok == true) {
      try {
        await ref.read(contractsRepositoryProvider).remove(c.id);
        ref.invalidate(contractsListProvider);
        if (context.mounted) AppSnackbar.success(context, 'تم حذف التعاقد');
      } catch (_) {
        if (context.mounted) AppSnackbar.error(context, 'فشل الحذف');
      }
    }
  }
}

// --- Category section header: quiet label + plain count ---

class _CategoryHeader extends StatelessWidget {
  final String title;
  final int count;
  const _CategoryHeader({required this.title, required this.count});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(4, 0, 4, 8),
      child: Row(
        children: [
          Text(
            title,
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 13.5,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            '· $count',
            style: const TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 12.5,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

// --- Contract card: clean white row, flat tinted PDF icon ---

class _ContractCard extends StatelessWidget {
  final Contract contract;
  final bool isAdmin;
  final VoidCallback onOpen;
  final VoidCallback onDelete;
  final VoidCallback? onEdit;

  const _ContractCard({
    required this.contract,
    required this.isAdmin,
    required this.onOpen,
    required this.onDelete,
    this.onEdit,
  });

  String _formatSize(int? bytes) {
    if (bytes == null) return '';
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(0)} KB';
    return '${(bytes / 1024 / 1024).toStringAsFixed(1)} MB';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border.withValues(alpha: 0.7)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF2A4640).withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onOpen,
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(14, 14, 14, 14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Flat tinted PDF icon
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.picture_as_pdf_outlined,
                    color: AppColors.primary,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        contract.title,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                          height: 1.4,
                          color: AppColors.textPrimary,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (contract.description != null &&
                          contract.description!.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          contract.description!,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 12,
                            height: 1.5,
                          ),
                        ),
                      ],
                      const SizedBox(height: 8),
                      Text(
                        [
                          DateFormat('dd MMM yyyy', 'ar')
                              .format(contract.createdAt),
                          if (contract.fileSize != null)
                            _formatSize(contract.fileSize),
                        ].join('  ·  '),
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                // Trailing action
                if (isAdmin)
                  PopupMenuButton<String>(
                    icon: const Icon(Icons.more_vert,
                        size: 20, color: AppColors.textSecondary),
                    onSelected: (v) {
                      if (v == 'edit') onEdit?.call();
                      if (v == 'delete') onDelete();
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: 'edit', child: Row(children: [Icon(Icons.edit_outlined, size: 18), SizedBox(width: 8), Text('تعديل')])),
                      PopupMenuItem(value: 'delete', child: Row(children: [Icon(Icons.delete_outline, size: 18, color: Colors.red), SizedBox(width: 8), Text('حذف', style: TextStyle(color: Colors.red))])),
                    ],
                  )
                else
                  const Padding(
                    padding: EdgeInsetsDirectional.only(end: 2, top: 12),
                    child: Icon(
                      Icons.chevron_left,
                      color: AppColors.textSecondary,
                      size: 22,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// --- Error state ---

class _ErrorView extends StatelessWidget {
  final VoidCallback onRetry;
  const _ErrorView({required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.cloud_off, size: 52, color: AppColors.textSecondary),
            const SizedBox(height: 14),
            const Text(
              'تعذر تحميل التعاقدات',
              style: TextStyle(
                fontSize: 15.5,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'تحقّق من اتصالك ثم أعد المحاولة',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppColors.textSecondary,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 18),
            OutlinedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text('إعادة المحاولة'),
            ),
          ],
        ),
      ),
    );
  }
}
