import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/models/event.dart';
import '../../../data/providers/providers.dart';
import '../../../shared/widgets/app_snackbar.dart';
import '../../../shared/widgets/auth_image.dart';
import '../../auth/auth_controller.dart';
import 'events_screen.dart';

final eventDetailProvider =
    FutureProvider.autoDispose.family<ClubEvent, String>((ref, id) {
  return ref.read(eventsRepositoryProvider).getOne(id);
});

class EventDetailScreen extends ConsumerWidget {
  final String eventId;
  const EventDetailScreen({super.key, required this.eventId});

  Future<void> _confirmDelete(BuildContext context, WidgetRef ref, ClubEvent event) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف'),
        content: const Text('هل أنت متأكد من حذف هذا الحدث؟'),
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
      await ref.read(eventsRepositoryProvider).remove(event.id);
      ref.invalidate(eventsListProvider);
      if (context.mounted) {
        AppSnackbar.success(context, 'تم الحذف');
        context.pop();
      }
    } catch (_) {
      if (context.mounted) {
        AppSnackbar.error(context, 'فشل الحذف');
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(eventDetailProvider(eventId));
    final isAdmin = ref.watch(authControllerProvider).user?.canManageContent == true;
    return Scaffold(
      appBar: AppBar(
        title: const Text('التفاصيل'),
        // Flat header: the teal hero panel continues right below the AppBar,
        // so the global curved shape would cut the two apart.
        shape: const RoundedRectangleBorder(),
        elevation: 0,
        scrolledUnderElevation: 0,
        actions: [
          if (isAdmin && async.value != null)
            PopupMenuButton<String>(
              icon: const Icon(Icons.more_vert),
              onSelected: (v) async {
                final event = async.value!;
                if (v == 'edit') {
                  await context.push('/events/${event.id}/edit', extra: event);
                  ref.invalidate(eventDetailProvider(eventId));
                  ref.invalidate(eventsListProvider);
                } else if (v == 'delete') {
                  _confirmDelete(context, ref, event);
                }
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'edit', child: Row(children: [Icon(Icons.edit_outlined, size: 18), SizedBox(width: 8), Text('تعديل')])),
                PopupMenuItem(value: 'delete', child: Row(children: [Icon(Icons.delete_outline, size: 18, color: Colors.red), SizedBox(width: 8), Text('حذف', style: TextStyle(color: Colors.red))])),
              ],
            ),
        ],
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, __) => Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline, size: 56, color: AppColors.textSecondary),
              const SizedBox(height: 12),
              const Text('تعذر تحميل البيانات'),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                icon: const Icon(Icons.refresh),
                label: const Text('إعادة المحاولة'),
                onPressed: () => ref.invalidate(eventDetailProvider(eventId)),
              ),
            ],
          ),
        ),
        data: (event) => _buildBody(context, event),
      ),
    );
  }

  Widget _buildBody(BuildContext context, ClubEvent event) {
    final hasImage = event.imageUrl != null && event.imageUrl!.isNotEmpty;
    final isPast = event.isPast;

    return ListView(
      padding: EdgeInsets.zero,
      children: [
        // Hero header
        _Hero(event: event, hasImage: hasImage, isPast: isPast),

        // Content
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Date/Location info card
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.05),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    if (event.startsAt != null)
                      _InfoTile(
                        icon: Icons.event_outlined,
                        label: 'بداية المناسبة',
                        value: DateFormat('EEEE، dd MMMM yyyy', 'ar')
                            .format(event.startsAt!),
                        subValue:
                            DateFormat('hh:mm a', 'ar').format(event.startsAt!),
                      )
                    else
                      _InfoTile(
                        icon: Icons.article_outlined,
                        label: 'تاريخ النشر',
                        value: DateFormat('EEEE، dd MMMM yyyy', 'ar')
                            .format(event.createdAt),
                      ),
                    if (event.endsAt != null) ...[
                      const Divider(height: 24),
                      _InfoTile(
                        icon: Icons.event_busy_outlined,
                        label: 'نهاية المناسبة',
                        value: DateFormat('EEEE، dd MMMM yyyy', 'ar').format(event.endsAt!),
                        subValue: DateFormat('hh:mm a', 'ar').format(event.endsAt!),
                      ),
                    ],
                    if (event.location != null && event.location!.isNotEmpty) ...[
                      const Divider(height: 24),
                      _InfoTile(
                        icon: Icons.location_on_outlined,
                        label: 'المكان',
                        value: event.location!,
                      ),
                    ],
                  ],
                ),
              ),

              if (event.description != null && event.description!.isNotEmpty) ...[
                const SizedBox(height: 20),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.05),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: AppColors.primary.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Icon(Icons.description_outlined,
                                size: 18, color: AppColors.primary),
                          ),
                          const SizedBox(width: 8),
                          const Text(
                            'التفاصيل',
                            style: TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 15,
                              color: AppColors.primary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        event.description!,
                        style: const TextStyle(
                          fontSize: 14,
                          height: 1.8,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 16),
            ],
          ),
        ),
      ],
    );
  }
}

class _Hero extends StatelessWidget {
  final ClubEvent event;
  final bool hasImage;
  final bool isPast;
  const _Hero({required this.event, required this.hasImage, required this.isPast});

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        // Background
        Container(
          height: hasImage ? 240 : 180,
          decoration: hasImage
              ? null
              : const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topRight,
                    end: Alignment.bottomLeft,
                    colors: [AppColors.primary, AppColors.primaryDark],
                  ),
                ),
          child: hasImage
              ? Stack(
                  fit: StackFit.expand,
                  children: [
                    AuthImage(url: event.imageUrl!, fit: BoxFit.cover),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.transparent,
                            Colors.black.withValues(alpha: 0.7),
                          ],
                          stops: const [0.4, 1.0],
                        ),
                      ),
                    ),
                  ],
                )
              : null,
        ),

        // Decorative pattern (only when no image)
        if (!hasImage)
          Positioned(
            top: -40,
            left: -40,
            child: Container(
              width: 180,
              height: 180,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.06),
              ),
            ),
          ),
        if (!hasImage)
          Positioned(
            bottom: -60,
            right: -20,
            child: Container(
              width: 140,
              height: 140,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.05),
              ),
            ),
          ),

        // Content overlay
        Positioned.fill(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: isPast
                            ? Colors.white.withValues(alpha: 0.2)
                            : AppColors.accent,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        isPast ? 'انتهى' : 'قادم',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w900,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                    if (event.category != null && event.category!.isNotEmpty) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          event.category!,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  event.title,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                    height: 1.4,
                  ),
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _InfoTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final String? subValue;
  const _InfoTile({
    required this.icon,
    required this.label,
    required this.value,
    this.subValue,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: AppColors.primary.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 20, color: AppColors.primary),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontSize: 11,
                  color: AppColors.textSecondary,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  height: 1.4,
                ),
              ),
              if (subValue != null) ...[
                const SizedBox(height: 2),
                Text(
                  subValue!,
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
