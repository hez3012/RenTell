import '../../data/models/billing.dart';
import '../../data/models/move_out_request.dart';
import '../../data/models/occupancy_group.dart';
import '../../data/models/occupancy_member.dart';
import '../../data/models/room_condition.dart';
import '../../data/models/user_profile.dart';
import '../../data/repositories/billing_repository.dart';
import '../../data/repositories/occupancy_repository.dart';
import '../../data/repositories/room_condition_repository.dart';
import 'local_notification_service.dart';

/// Rebuilds on-device schedules whenever a tenant signs in / restores session.
/// Best-effort: local notification failures never block the app.
class NotificationSyncService {
  NotificationSyncService({
    required LocalNotificationService localNotifications,
    required OccupancyRepository occupancyRepository,
    required BillingRepository billingRepository,
    required RoomConditionRepository roomConditionRepository,
  }) : _local = localNotifications,
       _occupancyRepo = occupancyRepository,
       _billingRepo = billingRepository,
       _conditionRepo = roomConditionRepository;

  final LocalNotificationService _local;
  final OccupancyRepository _occupancyRepo;
  final BillingRepository _billingRepo;
  final RoomConditionRepository _conditionRepo;

  Future<void> syncFor(UserProfile profile) async {
    try {
      await _local.cancelAllPending();
      if (!profile.isTenant) return;
      final OccupancyGroup? group = await _occupancyRepo
          .getActiveGroupForTenant(profile.id);
      if (group == null) return;
      final List<OccupancyMember> members = await _occupancyRepo
          .getMembersForGroup(group.id);
      OccupancyMember? viewer;
      for (final OccupancyMember member in members) {
        if (member.tenantProfileId == profile.id && member.isActive) {
          viewer = member;
          break;
        }
      }
      final DateTime now = DateTime.now();

      // ---- Payment due-date + 7-day overdue local reminders (09:00 PHT) ----
      final List<BillingPeriod> periods = await _billingRepo.getPeriodsForGroup(
        group.id,
      );
      for (final BillingPeriod period in periods) {
        if (period.balanceCentavos <= 0) continue;
        final DateTime dueMorning = DateTime(
          period.dueDate.year,
          period.dueDate.month,
          period.dueDate.day,
          9,
        );
        if (dueMorning.isAfter(now)) {
          await _local.scheduleAt(
            id: _stableId('pay-due-${period.id}'),
            when: dueMorning,
            title: 'RenTell payment reminder',
            body: 'A shared household payment is due today. Open RenTell to review the ledger.',
            payload: '/tenant/payments/${period.id}',
          );
        }
        for (int i = 0; i < 7; i++) {
          final DateTime overdueDay = DateTime(
            period.dueDate.year,
            period.dueDate.month,
            period.dueDate.day + 1 + i,
            9,
          );
          if (!overdueDay.isAfter(now)) continue;
          await _local.scheduleAt(
            id: _stableId('pay-overdue-${period.id}-$i'),
            when: overdueDay,
            title: 'RenTell payment reminder',
            body: 'Your household has an outstanding balance. Open RenTell to review the shared ledger.',
            payload: '/tenant/payments/${period.id}',
          );
        }
      }

      // ---- Room-condition D+3 / D+7 reminders (Designated Tenant only) ----
      final RoomConditionRecord? condition = await _conditionRepo
          .getInitialRecordForGroup(group.id);
      if (condition != null &&
          condition.status == RoomConditionStatus.awaitingAcknowledgment &&
          condition.publishedAt != null &&
          viewer?.membershipType == MemberType.designated) {
        for (final int offset in <int>[3, 7]) {
          final DateTime published = condition.publishedAt!;
          final DateTime when = DateTime(
            published.year,
            published.month,
            published.day + offset,
            9,
          );
          if (!when.isAfter(now)) continue;
          await _local.scheduleAt(
            id: _stableId('condition-${condition.id}-$offset'),
            when: when,
            title: 'RenTell room condition reminder',
            body: 'Please review and acknowledge your room condition record in RenTell.',
            payload: '/tenant/room-condition',
          );
        }
      }

      // ---- Move-out schedule acknowledgment reminder (1 day before) ----
      final List<MoveOutRequest> requests = await _occupancyRepo
          .getMoveOutRequestsForTenant(
            groupId: group.id,
            tenantProfileId: profile.id,
          );
      for (final MoveOutRequest request in requests) {
        if (request.status == MoveOutStatus.approvedScheduled &&
            request.acknowledgedAt == null) {
          final DateTime effective = request.effectiveDepartureAt;
          final DateTime remindAt = DateTime(
            effective.year,
            effective.month,
            effective.day - 1,
            9,
          );
          if (!remindAt.isAfter(now)) continue;
          await _local.scheduleAt(
            id: _stableId('moveout-${request.id}'),
            when: remindAt,
            title: 'RenTell move-out schedule',
            body: 'Please review and acknowledge your approved move-out schedule in RenTell.',
            payload: '/tenant/move-out/${request.id}',
          );
        }
      }
    } catch (_) {
      // Local scheduling is best-effort; never break login or app startup.
    }
  }

  int _stableId(String key) {
    int hash = 0;
    for (final int unit in key.codeUnits) {
      hash = ((hash * 31) + unit) & 0x7fffffff;
    }
    return 1000 + (hash % 2000000000);
  }
}
