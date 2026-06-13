import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/providers/providers.dart';
import '../../../data/repositories/admin_repository.dart';

class AdminLogsScreen extends ConsumerStatefulWidget {
  const AdminLogsScreen({super.key});

  @override
  ConsumerState<AdminLogsScreen> createState() => _AdminLogsScreenState();
}

class _AdminLogsScreenState extends ConsumerState<AdminLogsScreen> {
  final _scrollCtrl = ScrollController();
  final List<MemberLog> _items = [];
  String? _nextCursor;
  bool _loading = false;
  bool _initialLoading = true;
  bool _hasMore = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _scrollCtrl.addListener(() {
      if (_scrollCtrl.position.pixels >=
          _scrollCtrl.position.maxScrollExtent - 200) {
        _loadMore();
      }
    });
    _refresh();
  }

  @override
  void dispose() {
    _scrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    setState(() {
      _initialLoading = true;
      _error = null;
    });
    try {
      final res = await ref.read(adminRepositoryProvider).adminLogs();
      if (!mounted) return;
      setState(() {
        _items
          ..clear()
          ..addAll(res.items);
        _nextCursor = res.nextCursor;
        _hasMore = res.nextCursor != null;
        _initialLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'تعذر تحميل السجل';
        _initialLoading = false;
      });
    }
  }

  Future<void> _loadMore() async {
    if (_loading || !_hasMore || _nextCursor == null) return;
    setState(() => _loading = true);
    try {
      final res = await ref
          .read(adminRepositoryProvider)
          .adminLogs(cursor: _nextCursor);
      if (!mounted) return;
      setState(() {
        _items.addAll(res.items);
        _nextCursor = res.nextCursor;
        _hasMore = res.nextCursor != null;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('سجل النشاط')),
      body: _initialLoading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? _ErrorBox(onRetry: _refresh)
              : _items.isEmpty
                  ? const _EmptyState()
                  : RefreshIndicator(
                      onRefresh: _refresh,
                      child: ListView.separated(
                        controller: _scrollCtrl,
                        padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
                        itemCount: _items.length + (_hasMore ? 1 : 0),
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (_, i) {
                          if (i >= _items.length) {
                            return const Padding(
                              padding: EdgeInsets.all(16),
                              child: Center(child: CircularProgressIndicator()),
                            );
                          }
                          return _LogTile(log: _items[i]);
                        },
                      ),
                    ),
    );
  }
}

class _LogTile extends StatelessWidget {
  final MemberLog log;
  const _LogTile({required this.log});

  ({IconData icon, Color color}) _visual() {
    switch (log.action) {
      case 'APPROVE_MEMBER':
        return (icon: Icons.check_circle, color: AppColors.success);
      case 'REJECT_MEMBER':
        return (icon: Icons.cancel, color: AppColors.danger);
      case 'SUSPEND_MEMBER':
        return (icon: Icons.pause_circle, color: AppColors.warning);
      case 'REACTIVATE_MEMBER':
        return (icon: Icons.play_circle, color: AppColors.success);
      case 'UPDATE_MEMBER':
        return (icon: Icons.edit, color: AppColors.primary);
      case 'DELETE_MEMBER':
        return (icon: Icons.delete_outline, color: AppColors.danger);
      case 'BROADCAST_NOTIFICATION':
        return (icon: Icons.campaign, color: AppColors.primary);
      case 'CREATE_EVENT':
      case 'UPDATE_EVENT':
        return (icon: Icons.event, color: AppColors.primary);
      case 'DELETE_EVENT':
        return (icon: Icons.event_busy, color: AppColors.danger);
      case 'CREATE_CONTRACT':
      case 'UPDATE_CONTRACT':
        return (icon: Icons.description, color: AppColors.primary);
      case 'DELETE_CONTRACT':
        return (icon: Icons.description, color: AppColors.danger);
      case 'CREATE_BOARD_MEMBER':
      case 'UPDATE_BOARD_MEMBER':
        return (icon: Icons.account_tree, color: AppColors.primary);
      case 'DELETE_BOARD_MEMBER':
        return (icon: Icons.account_tree, color: AppColors.danger);
      case 'CREATE_EMPLOYEE':
      case 'UPDATE_EMPLOYEE':
        return (icon: Icons.badge, color: AppColors.primary);
      case 'DELETE_EMPLOYEE':
        return (icon: Icons.badge, color: AppColors.danger);
      default:
        return (icon: Icons.info_outline, color: AppColors.textSecondary);
    }
  }

  /// Returns a single line description of the target (event title, contract
  /// title, board member name, etc.) — pulled from the snapshot in details.
  String? _targetLine() {
    if (log.targetName != null) return log.targetName;
    final d = log.details;
    if (d == null) return null;
    return (d['title'] ?? d['name']) as String?;
  }

  String _detailsText() {
    final d = log.details;
    if (d == null || d.isEmpty) return '';
    final parts = <String>[];
    if (d['reason'] != null) parts.add('السبب: ${d['reason']}');
    if (d['position'] != null) parts.add('الوظيفة: ${d['position']}');
    if (d['clubRole'] != null) parts.add('الصفة: ${d['clubRole']}');
    if (d['sent'] != null) parts.add('عدد المستلمين: ${d['sent']}');
    return parts.join(' • ');
  }

  @override
  Widget build(BuildContext context) {
    final v = _visual();
    final details = _detailsText();
    final date = DateFormat('dd MMM yyyy - hh:mm a', 'ar').format(log.createdAt);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: v.color.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(v.icon, color: v.color, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    log.actionLabel,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      const Icon(Icons.person_outline,
                          size: 13, color: AppColors.textSecondary),
                      const SizedBox(width: 3),
                      Expanded(
                        child: Text(
                          log.adminName ?? 'مسؤول',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  if (_targetLine() != null) ...[
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        const Icon(Icons.east,
                            size: 13, color: AppColors.textSecondary),
                        const SizedBox(width: 3),
                        Expanded(
                          child: Text(
                            _targetLine()!,
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.primary,
                              fontWeight: FontWeight.w600,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ],
                  if (details.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      details,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: AppColors.textSecondary,
                        height: 1.4,
                      ),
                    ),
                  ],
                  const SizedBox(height: 6),
                  Text(
                    date,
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
                Icon(Icons.history,
                    size: 56, color: AppColors.textSecondary),
                SizedBox(height: 8),
                Text(
                  'لا يوجد نشاط مسجل',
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
          const Text('تعذر تحميل السجل',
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
