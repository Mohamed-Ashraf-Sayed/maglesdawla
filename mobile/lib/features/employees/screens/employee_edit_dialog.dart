import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/models/employee.dart';
import '../../../data/providers/providers.dart';
import '../../../shared/widgets/app_snackbar.dart';
import '../../../shared/widgets/auth_image.dart';
import '../../../shared/widgets/image_source_sheet.dart';

class EmployeeEditDialog extends ConsumerStatefulWidget {
  final Employee? employee;
  const EmployeeEditDialog({super.key, this.employee});

  @override
  ConsumerState<EmployeeEditDialog> createState() => _EmployeeEditDialogState();
}

class _EmployeeEditDialogState extends ConsumerState<EmployeeEditDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _position;
  late final TextEditingController _department;
  late final TextEditingController _phone;
  late final TextEditingController _workHours;
  late final TextEditingController _order;
  File? _pickedPhoto;
  String? _existingPhotoUrl;
  bool _saving = false;

  bool get _isEdit => widget.employee != null;

  @override
  void initState() {
    super.initState();
    final e = widget.employee;
    _name = TextEditingController(text: e?.name ?? '');
    _position = TextEditingController(text: e?.position ?? '');
    _department = TextEditingController(text: e?.department ?? '');
    _phone = TextEditingController(text: e?.phone ?? '');
    _workHours = TextEditingController(text: e?.workHours ?? '');
    _order = TextEditingController(text: e?.order.toString() ?? '0');
    _existingPhotoUrl = e?.photoUrl;
  }

  @override
  void dispose() {
    _name.dispose();
    _position.dispose();
    _department.dispose();
    _phone.dispose();
    _workHours.dispose();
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
      final repo = ref.read(employeesRepositoryProvider);
      String? photoUrl = _existingPhotoUrl;
      if (_pickedPhoto != null) {
        photoUrl = await repo.uploadPhoto(_pickedPhoto!.path);
      }
      final order = int.tryParse(_order.text.trim()) ?? 0;
      if (_isEdit) {
        await repo.update(
          widget.employee!.id,
          name: _name.text.trim(),
          position: _position.text.trim(),
          department: _department.text.trim(),
          phone: _phone.text.trim(),
          workHours: _workHours.text.trim(),
          photoUrl: photoUrl,
          order: order,
        );
      } else {
        await repo.create(
          name: _name.text.trim(),
          position: _position.text.trim(),
          department: _department.text.trim().isEmpty
              ? null
              : _department.text.trim(),
          phone: _phone.text.trim().isEmpty ? null : _phone.text.trim(),
          workHours:
              _workHours.text.trim().isEmpty ? null : _workHours.text.trim(),
          photoUrl: photoUrl,
          order: order,
        );
      }
      if (mounted) {
        AppSnackbar.success(context, _isEdit ? 'تم التعديل' : 'تمت الإضافة');
        Navigator.pop(context, true);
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
                  _isEdit ? 'تعديل موظف' : 'إضافة موظف',
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.w900),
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
                            : (_existingPhotoUrl != null &&
                                    _existingPhotoUrl!.isNotEmpty)
                                ? AuthImage(
                                    url: _existingPhotoUrl!,
                                    fit: BoxFit.cover,
                                  )
                                : Container(
                                    color: AppColors.primary
                                        .withValues(alpha: 0.08),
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
                  controller: _position,
                  decoration: const InputDecoration(labelText: 'الوظيفة'),
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'مطلوب' : null,
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _department,
                  decoration: const InputDecoration(
                      labelText: 'الإدارة (اختياري)'),
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _phone,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                      labelText: 'رقم التليفون (اختياري)'),
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _workHours,
                  decoration: const InputDecoration(
                    labelText: 'ساعات العمل (اختياري)',
                    hintText: 'مثال: الأحد - الخميس، 9 ص - 3 م',
                  ),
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
