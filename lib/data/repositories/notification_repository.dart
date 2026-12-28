import '../models/app_notification.dart';
import '../models/user_profile.dart';

abstract class NotificationRepository {
  Future<List<AppNotification>> getNotificationsFor(UserProfile profile);

  Future<void> markNotificationRead(String notificationId);

  Future<void> markAllNotificationsRead(UserProfile profile);
}
