import 'package:supabase_flutter/supabase_flutter.dart';

import '../../models/app_notification.dart';
import '../../models/user_profile.dart';
import '../notification_repository.dart';
import '../repository_exception.dart';
import 'supabase_mappers.dart';

class SupabaseNotificationRepository implements NotificationRepository {
  SupabaseNotificationRepository(this._client);

  final SupabaseClient _client;

  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on PostgrestException catch (error) {
      throw RepositoryException(error.message);
    }
  }

  @override
  Future<List<AppNotification>> getNotificationsFor(UserProfile profile) {
    return _guard(() async {
      final dynamic raw = await _client
          .from('notifications')
          .select()
          .eq('recipient_id', profile.id)
          .order('created_at', ascending: false);
      return listOfMaps(raw).map(notificationFromMap).toList();
    });
  }

  @override
  Future<void> markNotificationRead(String notificationId) {
    return _guard(() async {
      await _client.rpc(
        'mark_notification_read',
        params: <String, dynamic>{'p_notification_id': notificationId},
      );
    });
  }

  @override
  Future<void> markAllNotificationsRead(UserProfile profile) {
    return _guard(() async {
      await _client.rpc('mark_all_notifications_read');
    });
  }
}
