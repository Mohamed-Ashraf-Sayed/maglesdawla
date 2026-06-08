import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/models/event.dart';
import '../../../data/providers/providers.dart';
import '../../../shared/widgets/app_snackbar.dart';
import '../../../shared/widgets/auth_image.dart';
import '../../../shared/widgets/image_source_sheet.dart';
import 'events_screen.dart';

class EventCreateScreen extends ConsumerStatefulWidget {
  final ClubEvent? editing;
  const EventCreateScreen({super.key, this.editing});

  @override
  ConsumerState<EventCreateScreen> createState() => _EventCreateScreenState();
}

class _EventCreateScreenState extends ConsumerState<EventCreateScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _title;
  late final TextEditingController _description;
  late final TextEditingController _location;
  late final TextEditingController _category;
  DateTime? _startsAt;
  DateTime? _endsAt;
  bool _saving = false;
  bool _notify = true;
  File? _pickedImage;
  String? _existingImageUrl;

  bool get _isEdit => widget.editing != null;

  @override
  void initState() {
    super.initState();
    final e = widget.editing;
    _title = TextEditingController(text: e?.title ?? '');
    _description = TextEditingController(text: e?.description ?? '');
    _location = TextEditingController(text: e?.location ?? '');
    _category = TextEditingController(text: e?.category ?? '');
    _startsAt = e?.startsAt;
    _endsAt = e?.endsAt;
    _existingImageUrl = e?.imageUrl;
  }

  Future<void> _pickImage() async {
    final file = await pickImageWithSource(
      context,
      maxWidth: 1600,
      imageQuality: 85,
    );
    if (file != null) {
      setState(() {
        _pickedImage = File(file.path);
        _existingImageUrl = null;
      });
    }
  }

  Widget _imagePicker() {
    Widget? preview;
    if (_pickedImage != null) {
      preview = Image.file(_pickedImage!, height: 160, fit: BoxFit.cover);
    } else if (_existingImageUrl != null && _existingImageUrl!.isNotEmpty) {
      preview = AuthImage(url: _existingImageUrl!, height: 160, fit: BoxFit.cover);
    }
    return InkWell(
      onTap: _pickImage,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        height: 160,
        width: double.infinity,
        decoration: BoxDecoration(
          color: AppColors.primary.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.primary.withValues(alpha: 0.2)),
        ),
        clipBehavior: Clip.antiAlias,
        child: preview ??
            const Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.add_photo_alternate_outlined, size: 36, color: AppColors.primary),
                SizedBox(height: 8),
                Text('إضافة صورة (اختياري)', style: TextStyle(color: AppColors.primary)),
              ],
            ),
      ),
    );
  }

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _location.dispose();
    _category.dispose();
    super.dispose();
  }

  Future<DateTime?> _pickDateTime(DateTime? initial) async {
    final date = await showDatePicker(
      context: context,
      initialDate: initial ?? DateTime.now().add(const Duration(days: 1)),
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365 * 3)),
    );
    if (date == null || !mounted) return null;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial ?? DateTime.now()),
    );
    if (time == null) return null;
    return DateTime(date.year, date.month, date.day, time.hour, time.minute);
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      final repo = ref.read(eventsRepositoryProvider);
      String? imageUrl = _existingImageUrl;
      if (_pickedImage != null) {
        imageUrl = await repo.uploadImage(_pickedImage!.path);
      }
      if (_isEdit) {
        await repo.update(
          widget.editing!.id,
          title: _title.text.trim(),
          description: _description.text.trim(),
          location: _location.text.trim(),
          category: _category.text.trim(),
          imageUrl: imageUrl,
          startsAt: _startsAt,
          endsAt: _endsAt,
        );
      } else {
        await repo.create(
          title: _title.text.trim(),
          description: _description.text.trim().isEmpty
              ? null
              : _description.text.trim(),
          location: _location.text.trim().isEmpty
              ? null
              : _location.text.trim(),
          category: _category.text.trim().isEmpty
              ? null
              : _category.text.trim(),
          imageUrl: imageUrl,
          startsAt: _startsAt,
          endsAt: _endsAt,
          notifyAll: _notify,
        );
      }
      ref.invalidate(eventsListProvider);
      if (mounted) {
        final isNews = _startsAt == null;
        AppSnackbar.success(
          context,
          _isEdit
              ? (isNews ? 'تم تعديل الخبر' : 'تم تعديل المناسبة')
              : (isNews ? 'تم نشر الخبر' : 'تم نشر المناسبة'),
        );
        context.pop();
      }
    } catch (_) {
      if (mounted) {
        AppSnackbar.error(context, _isEdit ? 'فشل التعديل' : 'فشل النشر');
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _dateField(
    String label,
    DateTime? value,
    ValueChanged<DateTime?> onChanged, {
    bool canClear = false,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        onTap: () async {
          final picked = await _pickDateTime(value);
          if (picked != null) onChanged(picked);
        },
        borderRadius: BorderRadius.circular(12),
        child: InputDecorator(
          decoration: InputDecoration(
            labelText: label,
            suffixIcon: (canClear && value != null)
                ? IconButton(
                    icon: const Icon(Icons.close, size: 18),
                    onPressed: () => onChanged(null),
                    tooltip: 'مسح',
                  )
                : const Icon(Icons.event, size: 20),
          ),
          child: Text(
            value == null
                ? 'اختر التاريخ والوقت'
                : DateFormat('EEEE dd MMM yyyy - hh:mm a', 'ar').format(value),
            style: TextStyle(
              color: value == null ? AppColors.textSecondary : AppColors.textPrimary,
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_isEdit ? 'تعديل' : 'إضافة خبر / مناسبة')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _imagePicker(),
            if (_pickedImage != null || (_existingImageUrl != null && _existingImageUrl!.isNotEmpty))
              TextButton.icon(
                onPressed: () => setState(() {
                  _pickedImage = null;
                  _existingImageUrl = null;
                }),
                icon: const Icon(Icons.close, size: 16),
                label: const Text('حذف الصورة'),
              ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _title,
              decoration: const InputDecoration(labelText: 'العنوان'),
              validator: (v) => (v == null || v.trim().isEmpty) ? 'مطلوب' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _category,
              decoration: const InputDecoration(
                labelText: 'الفئة (اختياري)',
                hintText: 'خبر، اجتماع، احتفال، رحلة...',
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.04),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: AppColors.primary.withValues(alpha: 0.15),
                ),
              ),
              child: const Row(
                children: [
                  Icon(Icons.info_outline,
                      size: 16, color: AppColors.primary),
                  SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'سيب التاريخ فاضي لو ده خبر من غير موعد محدد',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            _dateField(
              'تاريخ المناسبة (اختياري)',
              _startsAt,
              (v) => setState(() => _startsAt = v),
              canClear: true,
            ),
            _dateField(
              'نهاية المناسبة (اختياري)',
              _endsAt,
              (v) => setState(() => _endsAt = v),
              canClear: true,
            ),
            TextFormField(
              controller: _location,
              decoration: const InputDecoration(
                labelText: 'المكان (اختياري)',
                prefixIcon: Icon(Icons.location_on_outlined),
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _description,
              maxLines: 6,
              decoration: const InputDecoration(
                labelText: 'المحتوى / التفاصيل (اختياري)',
                alignLabelWithHint: true,
              ),
            ),
            if (!_isEdit) ...[
              const SizedBox(height: 12),
              SwitchListTile(
                value: _notify,
                onChanged: (v) => setState(() => _notify = v),
                title: const Text('إرسال إشعار لكل الأعضاء'),
              ),
            ],
            const SizedBox(height: 8),
            ElevatedButton(
              onPressed: _saving ? null : _save,
              child: _saving
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                          strokeWidth: 2.4, color: Colors.white),
                    )
                  : Text(_isEdit ? 'حفظ التعديلات' : 'نشر'),
            ),
          ],
        ),
      ),
    );
  }
}
