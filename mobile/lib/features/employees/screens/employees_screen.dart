import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/models/employee.dart';
import '../../../data/providers/providers.dart';
import '../../../shared/widgets/app_snackbar.dart';
import '../../auth/auth_controller.dart';
import 'employee_edit_dialog.dart';

final employeesListProvider = FutureProvider.autoDispose<List<Employee>>((ref) {
  return ref.read(employeesRepositoryProvider).list();
});

class EmployeesScreen extends ConsumerStatefulWidget {
  const EmployeesScreen({super.key});

  @override
  ConsumerState<EmployeesScreen> createState() => _EmployeesScreenState();
}

class _EmployeesScreenState extends ConsumerState<EmployeesScreen> {
  final _searchCtrl = TextEditingController();
  String? _selectedDepartment;

  @override
  void initState() {
    super.initState();
    _searchCtrl.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<String> _departmentsOf(List<Employee> all) {
    final set = <String>{};
    for (final e in all) {
      final d = e.department;
      if (d != null && d.trim().isNotEmpty) set.add(d.trim());
    }
    final list = set.toList();
    list.sort();
    return list;
  }

  List<Employee> _filter(List<Employee> all) {
    final q = _searchCtrl.text.trim().toLowerCase();
    return all.where((e) {
      if (_selectedDepartment != null && e.department != _selectedDepartment) {
        return false;
      }
      if (q.isEmpty) return true;
      return e.name.toLowerCase().contains(q) ||
          e.position.toLowerCase().contains(q) ||
          (e.department ?? '').toLowerCase().contains(q);
    }).toList();
  }

  Future<void> _delete(Employee e) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('حذف الموظف'),
        content: Text('هل تريد حذف "${e.name}"؟'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('إلغاء')),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.danger),
            child: const Text('حذف'),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    try {
      await ref.read(employeesRepositoryProvider).remove(e.id);
      ref.invalidate(employeesListProvider);
      if (mounted) AppSnackbar.success(context, 'تم الحذف');
    } catch (_) {
      if (mounted) AppSnackbar.error(context, 'فشل الحذف');
    }
  }

  Future<void> _edit(Employee? existing) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => EmployeeEditDialog(employee: existing),
    );
    if (saved == true) ref.invalidate(employeesListProvider);
  }

  @override
  Widget build(BuildContext context) {
    final isAdmin = ref.watch(authControllerProvider).user?.isAdmin == true;
    final async = ref.watch(employeesListProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('الموظفون'),
        actions: [
          if (isAdmin)
            IconButton(
              icon: const Icon(Icons.add),
              tooltip: 'إضافة موظف',
              onPressed: () => _edit(null),
            ),
        ],
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, __) => _ErrorBox(
          onRetry: () => ref.invalidate(employeesListProvider),
        ),
        data: (all) {
          final departments = _departmentsOf(all);
          final items = _filter(all);
          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(employeesListProvider),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: TextField(
                    controller: _searchCtrl,
                    decoration: InputDecoration(
                      hintText: 'ابحث بالاسم أو الوظيفة...',
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: _searchCtrl.text.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.close),
                              onPressed: () => _searchCtrl.clear(),
                            )
                          : null,
                    ),
                  ),
                ),
                if (departments.isNotEmpty)
                  SizedBox(
                    height: 42,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      children: [
                        _DeptChip(
                          label: 'الكل',
                          selected: _selectedDepartment == null,
                          onTap: () => setState(() => _selectedDepartment = null),
                        ),
                        for (final d in departments)
                          _DeptChip(
                            label: d,
                            selected: _selectedDepartment == d,
                            onTap: () => setState(() => _selectedDepartment = d),
                          ),
                      ],
                    ),
                  ),
                const SizedBox(height: 8),
                Expanded(
                  child: items.isEmpty
                      ? const _EmptyState()
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
                          itemCount: items.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 8),
                          itemBuilder: (_, i) => _EmployeeTile(
                            employee: items[i],
                            isAdmin: isAdmin,
                            onEdit: () => _edit(items[i]),
                            onDelete: () => _delete(items[i]),
                          ),
                        ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _DeptChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _DeptChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: selected ? AppColors.primary : Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: selected ? AppColors.primary : AppColors.border,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: selected ? Colors.white : AppColors.textPrimary,
              fontWeight: FontWeight.w700,
              fontSize: 12.5,
            ),
          ),
        ),
      ),
    );
  }
}

