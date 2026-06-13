import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/digits.dart';
import '../../../data/models/member.dart';
import '../../../data/providers/providers.dart';
import '../../../data/repositories/admin_repository.dart';
import '../../../shared/widgets/app_snackbar.dart';
import '../../../shared/widgets/auth_image.dart';
import '../../../shared/widgets/member_avatar.dart';
import '../../auth/auth_controller.dart';

final memberDetailProvider =
    FutureProvider.autoDispose.family<Member, String>((ref, id) {
  return ref.read(membersRepositoryProvider).getOne(id);
});

class MemberDetailScreen extends ConsumerWidget {
  final String memberId;
  const MemberDetailScreen({super.key, required this.memberId});

  Future<void> _launch(String scheme, String value) async {
    final uri = Uri.parse('$scheme$value');
    try {
      // Open in the external app (dialer / WhatsApp / mail) directly — relying
      // on canLaunchUrl first gives false negatives on some Android versions.
      final ok =
          await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (ok) return;
    } catch (_) {}
    // Fallback to the platform default handler.
    try {
      await launchUrl(uri);
    } catch (_) {}
  }

  Future<void> _toggleSuspend(BuildContext context, WidgetRef ref, String userId, bool isSuspended) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isSuspended ? 'إعادة تفعيل العضو' : 'تعليق العضو'),
        content: Text(isSuspended
            ? 'هل تريد إعادة تفعيل هذا العضو؟'
            : 'هل تريد تعليق هذا العضو مؤقتاً؟ لن يستطيع الدخول للتطبيق.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(isSuspended ? 'تفعيل' : 'تعليق',
                style: TextStyle(color: isSuspended ? Colors.green : Colors.orange)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      final repo = ref.read(adminRepositoryProvider);
      if (isSuspended) {
        await repo.reactivate(userId);
      } else {
        await repo.suspend(userId);
      }
      ref.invalidate(memberDetailProvider(memberId));
      if (context.mounted) {
        AppSnackbar.success(context, isSuspended ? 'تم تفعيل العضو' : 'تم تعليق العضو');
      }
    } catch (_) {
      if (context.mounted) {
        AppSnackbar.error(context, 'فشل العملية');
      }
    }
  }

  Future<void> _confirmDelete(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف العضو'),
        content: const Text('هل أنت متأكد من حذف هذا العضو نهائياً؟ لا يمكن التراجع.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('حذف', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(adminRepositoryProvider).deleteMember(memberId);
      if (context.mounted) {
        AppSnackbar.success(context, 'تم حذف العضو');
        context.pop();
      }
    } catch (_) {
      if (context.mounted) {
        AppSnackbar.error(context, 'فشل الحذف');
      }
    }
  }

  // Professional admin actions sheet (replaces the generic popup menu).
  Future<void> _showAdminActions(
      BuildContext context, WidgetRef ref, Member? m) async {
    final isSuspended = m?.userStatus == 'SUSPENDED';
    final action = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 10),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 12),
            if (m != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        m.fullNameAr,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    const Icon(Icons.admin_panel_settings_outlined,
                        size: 18, color: AppColors.textSecondary),
                  ],
                ),
              ),
            const Divider(height: 1),
            _ActionRow(
              icon: Icons.edit_outlined,
              color: AppColors.primary,
              label: 'تعديل البيانات',
              onTap: () => Navigator.pop(ctx, 'edit'),
            ),
            if (m?.userId != null)
              _ActionRow(
                icon: isSuspended ? Icons.check_circle_outline : Icons.block,
                color: isSuspended ? AppColors.success : AppColors.warning,
                label: isSuspended ? 'إعادة تفعيل العضو' : 'تعليق العضو',
                onTap: () =>
                    Navigator.pop(ctx, isSuspended ? 'reactivate' : 'suspend'),
              ),
            _ActionRow(
              icon: Icons.password_outlined,
              color: AppColors.accent,
              label: 'تعيين كلمة مرور',
              onTap: () => Navigator.pop(ctx, 'set_password'),
            ),
            const Divider(height: 1),
            _ActionRow(
              icon: Icons.delete_outline,
              color: AppColors.danger,
              label: 'حذف العضو',
              destructive: true,
              onTap: () => Navigator.pop(ctx, 'delete'),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (action == null || !context.mounted) return;
    switch (action) {
      case 'edit':
        await context.push('/admin/members/$memberId/edit');
        ref.invalidate(memberDetailProvider(memberId));
        break;
      case 'suspend':
      case 'reactivate':
        if (m?.userId == null) return;
        await _toggleSuspend(context, ref, m!.userId!, isSuspended);
        break;
      case 'set_password':
        await _setPassword(context, ref);
        break;
      case 'delete':
        await _confirmDelete(context, ref);
        break;
    }
  }

  Future<void> _setPassword(BuildContext context, WidgetRef ref) async {
    final newPass = await showDialog<String>(
      context: context,
      builder: (_) => const _SetPasswordDialog(),
    );
    if (newPass == null) return;
    try {
      await ref.read(adminRepositoryProvider).setMemberPassword(memberId, newPass);
      if (context.mounted) {
        AppSnackbar.success(context, 'تم تعيين كلمة المرور');
      }
    } catch (e) {
      if (context.mounted) {
        final msg = e.toString().contains('insufficient_rank')
            ? 'لا يمكنك تغيير كلمة مرور مسؤول بنفس صلاحيتك أو أعلى'
            : 'فشل تعيين كلمة المرور';
        AppSnackbar.error(context, msg);
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(memberDetailProvider(memberId));
    final isAdmin = ref.watch(authControllerProvider).user?.isAdmin == true;
    return Scaffold(
      appBar: AppBar(
        title: const Text('بطاقة عضو'),
        // Flat header: this screen's teal hero panel continues right below the
        // AppBar, so the global curved shape would cut the two apart.
        shape: const RoundedRectangleBorder(),
        elevation: 0,
        scrolledUnderElevation: 0,
        actions: [
          if (isAdmin)
            IconButton(
              icon: const Icon(Icons.more_vert),
              tooltip: 'إجراءات الإدارة',
              onPressed: () => _showAdminActions(context, ref, async.value),
            ),
        ],
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, __) => Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text('تعذر تحميل البيانات'),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                icon: const Icon(Icons.refresh),
                label: const Text('إعادة المحاولة'),
                onPressed: () => ref.invalidate(memberDetailProvider(memberId)),
              ),
            ],
          ),
        ),
        data: (m) => SingleChildScrollView(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                // --- Teal hero: clean identity header ---
                Container(
                  width: double.infinity,
                  padding: const EdgeInsetsDirectional.fromSTEB(24, 12, 24, 28),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      begin: Alignment.topRight,
                      end: Alignment.bottomLeft,
                      colors: [AppColors.primary, AppColors.primaryDark],
                    ),
                    borderRadius: const BorderRadius.vertical(
                      bottom: Radius.circular(30),
                    ),
                    boxShadow:
                        AppColors.softShadow(opacity: 0.18, blur: 16, y: 8),
                  ),
                  child: Column(
                    children: [
                      // White backing keeps the letter fallback readable on teal.
                      Container(
                        padding: const EdgeInsets.all(3.5),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white,
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFF2A4640)
                                  .withValues(alpha: 0.30),
                              blurRadius: 14,
                              offset: const Offset(0, 6),
                            ),
                          ],
                        ),
                        child: MemberAvatar(
                          photoUrl: m.photoUrl,
                          name: m.fullNameAr,
                          radius: 50,
                          enableZoom: true,
                          zoomSubtitle: m.judicialRank,
                          heroTag: 'member_photo_${m.id}',
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        m.fullNameAr,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 21,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                          height: 1.25,
                        ),
                      ),
                      if (m.fullNameEn != null && m.fullNameEn!.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          'الشهرة: ${m.fullNameEn}',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: Colors.white.withValues(alpha: 0.7),
                          ),
                        ),
                      ],
                      const SizedBox(height: 14),
                      // Single accent point: flat gold rank chip.
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 5),
                        decoration: BoxDecoration(
                          color: AppColors.accent,
                          borderRadius: BorderRadius.circular(30),
                        ),
                        child: Text(
                          m.judicialRank,
                          style: const TextStyle(
                            color: Color(0xFF3D2F15),
                            fontWeight: FontWeight.w800,
                            fontSize: 13,
                            height: 1.4,
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        m.currentCourt,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: Colors.white.withValues(alpha: 0.78),
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 18, 16, 20),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          if (m.mobile.isNotEmpty)
                            Expanded(
                              child: _actionBtn(
                                icon: Icons.phone,
                                label: 'اتصال',
                                color: AppColors.success,
                                onTap: () => _launch('tel:', m.mobile),
                              ),
                            ),
                          if (m.whatsapp != null && m.whatsapp!.isNotEmpty) ...[
                            const SizedBox(width: 10),
                            Expanded(
                              child: _actionBtn(
                                icon: Icons.message,
                                label: 'واتساب',
                                color: const Color(0xFF25D366),
                                onTap: () => _launch(
                                    'https://wa.me/', _normalize(m.whatsapp!)),
                              ),
                            ),
                          ],
                          if (m.userEmail != null &&
                              !m.userEmail!.endsWith('@maglesdawla.local')) ...[
                            const SizedBox(width: 10),
                            Expanded(
                              child: _actionBtn(
                                icon: Icons.email_outlined,
                                label: 'إيميل',
                                color: AppColors.primary,
                                onTap: () => _launch('mailto:', m.userEmail!),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 20),
                      ..._buildSections(m, isAdmin: isAdmin),
                      if (isAdmin) ...[
                        const SizedBox(height: 12),
                        _idCardsSection(context, m),
                        const SizedBox(height: 12),
                        _MemberLogsSection(memberId: memberId),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
    );
  }

  List<Widget> _buildSections(Member m, {bool isAdmin = false}) {
    final sections = <Widget>[];
    void addSection(String title, List<({String label, String? value})> rows) {
      final w = _section(title, rows);
      if (w != null) {
        if (sections.isNotEmpty) {
          sections.add(const SizedBox(height: 12));
        }
        sections.add(w);
      }
    }

    if (isAdmin) {
      addSection('بيانات الحساب', [
        (label: 'الرقم القومي', value: m.userNationalId),
        if (m.userEmail != null && !m.userEmail!.endsWith('@maglesdawla.local'))
          (label: 'البريد الإلكتروني', value: m.userEmail),
      ]);
    }
    addSection('بيانات وظيفية', [
      (label: 'جهة العمل', value: m.workPlace),
      (label: 'جهة الانتداب', value: m.accountingUnit),
      (label: 'المنصب الحالي', value: m.currentPosition),
      (label: 'التخصص', value: m.specialization),
      (label: 'المحافظة', value: m.governorate),
      (label: 'تاريخ التعيين', value: _fmt(m.appointmentDate)),
    ]);
    final realEmail = (m.userEmail != null && !m.userEmail!.endsWith('@maglesdawla.local'))
        ? m.userEmail
        : null;
    addSection('بيانات التواصل', [
      (label: 'رقم الهاتف', value: m.mobile),
      (label: 'رقم آخر', value: m.secondaryMobile),
      (label: 'واتساب', value: m.whatsapp),
      (label: 'تليفون المنزل', value: m.homePhone),
      (label: 'إيميل', value: realEmail),
      (label: 'إيميل بديل', value: m.emailSecondary),
    ]);
    addSection('بيانات شخصية', [
      (label: 'تاريخ الميلاد', value: _fmt(m.birthDate)),
      (label: 'محل الإقامة', value: m.address),
      (label: 'عنوان المراسلات', value: m.correspondenceAddress),
    ]);
    return sections;
  }

  Widget _idCardsSection(BuildContext context, Member m) {
    final cards = <(String, String)>[
      if (m.idFrontUrl != null) ('وجه البطاقة', m.idFrontUrl!),
      if (m.idBackUrl != null) ('ظهر البطاقة', m.idBackUrl!),
      if (m.membershipCardUrl != null) ('الكارنيه', m.membershipCardUrl!),
    ];
    if (cards.isEmpty) return const SizedBox.shrink();
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(bottom: 12),
            child: Text(
              'صور المستندات',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w900,
                color: AppColors.primary,
              ),
            ),
          ),
          GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: cards.length == 1 ? 1 : 2,
            crossAxisSpacing: 8,
            mainAxisSpacing: 8,
            childAspectRatio: 1.5,
            children: cards.map((c) => _idCardTile(context, c.$1, c.$2)).toList(),
          ),
        ],
      ),
    );
  }

  Widget _idCardTile(BuildContext context, String label, String url) {
    return InkWell(
      onTap: () {
        showDialog(
          context: context,
          builder: (_) => Dialog(
            backgroundColor: Colors.black,
            insetPadding: const EdgeInsets.all(8),
            child: Stack(
              children: [
                InteractiveViewer(
                  child: AuthImage(url: url, fit: BoxFit.contain),
                ),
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
      borderRadius: BorderRadius.circular(10),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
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
              left: 8,
              right: 8,
              bottom: 6,
              child: Text(
                label,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Build an international WhatsApp number (wa.me needs no leading 0 and no +).
  // Defaults Egyptian local numbers (01XXXXXXXXX) to the 20 country code.
  String _normalize(String phone) {
    var s = toEnglishDigits(phone)
        .replaceAll(RegExp(r'[^\d+]'), '')
        .replaceAll('+', '');
    if (s.startsWith('00')) s = s.substring(2);
    if (s.startsWith('20')) return s; // already international (Egypt)
    if (s.startsWith('0')) return '20${s.substring(1)}'; // local → international
    return s;
  }

  String? _fmt(DateTime? d) => d == null ? null : DateFormat('yyyy/MM/dd', 'ar').format(d);

  /// Returns null when the section has no real data so callers can omit it.
  Widget? _section(String title, List<({String label, String? value})> rows) {
    final filled = rows.where((r) => r.value != null && r.value!.isNotEmpty).toList();
    if (filled.isEmpty) return null;
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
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
              Text(title,
                  style: const TextStyle(
                      fontWeight: FontWeight.w900, fontSize: 14.5)),
            ],
          ),
          const SizedBox(height: 10),
          for (var i = 0; i < filled.length; i++) ...[
            if (i > 0)
              Divider(height: 1, color: AppColors.border.withValues(alpha: 0.6)),
            _renderRow(filled[i]),
          ],
        ],
      ),
    );
  }

  Widget _renderRow(({String label, String? value}) row) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 105,
            child: Text(
              row.label,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 12.5,
              ),
            ),
          ),
          Expanded(
            child: Text(
              row.value!,
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 13.5,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _actionBtn({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Material(
      color: color,
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        splashColor: Colors.white.withValues(alpha: 0.18),
        child: Container(
          height: 48,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            boxShadow: [
              BoxShadow(
                color: color.withValues(alpha: 0.3),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: Colors.white, size: 19),
              const SizedBox(width: 8),
              Text(
                label,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                  fontSize: 14,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MemberLogsSection extends ConsumerWidget {
  final String memberId;
  const _MemberLogsSection({required this.memberId});

  IconData _iconFor(String action) {
    switch (action) {
      case 'APPROVE_MEMBER':
        return Icons.check_circle_outline;
      case 'REJECT_MEMBER':
        return Icons.cancel_outlined;
      case 'SUSPEND_MEMBER':
        return Icons.block;
      case 'REACTIVATE_MEMBER':
        return Icons.refresh;
      case 'UPDATE_MEMBER':
        return Icons.edit_outlined;
      default:
        return Icons.history;
    }
  }

  Color _colorFor(String action) {
    switch (action) {
      case 'APPROVE_MEMBER':
      case 'REACTIVATE_MEMBER':
        return Colors.green;
      case 'REJECT_MEMBER':
      case 'DELETE_MEMBER':
        return Colors.red;
      case 'SUSPEND_MEMBER':
        return Colors.orange;
      default:
        return AppColors.primary;
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final logsFuture = ref.watch(_memberLogsProvider(memberId));
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(bottom: 12),
            child: Text(
              'سجل العمليات',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w900,
                color: AppColors.primary,
              ),
            ),
          ),
          logsFuture.when(
            loading: () => const Center(
              child: Padding(
                padding: EdgeInsets.all(8),
                child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            ),
            error: (_, __) => const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Text(
                'تعذر تحميل السجل',
                style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
              ),
            ),
            data: (logs) {
              if (logs.isEmpty) {
                return const Padding(
                  padding: EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    'لا توجد عمليات مسجّلة',
                    style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
                  ),
                );
              }
              return Column(
                children: logs.map((log) {
                  final color = _colorFor(log.action);
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: color.withValues(alpha: 0.1),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(_iconFor(log.action), size: 16, color: color),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                log.actionLabel,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w800,
                                  color: color,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'بواسطة: ${log.adminName ?? "غير معروف"}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                DateFormat('dd/MM/yyyy - hh:mm a', 'ar').format(log.createdAt),
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              );
            },
          ),
        ],
      ),
    );
  }
}

final _memberLogsProvider =
    FutureProvider.autoDispose.family<List<MemberLog>, String>((ref, id) {
  return ref.read(adminRepositoryProvider).memberLogs(id);
});

// A single action row inside the admin actions bottom sheet.
class _ActionRow extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label;
  final VoidCallback onTap;
  final bool destructive;
  const _ActionRow({
    required this.icon,
    required this.color,
    required this.label,
    required this.onTap,
    this.destructive = false,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(11),
              ),
              child: Icon(icon, color: color, size: 20),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w700,
                  color: destructive ? AppColors.danger : AppColors.textPrimary,
                ),
              ),
            ),
            Icon(Icons.chevron_left,
                size: 20, color: AppColors.textSecondary.withValues(alpha: 0.5)),
          ],
        ),
      ),
    );
  }
}

