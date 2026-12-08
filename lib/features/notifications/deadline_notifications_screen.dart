import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/constants/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../models/deadline_notification.dart';
import '../../shared/widgets/responsive_layout.dart';
import '../../shared/widgets/status_badge.dart';
import '../../shared/widgets/custom_button.dart';
import '../auth/auth_controller.dart';
import '../scholarships/scholarship_list_screen.dart';
import 'deadline_notification_service.dart';

final notificationsProvider = FutureProvider.autoDispose<List<DeadlineNotification>>((ref) async {
  final user = ref.watch(authProvider).user;
  final programs = await ref.watch(scholarshipListProvider.future);
  if (user == null) return [];
  return await DeadlineNotificationService.instance.buildNotifications(
    userId: user.id,
    programs: programs,
  );
});

class DeadlineNotificationsScreen extends ConsumerWidget {
  const DeadlineNotificationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authProvider).user;
    final notifAsync = ref.watch(notificationsProvider);

    return ResponsiveLayout(
      currentRoute: '/notifications',
      user: user,
      title: 'Notifikasi Tenggat Waktu Beasiswa',
      onLogout: () {
        ref.read(authProvider.notifier).signOut();
        context.go('/login');
      },
      actions: [
        notifAsync.maybeWhen(
          data: (items) => items.any((n) => !n.isRead)
              ? TextButton.icon(
                  onPressed: () async {
                    if (user == null) return;
                    await DeadlineNotificationService.instance.markAllAsRead(user.id, items);
                    ref.invalidate(notificationsProvider);
                  },
                  icon: const Icon(Icons.done_all, size: 18),
                  label: const Text('Tandai Semua Dibaca'),
                )
              : const SizedBox.shrink(),
          orElse: () => const SizedBox.shrink(),
        ),
      ],
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: const [
                    Icon(Icons.notifications_active_outlined, color: AppColors.primary, size: 28),
                    SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Pemantauan Tenggat Waktu Otomatis',
                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'Pengingat dikirim sekali per jendela waktu (H-7, H-3, H-1, Hari Ini) untuk mencegah notifikasi berulang, serta menandai program yang sudah berakhir.',
                            style: TextStyle(fontSize: 12, color: AppColors.textMuted),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            notifAsync.when(
              loading: () => const Center(child: Padding(padding: EdgeInsets.all(40), child: CircularProgressIndicator())),
              error: (err, _) => Center(child: Text('Gagal memuat notifikasi: $err')),
              data: (items) {
                if (items.isEmpty) {
                  return const Card(
                    child: Padding(
                      padding: EdgeInsets.all(32),
                      child: Center(
                        child: Text('Tidak ada tenggat waktu mendesak dalam 7 hari ke depan.'),
                      ),
                    ),
                  );
                }

                return ListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: items.length,
                  itemBuilder: (context, index) {
                    final item = items[index];
                    return Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      child: Container(
                        decoration: BoxDecoration(
                          color: item.isRead ? Colors.white : AppColors.primaryLight.withValues(alpha: 0.45),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        padding: const EdgeInsets.all(18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                    item.title,
                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                                  ),
                                ),
                                StatusBadge(
                                  label: item.isExpired ? 'Ditutup / Berakhir' : 'Aktif',
                                  type: item.isExpired ? BadgeType.danger : BadgeType.warning,
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(item.message, style: const TextStyle(fontSize: 13)),
                            const SizedBox(height: 8),
                            Text(
                              'Batas Waktu: ${AppFormatters.date(item.deadline)}',
                              style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
                            ),
                            const SizedBox(height: 12),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                if (!item.isRead)
                                  TextButton(
                                    onPressed: () async {
                                      if (user == null) return;
                                      await DeadlineNotificationService.instance.markAsRead(user.id, item.key);
                                      ref.invalidate(notificationsProvider);
                                    },
                                    child: const Text('Tandai Dibaca'),
                                  ),
                                const SizedBox(width: 8),
                                CustomButton(
                                  label: 'Lihat Detail Program',
                                  variant: ButtonVariant.outline,
                                  onPressed: () => context.go('/scholarship-detail/${item.scholarshipId}'),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
