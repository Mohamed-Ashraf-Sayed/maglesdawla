import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../core/theme/app_theme.dart';
import '../../data/providers/providers.dart';
import '../../data/repositories/notifications_repository.dart';
import '../auth/auth_controller.dart';

class MainShell extends ConsumerWidget {
  final StatefulNavigationShell shell;
  const MainShell({super.key, required this.shell});

  // Each entry's `branch` field is the index of its StatefulShellBranch in
  // the router. The list is filtered per-user below in `_tabsFor`.
  static const _allTabs = [
    _TabItem(
      branch: 0,
      icon: Icons.groups_outlined,
      activeIcon: Icons.groups,
      label: 'الدليل',
    ),
    _TabItem(
      branch: 1,
      icon: Icons.badge_outlined,
      activeIcon: Icons.badge,
      label: 'الموظفون',
    ),
    _TabItem(
      branch: 2,
      icon: Icons.event_outlined,
      activeIcon: Icons.event,
      label: 'الأخبار',
      badgeKey: 'events',
    ),
    _TabItem(
      branch: 3,
      icon: Icons.description_outlined,
      activeIcon: Icons.description,
      label: 'التعاقدات',
      badgeKey: 'contracts',
    ),
    _TabItem(
      branch: 5,
      icon: Icons.forum_outlined,
      activeIcon: Icons.forum,
      label: 'المحادثات',
      badgeKey: 'chat',
    ),
    _TabItem(
      branch: 4,
      icon: Icons.person_outline,
      activeIcon: Icons.person,
      label: 'حسابي',
    ),
  ];

  /// EDITOR users only see events + contracts + profile.
  /// Everyone else (members + admins) sees the full bar.
  List<_TabItem> _tabsFor(WidgetRef ref) {
    final user = ref.read(authControllerProvider).user;
    var tabs = _allTabs;
    if (user?.isEditor == true) {
      tabs = tabs.where((t) => t.branch >= 2).toList();
    }
    // Chat tab shows only for admins, or members the admin added to a group.
    final isAdmin = user?.isAdmin == true;
    final hasGroups = ref.watch(chatSummaryProvider).maybeWhen(
          data: (s) => s.hasGroups,
          orElse: () => false,
        );
    if (!isAdmin && !hasGroups) {
      tabs = tabs.where((t) => t.branch != 5).toList();
    }
    return tabs;
  }

  void _onTabTapped(WidgetRef ref, String? badgeKey, int currentCount) {
    if (badgeKey == null || currentCount <= 0) return;
    final repo = ref.read(notificationsRepositoryProvider);
    Future<void> action;
    switch (badgeKey) {
      case 'events':
        action = repo.markAllRead(type: 'EVENT');
        break;
      case 'contracts':
        action = repo.markAllRead(type: 'CONTRACT');
        break;
      default:
        return;
    }
    action.then((_) {
      ref.invalidate(unreadCountProvider);
    }).catchError((_) {});
  }

  int _badgeFor(String? key, UnreadCounts counts, int chatUnread) {
    switch (key) {
      case 'events':
        return counts.events;
      case 'contracts':
        return counts.contracts;
      case 'chat':
        return chatUnread;
      default:
        return 0;
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final counts = ref.watch(unreadCountProvider).maybeWhen(
          data: (c) => c,
          orElse: () => const UnreadCounts(total: 0, byType: {}),
        );
    final chatUnread = ref.watch(chatSummaryProvider).maybeWhen(
          data: (s) => s.unread,
          orElse: () => 0,
        );
    return Scaffold(
      body: shell,
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(
          color: Colors.white,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.06),
              blurRadius: 24,
              offset: const Offset(0, -6),
            ),
          ],
        ),
        child: SafeArea(
          top: false,
          minimum: const EdgeInsets.only(bottom: 6),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 10, 8, 4),
            child: Builder(builder: (_) {
              final tabs = _tabsFor(ref);
              return Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: List.generate(tabs.length, (i) {
                  final t = tabs[i];
                  final selected = shell.currentIndex == t.branch;
                  final badgeCount = _badgeFor(t.badgeKey, counts, chatUnread);
                  return _NavTab(
                    item: t,
                    selected: selected,
                    badgeCount: badgeCount,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      shell.goBranch(
                        t.branch,
                        initialLocation: t.branch == shell.currentIndex,
                      );
                      _onTabTapped(ref, t.badgeKey, badgeCount);
                    },
                  );
                }),
              );
            }),
          ),
        ),
      ),
    );
  }
}

