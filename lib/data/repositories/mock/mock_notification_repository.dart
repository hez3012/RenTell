import '../../models/app_notification.dart';
import '../../models/user_profile.dart';
import '../notification_repository.dart';
import 'mock_database.dart';

class MockNotificationRepository implements NotificationRepository {
  MockNotificationRepository(this._db);

  final MockDatabase _db;

  Future<void> _delay([int milliseconds = 100]) =>
      Future<void>.delayed(Duration(milliseconds: milliseconds));

  @override
  Future<List<AppNotification>> getNotificationsFor(UserProfile profile) async {
    return profile.isOwner
        ? List<AppNotification>.of(_db.ownerNotifications)
        : List<AppNotification>.of(_db.tenantNotifications);
  }

  @override
  Future<void> markNotificationRead(String notificationId) async {
    await _delay(60);
    for (final List<AppNotification> list in <List<AppNotification>>[
      _db.ownerNotifications,
      _db.tenantNotifications,
    ]) {
      final int index = list.indexWhere(
        (AppNotification n) => n.id == notificationId,
      );
      if (index != -1 && !list[index].isRead) {
        list[index] = list[index].copyWith(isRead: true);
      }
    }
  }

  @override
  Future<void> markAllNotificationsRead(UserProfile profile) async {
    await _delay(100);
    final List<AppNotification> list = profile.isOwner
        ? _db.ownerNotifications
        : _db.tenantNotifications;
    for (int i = 0; i < list.length; i++) {
      if (!list[i].isRead) {
        list[i] = list[i].copyWith(isRead: true);
      }
    }
  }
}