class _SetPasswordDialog extends StatefulWidget {
  const _SetPasswordDialog();

  @override
  State<_SetPasswordDialog> createState() => _SetPasswordDialogState();
}

class _SetPasswordDialogState extends State<_SetPasswordDialog> {
  final _ctrl = TextEditingController();
  bool _obscure = true;
  String? _error;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _generate() {
    // Simple readable temp password: letters + digits, 10 chars.
    const chars = 'abcdefghjkmnpqrstuvwxyz23456789';
    final now = DateTime.now().microsecondsSinceEpoch;
    final buf = StringBuffer();
    var seed = now;
    for (var i = 0; i < 9; i++) {
      seed = (seed * 1103515245 + 12345) & 0x7fffffff;
      buf.write(chars[seed % chars.length]);
    }
    // Guarantee a digit + a letter.
    final pass = 'A${buf.toString()}1';
    setState(() {
      _ctrl.text = pass;
      _obscure = false;
      _error = null;
    });
  }

  void _submit() {
    final v = _ctrl.text;
    if (v.length < 8 ||
        !RegExp(r'[a-zA-Z]').hasMatch(v) ||
        !RegExp(r'\d').hasMatch(v)) {
      setState(() => _error = 'كلمة المرور: 8 حروف على الأقل + حرف ورقم');
      return;
    }
    Navigator.pop(context, v);
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 28),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 22, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: AppColors.accent.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.password_outlined,
                    color: AppColors.primary, size: 28),
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              'تعيين كلمة مرور جديدة',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 6),
            const Text(
              'سيتم تسجيل خروج العضو من كل أجهزته، ويدخل بكلمة المرور الجديدة.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12.5,
                color: AppColors.textSecondary,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 18),
            TextField(
              controller: _ctrl,
              obscureText: _obscure,
              autofocus: true,
              decoration: InputDecoration(
                labelText: 'كلمة المرور الجديدة',
                prefixIcon: const Icon(Icons.lock_outline),
                suffixIcon: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: 'نسخ',
                      icon: const Icon(Icons.copy_outlined, size: 20),
                      onPressed: _ctrl.text.isEmpty
                          ? null
                          : () async {
                              await Clipboard.setData(
                                  ClipboardData(text: _ctrl.text));
                              if (context.mounted) {
                                AppSnackbar.success(context, 'تم نسخ كلمة المرور');
                              }
                            },
                    ),
                    IconButton(
                      tooltip: _obscure ? 'إظهار' : 'إخفاء',
                      icon: Icon(_obscure
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined),
                      onPressed: () => setState(() => _obscure = !_obscure),
                    ),
                  ],
                ),
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: _generate,
              icon: const Icon(Icons.autorenew, size: 18),
              label: const Text('توليد كلمة مرور قوية'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.primary,
                side: BorderSide(
                    color: AppColors.primary.withValues(alpha: 0.4)),
                padding: const EdgeInsets.symmetric(vertical: 12),
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.danger.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  _error!,
                  style: const TextStyle(color: AppColors.danger, fontSize: 12),
                  textAlign: TextAlign.center,
                ),
              ),
            ],
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(context),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 13),
                    ),
                    child: const Text('إلغاء'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton(
                    onPressed: _submit,
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 13),
                    ),
                    child: const Text('تعيين'),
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

