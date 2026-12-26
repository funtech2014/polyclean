import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/notification_provider.dart';
import '../../models/notification_model.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_text_styles.dart';
import '../../widgets/shared_widgets.dart';

class UserNotificationsScreen extends StatelessWidget {
  const UserNotificationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context);
    final user = authProvider.currentUser;

    if (user == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final notifProvider = Provider.of<NotificationProvider>(
      context,
      listen: false,
    );

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text('Notifications', style: AppTextStyles.h3),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded),
          onPressed: () => Navigator.of(context).pop(),
        ),
        actions: [
          TextButton(
            onPressed: () async {
              try {
                await notifProvider.markAllAsRead(user.uid);
                if (context.mounted) {
                  AppSnackbar.showSuccess(
                    context,
                    'All notifications marked as read!',
                  );
                }
              } catch (e) {
                if (context.mounted) {
                  AppSnackbar.showError(context, 'Failed: $e');
                }
              }
            },
            child: Text(
              'Read all',
              style: AppTextStyles.bodyMediumPrimary.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        child: StreamBuilder<List<NotificationModel>>(
          stream: notifProvider.streamNotifications(user.uid),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Padding(
                padding: EdgeInsets.all(AppSpacing.screenHorizontalPadding),
                child: LoadingSkeleton(count: 4, height: 80),
              );
            }

            final notifications = snapshot.data ?? [];
            if (notifications.isEmpty) {
              return const EmptyState(
                icon: Icons.notifications_none_rounded,
                headline: 'All caught up!',
                description:
                    'You have no new messages or announcements. We\'ll alert you here when there are updates.',
              );
            }

            return ListView.builder(
              itemCount: notifications.length,
              padding: const EdgeInsets.all(AppSpacing.screenHorizontalPadding),
              itemBuilder: (context, index) {
                final notif = notifications[index];
                final formattedDate = DateFormat(
                  'MMM dd, yyyy · hh:mm a',
                ).format(notif.createdAt);

                return Dismissible(
                  key: Key(notif.notificationId),
                  direction: DismissDirection.endToStart,
                  background: Container(
                    padding: const EdgeInsets.only(right: 20),
                    alignment: Alignment.centerRight,
                    color: AppColors.danger,
                    child: const Icon(
                      Icons.delete_outline,
                      color: Colors.white,
                      size: 28,
                    ),
                  ),
                  onDismissed: (_) {
                    notifProvider.deleteNotification(
                      user.uid,
                      notif.notificationId,
                    );
                    AppSnackbar.showSuccess(context, 'Alert dismissed');
                  },
                  child: Padding(
                    padding: const EdgeInsets.only(
                      bottom: AppSpacing.cardVerticalGap,
                    ),
                    child: AppCard(
                      padding: const EdgeInsets.all(12),
                      onTap: () {
                        if (!notif.isRead) {
                          notifProvider.markAsRead(
                            user.uid,
                            notif.notificationId,
                          );
                        }
                      },
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Custom color coded icon for notification category
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: notif.type.toLowerCase() == 'broadcast'
                                  ? AppColors.accentPurpleSurface
                                  : (notif.type.toLowerCase() == 'resolved'
                                        ? AppColors.getStatusSurfaceColor(
                                            'resolved',
                                          )
                                        : AppColors.getStatusSurfaceColor(
                                            'in_progress',
                                          )),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              notif.type.toLowerCase() == 'broadcast'
                                  ? Icons.campaign_outlined
                                  : (notif.type.toLowerCase() == 'resolved'
                                        ? Icons.check_circle_outline
                                        : Icons.notifications_active_outlined),
                              color: notif.type.toLowerCase() == 'broadcast'
                                  ? AppColors.accentPurple
                                  : (notif.type.toLowerCase() == 'resolved'
                                        ? AppColors.success
                                        : AppColors.primary),
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      child: Text(
                                        notif.title,
                                        style: AppTextStyles.bodyLarge.copyWith(
                                          fontWeight: notif.isRead
                                              ? FontWeight.normal
                                              : FontWeight.bold,
                                          color: AppColors.ink,
                                        ),
                                      ),
                                    ),
                                    if (!notif.isRead)
                                      Container(
                                        width: 8,
                                        height: 8,
                                        decoration: const BoxDecoration(
                                          color: AppColors.danger,
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  notif.body,
                                  style: AppTextStyles.bodyMedium.copyWith(
                                    color: notif.isRead
                                        ? AppColors.muted
                                        : AppColors.body,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  formattedDate,
                                  style: AppTextStyles.bodyMediumMuted.copyWith(
                                    fontSize: AppColors.sizeEyebrow,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}
