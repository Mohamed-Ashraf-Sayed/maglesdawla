import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/models/board_member.dart';
import '../../../data/providers/providers.dart';
import '../../../shared/widgets/app_snackbar.dart';
import '../../../shared/widgets/auth_image.dart';
import '../../../shared/widgets/image_source_sheet.dart';
import '../../auth/auth_controller.dart';

final boardListProvider = FutureProvider.autoDispose<List<BoardMember>>((ref) {
  return ref.read(boardRepositoryProvider).list();
});

class BoardScreen extends ConsumerWidget {
  const BoardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(boardListProvider);
    final isAdmin = ref.watch(authControllerProvider).user?.isAdmin == true;
    return Scaffold(
      backgroundColor: const Color(0xFFF7F8FB),
      body: RefreshIndicator(
        onRefresh: () async => ref.invalidate(boardListProvider),
        child: async.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, __) => const Center(child: Text('تعذر تحميل البيانات')),
          data: (items) => _buildBody(context, ref, items, isAdmin),
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context, WidgetRef ref, List<BoardMember> items, bool isAdmin) {
    if (items.isEmpty) {
      return ListView(
        children: [
          SizedBox(
            height: MediaQuery.of(context).size.height * 0.7,
            child: const Center(
              child: Text('لا يوجد أعضاء',
                  style: TextStyle(color: AppColors.textSecondary)),
            ),
          ),
        ],
      );
    }

    // Split into chairman and the rest
    final chairman = items.firstWhere(
      (m) => m.clubRole.contains('رئيس مجلس'),
      orElse: () => items.first,
    );
    final officers = items.where((m) =>
        m.id != chairman.id &&
        !m.clubRole.contains('عضو') &&
        m.clubRole.isNotEmpty).toList();
    final members = items.where((m) => m.clubRole.contains('عضو')).toList();

    return CustomScrollView(
      slivers: [
        SliverAppBar(
          expandedHeight: 110,
          pinned: true,
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          actions: [
            if (isAdmin)
              IconButton(
                icon: const Icon(Icons.add, color: Colors.white),
                tooltip: 'إضافة عضو',
                onPressed: () => _showEditDialog(context, ref, null),
              ),
          ],
          flexibleSpace: FlexibleSpaceBar(
            centerTitle: true,
            title: const Text(
              'مجلس الإدارة',
              style: TextStyle(
                fontWeight: FontWeight.w900,
                fontSize: 17,
                color: Colors.white,
              ),
            ),
            background: Stack(
              fit: StackFit.expand,
              children: [
                Container(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topRight,
                      end: Alignment.bottomLeft,
                      colors: [AppColors.primary, AppColors.primaryDark],
                    ),
                  ),
                ),
                Positioned(
                  top: -40,
                  left: -30,
                  child: Container(
                    width: 130,
                    height: 130,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withValues(alpha: 0.06),
                    ),
                  ),
                ),
                Positioned(
                  bottom: -50,
                  right: -20,
                  child: Container(
                    width: 130,
                    height: 130,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withValues(alpha: 0.05),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        // Chairman card
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
            child: _ChairmanCard(
              member: chairman,
              isAdmin: isAdmin,
              onEdit: () => _showEditDialog(context, ref, chairman),
              onDelete: () => _confirmDelete(context, ref, chairman),
            ),
          ),
        ),
        if (officers.isNotEmpty) ...[
          const SliverToBoxAdapter(child: SizedBox(height: 16)),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            sliver: SliverList(
              delegate: SliverChildBuilderDelegate(
                (_, i) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _OfficerCard(
                    member: officers[i],
                    isAdmin: isAdmin,
                    onEdit: () => _showEditDialog(context, ref, officers[i]),
                    onDelete: () => _confirmDelete(context, ref, officers[i]),
                  ),
                ),
                childCount: officers.length,
              ),
            ),
          ),
        ],
        if (members.isNotEmpty) ...[
          const SliverToBoxAdapter(child: SizedBox(height: 16)),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 80),
            sliver: SliverGrid(
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: 0.72,
              ),
              delegate: SliverChildBuilderDelegate(
                (_, i) => _MemberGridTile(
                  member: members[i],
                  isAdmin: isAdmin,
                  onEdit: () => _showEditDialog(context, ref, members[i]),
                  onDelete: () => _confirmDelete(context, ref, members[i]),
                ),
                childCount: members.length,
              ),
            ),
          ),
        ],
        const SliverToBoxAdapter(child: SizedBox(height: 80)),
      ],
    );
  }

  Future<void> _confirmDelete(
      BuildContext context, WidgetRef ref, BoardMember m) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف عضو'),
        content: Text('متأكد من حذف "${m.name}"؟'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('إلغاء')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('حذف', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(boardRepositoryProvider).remove(m.id);
      ref.invalidate(boardListProvider);
      if (context.mounted) AppSnackbar.success(context, 'تم الحذف');
    } catch (_) {
      if (context.mounted) AppSnackbar.error(context, 'فشل الحذف');
    }
  }

  void _showEditDialog(
      BuildContext context, WidgetRef ref, BoardMember? existing) {
    showDialog(
      context: context,
      builder: (_) => _BoardEditDialog(existing: existing),
    ).then((_) => ref.invalidate(boardListProvider));
  }
}

