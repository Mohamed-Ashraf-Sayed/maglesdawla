import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/models/member.dart';
import '../../../data/providers/providers.dart';
import '../../../shared/widgets/app_snackbar.dart';
import '../../../shared/widgets/multi_select_dialog.dart';
import 'chat_groups_screen.dart';

class GroupCreateScreen extends ConsumerStatefulWidget {
  const GroupCreateScreen({super.key});

  @override
  ConsumerState<GroupCreateScreen> createState() => _GroupCreateScreenState();
}

class _GroupCreateScreenState extends ConsumerState<GroupCreateScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  List<Member> _allMembers = [];
  List<Member> _selected = [];
  bool _loadingMembers = true;
  bool _saving = false;
  String? _membersError;

  @override
  void initState() {
    super.initState();
    _loadMembers();
  }

  Future<void> _loadMembers() async {
    setState(() {
      _loadingMembers = true;
      _membersError = null;
    });
    try {
      final repo = ref.read(membersRepositoryProvider);
      final all = <Member>[];
      var page = 1;
      while (true) {
        final res = await repo.list(page: page, limit: 100);
        all.addAll(res.items);
        if (!res.hasMore || page >= 50) break;
        page++;
      }
      if (mounted) {
        setState(() {
          _allMembers = all;
          _loadingMembers = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _membersError = 'تعذّر تحميل الأعضاء';
          _loadingMembers = false;
        });
      }
    }
  }

  Future<void> _pickMembers() async {
    final result = await showDialog<List<Member>>(
      context: context,
      builder: (_) => MultiSelectDialog<Member>(
        title: 'اختر أعضاء المجموعة',
        items: _allMembers,
        initialSelected: _selected,
        id: (m) => m.id,
        label: (m) => m.fullNameAr,
        subtitle: (m) => m.judicialRank,
      ),
    );
    if (result != null) setState(() => _selected = result);
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selected.isEmpty) {
      AppSnackbar.error(context, 'اختر عضو واحد على الأقل');
      return;
    }
    setState(() => _saving = true);
    try {
      await ref.read(chatRepositoryProvider).createGroup(
            name: _nameCtrl.text.trim(),
            memberIds: _selected.map((m) => m.id).toList(),
          );
      ref.invalidate(chatGroupsProvider);
      if (mounted) {
        AppSnackbar.success(context, 'تم إنشاء المجموعة');
        context.pop();
      }
    } catch (e) {
      if (mounted) AppSnackbar.error(context, 'فشل إنشاء المجموعة');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('مجموعة جديدة')),
      body: _loadingMembers
          ? const Center(child: CircularProgressIndicator())
          : Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  TextFormField(
                    controller: _nameCtrl,
                    decoration: const InputDecoration(labelText: 'اسم المجموعة'),
                    validator: (v) =>
                        (v == null || v.trim().isEmpty) ? 'مطلوب' : null,
                  ),
                  const SizedBox(height: 16),
                  InkWell(
                    onTap: _pickMembers,
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        border: Border.all(color: AppColors.border),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.group_add, color: AppColors.primary),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              _selected.isEmpty
                                  ? 'اختر الأعضاء'
                                  : 'تم اختيار ${_selected.length} عضو',
                              style: const TextStyle(fontWeight: FontWeight.w700),
                            ),
                          ),
                          const Icon(Icons.chevron_left,
                              color: AppColors.textSecondary),
                        ],
                      ),
                    ),
                  ),
                  if (_membersError != null) ...[
                    const SizedBox(height: 8),
                    Text(_membersError!,
                        style: const TextStyle(color: AppColors.danger)),
                  ],
                  if (_selected.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: _selected
                          .map((m) => Chip(
                                label: Text(m.fullNameAr,
                                    style: const TextStyle(fontSize: 12)),
                                onDeleted: () =>
                                    setState(() => _selected.remove(m)),
                              ))
                          .toList(),
                    ),
                  ],
                  const SizedBox(height: 24),
                  ElevatedButton(
                    onPressed: _saving ? null : _save,
                    child: _saving
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(strokeWidth: 2.4),
                          )
                        : const Text('إنشاء المجموعة'),
                  ),
                ],
              ),
            ),
    );
  }
}
