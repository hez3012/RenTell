import '../../models/app_notification.dart';
import '../../models/user_profile.dart';
import '../notification_repository.dart';
import 'mock_database.dart';

class MockNotificationRepository implements NotificationRepository {
  MockNotificationRepository(this._db);

  final MockDatabase _db;

  @override
  Future<List<AppNotification>> getNotificationsFor(UserProfile profile) async {
    return profile.isOwner
        ? List<AppNotification>.of(_db.ownerNotifications)
        : List<AppNotification>.of(_db.tenantNotifications);
  }
}