class _ChairmanCard extends StatelessWidget {
  final BoardMember member;
  final bool isAdmin;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _ChairmanCard({
    required this.member,
    required this.isAdmin,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 22),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Stack(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: AppColors.primary.withValues(alpha: 0.4),
                      width: 2,
                    ),
                  ),
                  child: ClipOval(
                    child: SizedBox(
                      width: 110,
                      height: 110,
                      child: _photo(member, context: context),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                member.name,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w900,
                  height: 1.3,
                ),
              ),
              const SizedBox(height: 8),
              Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    (member.courtRole != null && member.courtRole!.isNotEmpty)
                        ? member.courtRole!
                        : member.clubRole,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: AppColors.primary,
                    ),
                  ),
                ),
              ),
              if (member.courtRole != null && member.courtRole!.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  member.clubRole,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ],
          ),
          if (isAdmin)
            Positioned(
              top: -8,
              left: -8,
              child: _AdminMenu(onEdit: onEdit, onDelete: onDelete),
            ),
        ],
      ),
    );
  }
}

class _OfficerCard extends StatelessWidget {
  final BoardMember member;
  final bool isAdmin;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _OfficerCard({
    required this.member,
    required this.isAdmin,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: AppColors.primary.withValues(alpha: 0.3),
                width: 2,
              ),
            ),
            child: ClipOval(
              child: SizedBox(
                width: 56,
                height: 56,
                child: _photo(member, context: context),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  member.name,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w900,
                    height: 1.3,
                  ),
                ),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    (member.courtRole != null && member.courtRole!.isNotEmpty)
                        ? member.courtRole!
                        : member.clubRole,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: AppColors.primary,
                    ),
                  ),
                ),
                if (member.courtRole != null && member.courtRole!.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    member.clubRole,
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (isAdmin) _AdminMenu(onEdit: onEdit, onDelete: onDelete),
        ],
      ),
    );
  }
}

class _MemberGridTile extends StatelessWidget {
  final BoardMember member;
  final bool isAdmin;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _MemberGridTile({
    required this.member,
    required this.isAdmin,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Stack(
        alignment: Alignment.topCenter,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 16, 10, 14),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Center(
                  child: Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: AppColors.primary.withValues(alpha: 0.25),
                        width: 2,
                      ),
                    ),
                    child: ClipOval(
                      child: SizedBox(
                        width: 96,
                        height: 96,
                        child: _photo(member, context: context),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  member.name,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                    height: 1.3,
                  ),
                ),
                if (member.courtRole != null && member.courtRole!.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    member.courtRole!,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.textSecondary,
                      fontWeight: FontWeight.w700,
                      height: 1.3,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (isAdmin)
            Positioned(
              top: 0,
              left: 0,
              child: _AdminMenu(onEdit: onEdit, onDelete: onDelete),
            ),
        ],
      ),
    );
  }
}

Widget _photo(BoardMember m, {BuildContext? context}) {
  Widget content;
  if (m.photoUrl != null && m.photoUrl!.isNotEmpty) {
    content = AuthImage(
      url: m.photoUrl!,
      fit: BoxFit.cover,
      errorWidget: _initial(m),
    );
  } else {
    content = _initial(m);
  }
  if (context != null && m.photoUrl != null && m.photoUrl!.isNotEmpty) {
    return GestureDetector(
      onTap: () => _showPhoto(context, m),
      child: content,
    );
  }
  return content;
}