class _NavTab extends StatefulWidget {
  final _TabItem item;
  final bool selected;
  final int badgeCount;
  final VoidCallback onTap;
  const _NavTab({
    required this.item,
    required this.selected,
    required this.badgeCount,
    required this.onTap,
  });

  @override
  State<_NavTab> createState() => _NavTabState();
}

class _NavTabState extends State<_NavTab>
    with SingleTickerProviderStateMixin {
  late final AnimationController _bounceCtrl;
  late final Animation<double> _bounce;

  @override
  void initState() {
    super.initState();
    _bounceCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
    );
    // Mimics CSS iconBounce keyframes
    _bounce = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 0, end: -6), weight: 20),
      TweenSequenceItem(tween: Tween(begin: -6, end: 0), weight: 20),
      TweenSequenceItem(tween: Tween(begin: 0, end: -2), weight: 20),
      TweenSequenceItem(tween: Tween(begin: -2, end: 0), weight: 40),
    ]).animate(CurvedAnimation(parent: _bounceCtrl, curve: Curves.easeOut));
    if (widget.selected) _bounceCtrl.forward();
  }

  @override
  void didUpdateWidget(covariant _NavTab old) {
    super.didUpdateWidget(old);
    if (widget.selected && !old.selected) {
      _bounceCtrl.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _bounceCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final selected = widget.selected;
    final color = selected ? AppColors.primary : const Color(0xFF94A3B8);

    return Semantics(
      label: widget.item.label,
      selected: selected,
      button: true,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: widget.onTap,
          borderRadius: BorderRadius.circular(18),
          splashColor: AppColors.primary.withValues(alpha: 0.10),
          highlightColor: AppColors.primary.withValues(alpha: 0.04),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                Stack(
                  alignment: Alignment.center,
                  clipBehavior: Clip.none,
                  children: [
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 260),
                      curve: Curves.easeOutCubic,
                      width: selected ? 40 : 0,
                      height: 24,
                      decoration: BoxDecoration(
                        color: selected
                            ? AppColors.primary.withValues(alpha: 0.12)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    AnimatedBuilder(
                      animation: _bounce,
                      builder: (_, child) => Transform.translate(
                        offset: Offset(0, _bounce.value),
                        child: child,
                      ),
                      child: Icon(
                        selected ? widget.item.activeIcon : widget.item.icon,
                        size: 22,
                        color: color,
                      ),
                    ),
                    if (widget.badgeCount > 0)
                      PositionedDirectional(
                        top: -2,
                        end: 4,
                        child: _Badge(count: widget.badgeCount),
                      ),
                  ],
                ),
                const SizedBox(height: 5),
                AnimatedDefaultTextStyle(
                  duration: const Duration(milliseconds: 200),
                  style: GoogleFonts.cairo(
                    fontSize: 12,
                    height: 1.1,
                    letterSpacing: 0.1,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                    color: color,
                  ),
                  child: Text(
                    widget.item.label,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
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

class _Badge extends StatelessWidget {
  final int count;
  const _Badge({required this.count});

  @override
  Widget build(BuildContext context) {
    // Single-digit / dot style for counts ≤ 9, pill for larger
    final isSingle = count <= 9;
    final label = count > 99 ? '99+' : '$count';
    return Container(
      padding: isSingle
          ? EdgeInsets.zero
          : const EdgeInsets.symmetric(horizontal: 4),
      constraints: BoxConstraints(
        minWidth: isSingle ? 14 : 16,
        minHeight: 14,
      ),
      decoration: BoxDecoration(
        color: const Color(0xFFEF4444),
        borderRadius: BorderRadius.circular(7),
        border: Border.all(color: Colors.white, width: 1.5),
      ),
      alignment: Alignment.center,
      child: Text(
        label,
        textAlign: TextAlign.center,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 8.5,
          fontWeight: FontWeight.w900,
          height: 1.1,
          letterSpacing: -0.2,
        ),
      ),
    );
  }
}

class _TabItem {
  final int branch;
  final IconData icon;
  final IconData activeIcon;
  final String label;
  final String? badgeKey;
  const _TabItem({
    required this.branch,
    required this.icon,
    required this.activeIcon,
    required this.label,
    this.badgeKey,
  });
}