class _EmployeeTile extends StatelessWidget {
  final Employee employee;
  final bool isAdmin;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  const _EmployeeTile({
    required this.employee,
    required this.isAdmin,
    required this.onEdit,
    required this.onDelete,
  });

  void _openPhoneSheet(BuildContext context) {
    if (employee.phone == null || employee.phone!.isEmpty) return;
    final phone = employee.phone!;
    final cleaned = phone.replaceAll(RegExp(r'[^0-9+]'), '');

    Future<void> launchScheme(String scheme, String path) async {
      final uri = Uri(scheme: scheme, path: path);
      try {
        final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
        if (!ok && context.mounted) {
          AppSnackbar.error(context, 'مفيش تطبيق يقدر يفتح ده');
        }
      } catch (_) {
        if (context.mounted) AppSnackbar.error(context, 'تعذر فتح التطبيق');
      }
    }

    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetCtx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.phone,
                    color: AppColors.primary, size: 32),
              ),
              const SizedBox(height: 12),
              Text(
                employee.name,
                style: const TextStyle(
                    fontWeight: FontWeight.w800, fontSize: 14),
              ),
              const SizedBox(height: 4),
              SelectableText(
                phone,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  icon: const Icon(Icons.call),
                  label: const Text('اتصال'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.success,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  onPressed: () {
                    Navigator.pop(sheetCtx);
                    launchScheme('tel', cleaned);
                  },
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.copy),
                  label: const Text('نسخ الرقم'),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: phone));
                    if (sheetCtx.mounted) Navigator.pop(sheetCtx);
                    if (context.mounted) {
                      AppSnackbar.success(context, 'تم نسخ الرقم');
                    }
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasPhoto = employee.photoUrl != null && employee.photoUrl!.isNotEmpty;
    final hasPhone = employee.phone != null && employee.phone!.isNotEmpty;
    return Card(
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        leading: CircleAvatar(
          radius: 26,
          backgroundColor: AppColors.primary.withValues(alpha: 0.1),
          backgroundImage: hasPhoto ? NetworkImage(employee.photoUrl!) : null,
          child: hasPhoto
              ? null
              : Text(
                  employee.name.isNotEmpty ? employee.name.characters.first : '؟',
                  style: const TextStyle(
                    color: AppColors.primary,
                    fontWeight: FontWeight.w900,
                    fontSize: 18,
                  ),
                ),
        ),
        title: Text(
          employee.name,
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                employee.position,
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontWeight: FontWeight.w600,
                  fontSize: 12.5,
                ),
              ),
              if (hasPhone) ...[
                const SizedBox(height: 4),
                Row(
                  children: [
                    const Icon(Icons.phone,
                        size: 13, color: AppColors.textSecondary),
                    const SizedBox(width: 4),
                    Text(
                      employee.phone!,
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (hasPhone)
              IconButton(
                icon: const Icon(Icons.call_outlined, color: AppColors.primary),
                onPressed: () => _openPhoneSheet(context),
              ),
            if (isAdmin)
              PopupMenuButton<String>(
                icon: const Icon(Icons.more_vert, color: AppColors.textSecondary),
                onSelected: (v) {
                  if (v == 'edit') onEdit();
                  if (v == 'delete') onDelete();
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(
                    value: 'edit',
                    child: Row(children: [
                      Icon(Icons.edit_outlined, size: 18),
                      SizedBox(width: 8),
                      Text('تعديل'),
                    ]),
                  ),
                  PopupMenuItem(
                    value: 'delete',
                    child: Row(children: [
                      Icon(Icons.delete_outline,
                          size: 18, color: AppColors.danger),
                      SizedBox(width: 8),
                      Text('حذف', style: TextStyle(color: AppColors.danger)),
                    ]),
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
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        SizedBox(
          height: MediaQuery.of(context).size.height * 0.6,
          child: const Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.badge_outlined,
                    size: 64, color: AppColors.textSecondary),
                SizedBox(height: 12),
                Text(
                  'لا يوجد موظفون',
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
          const Text('تعذر تحميل البيانات',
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