void _showPhoto(BuildContext context, BoardMember m) {
  if (m.photoUrl == null || m.photoUrl!.isEmpty) return;
  showDialog(
    context: context,
    barrierColor: Colors.black.withValues(alpha: 0.92),
    builder: (_) => Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: EdgeInsets.zero,
      child: Stack(
        children: [
          Center(
            child: Hero(
              tag: 'board_photo_${m.id}',
              child: InteractiveViewer(
                minScale: 0.5,
                maxScale: 4,
                child: AuthImage(url: m.photoUrl!, fit: BoxFit.contain),
              ),
            ),
          ),
          Positioned(
            top: 40,
            right: 16,
            child: Material(
              color: Colors.black.withValues(alpha: 0.5),
              shape: const CircleBorder(),
              child: IconButton(
                icon: const Icon(Icons.close, color: Colors.white),
                onPressed: () => Navigator.pop(context),
              ),
            ),
          ),
          Positioned(
            left: 20,
            right: 20,
            bottom: 40,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  m.name,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  m.clubRole,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.85),
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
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

Widget _initial(BoardMember m) {
  final initial = m.name.trim().isNotEmpty ? m.name.trim()[0] : '؟';
  return Container(
    color: AppColors.primary.withValues(alpha: 0.1),
    alignment: Alignment.center,
    child: Text(
      initial,
      style: const TextStyle(
        color: AppColors.primary,
        fontWeight: FontWeight.w900,
        fontSize: 20,
      ),
    ),
  );
}

class _AdminMenu extends StatelessWidget {
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  const _AdminMenu({required this.onEdit, required this.onDelete});

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<String>(
      icon: const Icon(Icons.more_vert, size: 18, color: AppColors.textSecondary),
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
            Icon(Icons.delete_outline, size: 18, color: Colors.red),
            SizedBox(width: 8),
            Text('حذف', style: TextStyle(color: Colors.red)),
          ]),
        ),
      ],
    );
  }
}

class _BoardEditDialog extends ConsumerStatefulWidget {
  final BoardMember? existing;
  const _BoardEditDialog({this.existing});

  @override
  ConsumerState<_BoardEditDialog> createState() => _BoardEditDialogState();
}

class _BoardEditDialogState extends ConsumerState<_BoardEditDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _clubRole;
  late final TextEditingController _courtRole;
  late final TextEditingController _order;
  File? _pickedPhoto;
  String? _existingPhotoUrl;
  bool _saving = false;

  bool get _isEdit => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final m = widget.existing;
    _name = TextEditingController(text: m?.name ?? '');
    _clubRole = TextEditingController(text: m?.clubRole ?? '');
    _courtRole = TextEditingController(text: m?.courtRole ?? '');
    _order = TextEditingController(text: m?.order.toString() ?? '0');
    _existingPhotoUrl = m?.photoUrl;
  }

  @override
  void dispose() {
    _name.dispose();
    _clubRole.dispose();
    _courtRole.dispose();
    _order.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto() async {
    final file = await pickImageWithSource(
      context,
      maxWidth: 1200,
      imageQuality: 85,
    );
    if (file != null) {
      setState(() => _pickedPhoto = File(file.path));
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      final repo = ref.read(boardRepositoryProvider);
      String? photoUrl = _existingPhotoUrl;
      if (_pickedPhoto != null) {
        photoUrl = await repo.uploadPhoto(_pickedPhoto!.path);
      }
      if (_isEdit) {
        await repo.update(
          widget.existing!.id,
          name: _name.text.trim(),
          clubRole: _clubRole.text.trim(),
          courtRole: _courtRole.text.trim(),
          photoUrl: photoUrl,
          order: int.tryParse(_order.text.trim()) ?? 0,
        );
      } else {
        await repo.create(
          name: _name.text.trim(),
          clubRole: _clubRole.text.trim(),
          courtRole: _courtRole.text.trim(),
          photoUrl: photoUrl,
          order: int.tryParse(_order.text.trim()) ?? 0,
        );
      }
      if (mounted) {
        AppSnackbar.success(context, _isEdit ? 'تم التعديل' : 'تم الإضافة');
        Navigator.pop(context);
      }
    } catch (_) {
      if (mounted) AppSnackbar.error(context, 'فشل الحفظ');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  _isEdit ? 'تعديل عضو' : 'إضافة عضو',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
                Center(
                  child: InkWell(
                    onTap: _pickPhoto,
                    borderRadius: BorderRadius.circular(50),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(50),
                      child: SizedBox(
                        width: 90,
                        height: 90,
                        child: _pickedPhoto != null
                            ? Image.file(_pickedPhoto!, fit: BoxFit.cover)
                            : (_existingPhotoUrl != null && _existingPhotoUrl!.isNotEmpty)
                                ? AuthImage(url: _existingPhotoUrl!, fit: BoxFit.cover)
                                : Container(
                                    color: AppColors.primary.withValues(alpha: 0.08),
                                    child: const Icon(Icons.add_a_photo,
                                        color: AppColors.primary),
                                  ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _name,
                  decoration: const InputDecoration(labelText: 'الاسم'),
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'مطلوب' : null,
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _clubRole,
                  decoration: const InputDecoration(labelText: 'الصفة في النادي'),
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'مطلوب' : null,
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _courtRole,
                  decoration: const InputDecoration(labelText: 'الصفة القضائية (اختياري)'),
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _order,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'الترتيب'),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _saving ? null : () => Navigator.pop(context),
                        child: const Text('إلغاء'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: _saving ? null : _save,
                        child: _saving
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Text('حفظ'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
