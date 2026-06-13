import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/models/chat_group.dart';
import '../../../data/providers/providers.dart';
import '../../auth/auth_controller.dart';

final chatGroupsProvider = FutureProvider.autoDispose<List<ChatGroup>>((ref) {
  return ref.read(chatRepositoryProvider).listGroups();
});

class ChatGroupsScreen extends ConsumerStatefulWidget {
  const ChatGroupsScreen({super.key});

  @override
  ConsumerState<ChatGroupsScreen> createState() => _ChatGroupsScreenState();
}

class _ChatGroupsScreenState extends ConsumerState<ChatGroupsScreen> {
  StreamSubscription? _msgSub;
  StreamSubscription? _readSub;

  @override
  void initState() {
    super.initState();
    // Connect the realtime socket and refresh the list live whenever a message
    // or read receipt arrives (so the last message / unread badge update without
    // opening the chat).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final socket = ref.read(chatSocketProvider);
      socket.connect();
      _msgSub = socket.messages.listen((_) {
        if (mounted) {
          ref.invalidate(chatGroupsProvider);
          ref.invalidate(chatSummaryProvider);
        }
      });
      _readSub = socket.readEvents.listen((_) {
        if (mounted) ref.invalidate(chatGroupsProvider);
      });
    });
  }

  @override
  void dispose() {
    _msgSub?.cancel();
    _readSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(chatGroupsProvider);
    final isAdmin = ref.watch(authControllerProvider).user?.isAdmin == true;

    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: _ChatHeader(
        count: async.maybeWhen(
          data: (groups) => groups.length,
          orElse: () => null,
        ),
      ),
      floatingActionButton:
          isAdmin ? _CreateFab(onTap: () => context.push('/chats/new')) : null,
      body: async.when(
        loading: () => const Center(
          child: CircularProgressIndicator(color: AppColors.primary),
        ),
        error: (e, _) => _ErrorView(
          onRetry: () => ref.invalidate(chatGroupsProvider),
        ),
        data: (groups) {
          // Join every group room so realtime messages arrive.
          final socket = ref.read(chatSocketProvider);
          for (final g in groups) {
            socket.joinGroup(g.id);
          }
          if (groups.isEmpty) return _EmptyView(isAdmin: isAdmin);
          return RefreshIndicator(
            color: AppColors.primary,
            onRefresh: () async => ref.invalidate(chatGroupsProvider),
            child: ListView.builder(
              physics: const AlwaysScrollableScrollPhysics(
                parent: BouncingScrollPhysics(),
              ),
              padding: const EdgeInsetsDirectional.fromSTEB(16, 16, 16, 96),
              itemCount: groups.length,
              itemBuilder: (_, i) => Padding(
                padding: const EdgeInsetsDirectional.only(bottom: 12),
                child: _GroupCard(group: groups[i]),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Teal gradient header with a thin elevated shadow, a translucent icon chip,
/// and a live group-count subtitle.
class _ChatHeader extends StatelessWidget implements PreferredSizeWidget {
  final int? count;
  const _ChatHeader({this.count});

  @override
  Size get preferredSize => const Size.fromHeight(118);

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.of(context).padding.top;
    return Container(
      decoration: ShapeDecoration(
        // Solid teal to match every other AppBar across the app.
        color: AppColors.primary,
        shadows: AppColors.softShadow(opacity: 0.3, blur: 18, y: 6),
        // Identical curved bottom as every other header (CurvedHeaderShape).
        shape: const CurvedHeaderShape(),
      ),
      padding: EdgeInsetsDirectional.fromSTEB(20, topInset + 14, 20, 32),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.22),
              ),
            ),
            child: const Icon(
              Icons.forum_rounded,
              color: Colors.white,
              size: 23,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Text(
                  'المحادثات',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 21,
                    fontWeight: FontWeight.w800,
                    height: 1.1,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  count == null
                      ? 'جارٍ التحميل…'
                      : count == 0
                          ? 'لا توجد مجموعات'
                          : '$count ${count == 1 ? 'مجموعة' : 'مجموعات'}',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.78),
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    height: 1.1,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A single floating conversation card (Direction A — "Floating Cards"),
/// with a subtle top-to-bottom gloss lift on the card surface.
class _GroupCard extends StatelessWidget {
  final ChatGroup group;
  const _GroupCard({required this.group});

  String _timeLabel(DateTime? t) {
    if (t == null) return '';
    final now = DateTime.now();
    final sameDay =
        t.year == now.year && t.month == now.month && t.day == now.day;
    return sameDay
        ? DateFormat('h:mm a').format(t)
        : DateFormat('d/M').format(t);
  }

  @override
  Widget build(BuildContext context) {
    final unread = group.unreadCount > 0;
    final time = _timeLabel(group.lastMessageAt);

    return Container(
      decoration: BoxDecoration(
        // Subtle vertical gloss so the card reads as a raised surface.
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.white, Color(0xFFF5F9F8)],
        ),
        borderRadius: BorderRadius.circular(22),
        // Highlight unread cards with a faint primary ring for extra depth.
        border: unread
            ? Border.all(
                color: AppColors.primary.withValues(alpha: 0.18),
                width: 1.2,
              )
            : Border.all(color: AppColors.border.withValues(alpha: 0.6)),
        boxShadow: AppColors.softShadow(
          opacity: unread ? 0.16 : 0.1,
          blur: unread ? 22 : 18,
          y: 8,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          splashColor: AppColors.primary.withValues(alpha: 0.08),
          highlightColor: AppColors.primary.withValues(alpha: 0.05),
          onTap: () => context.push('/chats/${group.id}', extra: group.name),
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(16, 14, 16, 14),
            child: Row(
              children: [
                _Avatar(glow: unread),
                const SizedBox(width: 14),
                // Name + last message preview.
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        group.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 15.5,
                          fontWeight:
                              unread ? FontWeight.w800 : FontWeight.w700,
                          color: AppColors.textPrimary,
                          height: 1.2,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        group.lastMessageBody ?? 'لا توجد رسائل بعد',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: unread
                              ? AppColors.textPrimary
                              : AppColors.textSecondary,
                          fontWeight:
                              unread ? FontWeight.w700 : FontWeight.w500,
                          fontSize: 13,
                          height: 1.25,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                // Meta column: time on top, unread badge below.
                _MetaColumn(
                  time: time,
                  unreadCount: group.unreadCount,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Gradient-filled circle avatar with a lighter ring, an outer glow, and a
/// glossy top-half highlight that makes it read as a raised "coin". Shows a
/// default group icon (the chat is always a group).
class _Avatar extends StatelessWidget {
  final bool glow;
  const _Avatar({required this.glow});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 56,
      height: 56,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        // Outer glow tied to the teal theme; stronger when unread.
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: glow ? 0.38 : 0.22),
            blurRadius: glow ? 16 : 12,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Container(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: AppColors.primaryGradient,
          // Thin lighter ring around the gradient fill.
          border: Border.all(
            color: AppColors.primaryLight.withValues(alpha: 0.55),
            width: 2,
          ),
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            // Glossy top-half highlight -> raised coin specularity.
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.center,
                    colors: [
                      Colors.white.withValues(alpha: 0.28),
                      Colors.white.withValues(alpha: 0.0),
                    ],
                  ),
                ),
              ),
            ),
            const Icon(
              Icons.groups_rounded,
              color: Colors.white,
              size: 30,
            ),
          ],
        ),
      ),
    );
  }
}

/// Trailing meta: time label on top, a polished gradient unread pill below.
class _MetaColumn extends StatelessWidget {
  final String time;
  final int unreadCount;
  const _MetaColumn({required this.time, required this.unreadCount});

  @override
  Widget build(BuildContext context) {
    final unread = unreadCount > 0;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        if (time.isNotEmpty)
          Text(
            time,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: unread ? FontWeight.w700 : FontWeight.w600,
              color: unread ? AppColors.primary : AppColors.textSecondary,
            ),
          ),
        if (time.isNotEmpty && unread) const SizedBox(height: 8),
        if (unread)
          Container(
            padding: const EdgeInsetsDirectional.symmetric(
              horizontal: 8,
              vertical: 3,
            ),
            constraints: const BoxConstraints(minWidth: 24),
            decoration: BoxDecoration(
              gradient: AppColors.primaryGradient,
              borderRadius: BorderRadius.circular(13),
              boxShadow: [
                BoxShadow(
                  color: AppColors.primary.withValues(alpha: 0.45),
                  blurRadius: 8,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Text(
              unreadCount > 99 ? '99+' : '$unreadCount',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                height: 1.2,
              ),
            ),
          ),
      ],
    );
  }
}

/// Extra-tactile gradient FAB: layered shadows, a white ring, a glossy inner
/// highlight, and a white ink splash.
class _CreateFab extends StatelessWidget {
  final VoidCallback onTap;
  const _CreateFab({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 64,
      height: 64,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: AppColors.primaryGradient,
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.85),
          width: 1.5,
        ),
        boxShadow: [
          ...AppColors.softShadow(opacity: 0.4, blur: 18, y: 8),
          BoxShadow(
            color: AppColors.primaryDark.withValues(alpha: 0.45),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          customBorder: const CircleBorder(),
          splashColor: Colors.white.withValues(alpha: 0.2),
          highlightColor: Colors.white.withValues(alpha: 0.1),
          onTap: onTap,
          child: Stack(
            alignment: Alignment.center,
            children: [
              // Glossy inner top highlight.
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.center,
                      colors: [
                        Colors.white.withValues(alpha: 0.25),
                        Colors.white.withValues(alpha: 0.0),
                      ],
                    ),
                  ),
                ),
              ),
              const Icon(Icons.add_rounded, color: Colors.white, size: 32),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyView extends StatelessWidget {
  final bool isAdmin;
  const _EmptyView({required this.isAdmin});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // Elevated gradient medallion to match the floating aesthetic.
            Container(
              width: 96,
              height: 96,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: AppColors.primaryGradient,
                boxShadow: AppColors.softShadow(opacity: 0.3, blur: 24, y: 10),
                border: Border.all(
                  color: AppColors.primaryLight.withValues(alpha: 0.5),
                  width: 2.5,
                ),
              ),
              child: const Icon(
                Icons.forum_rounded,
                size: 44,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 22),
            Text(
              isAdmin ? 'لا توجد مجموعات بعد' : 'لا توجد محادثات بعد',
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              isAdmin
                  ? 'أنشئ أول مجموعة لبدء المحادثة'
                  : 'ستظهر محادثاتك هنا فور توفّرها',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 13.5,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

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
            Container(
              width: 96,
              height: 96,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.card,
                boxShadow: AppColors.softShadow(opacity: 0.14, blur: 22, y: 8),
                border: Border.all(
                  color: AppColors.danger.withValues(alpha: 0.25),
                  width: 2,
                ),
              ),
              child: const Icon(
                Icons.cloud_off_rounded,
                size: 42,
                color: AppColors.danger,
              ),
            ),
            const SizedBox(height: 22),
            const Text(
              'تعذّر تحميل المحادثات',
              style: TextStyle(
                fontSize: 16.5,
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
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 22),
            SizedBox(
              width: 200,
              child: ElevatedButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('إعادة المحاولة'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
