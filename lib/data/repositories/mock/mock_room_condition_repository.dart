import '../../models/occupancy_group.dart';
import '../../models/occupancy_member.dart';
import '../../models/room_condition.dart';
import '../repository_exception.dart';
import '../room_condition_repository.dart';
import 'mock_database.dart';

class MockRoomConditionRepository implements RoomConditionRepository {
  MockRoomConditionRepository(this._db);

  final MockDatabase _db;

  Future<void> _delay([int milliseconds = 250]) =>
      Future<void>.delayed(Duration(milliseconds: milliseconds));

  @override
  Future<RoomConditionRecord?> getInitialRecordForGroup(String groupId) async {
    for (final RoomConditionRecord record in _db.conditionRecords) {
      if (record.groupId == groupId) return record;
    }
    return null;
  }

  @override
  Future<List<RoomConditionRecord>> getRecordsForOwner(String ownerId) async {
    final List<String> groupIds = _db.groupIdsForOwner(ownerId);
    return _db.conditionRecords
        .where((RoomConditionRecord r) => groupIds.contains(r.groupId))
        .toList();
  }

  @override
  Future<RoomConditionRecord?> getRecordById(String recordId) async {
    for (final RoomConditionRecord record in _db.conditionRecords) {
      if (record.id == recordId) return record;
    }
    return null;
  }

  @override
  Future<List<RoomConditionItem>> getItemsForRecord(String recordId) async {
    return _db.conditionItems
        .where((RoomConditionItem i) => i.recordId == recordId)
        .toList();
  }

  @override
  Future<RoomConditionRecord> saveRecord({
    String? recordId,
    required String groupId,
    String? generalNotes,
    required List<RoomConditionItem> items,
  }) async {
    await _delay(350);
    if (items.length > 50) {
      throw const RepositoryException(
        'A room condition record can contain at most 50 items.',
      );
    }
    for (final RoomConditionItem item in items) {
      if (item.itemName.trim().isEmpty) {
        throw const RepositoryException('Every item needs a name.');
      }
    }

    final DateTime now = DateTime.now();
    String resolvedRecordId;
    int recordIndex;

    if (recordId == null) {
      final OccupancyGroup? group = _findGroup(groupId);
      if (group == null ||
          (group.status != OccupancyStatus.setup &&
              group.status != OccupancyStatus.active)) {
        throw const RepositoryException(
          'Room condition records can only be created for setup or active groups.',
        );
      }
      final bool alreadyExists = _db.conditionRecords.any(
        (RoomConditionRecord r) => r.groupId == groupId,
      );
      if (alreadyExists) {
        throw const RepositoryException(
          'This occupancy group already has an initial room condition record.',
        );
      }
      resolvedRecordId = 'rc-${now.microsecondsSinceEpoch}';
      final RoomConditionRecord record = RoomConditionRecord(
        id: resolvedRecordId,
        groupId: group.id,
        groupName: group.groupName,
        roomLabel: group.roomLabel,
        status: RoomConditionStatus.draft,
        itemCount: items.length,
        generalNotes: _clean(generalNotes),
      );
      _db.conditionRecords.add(record);
      recordIndex = _db.conditionRecords.length - 1;
    } else {
      recordIndex = _db.conditionRecords.indexWhere(
        (RoomConditionRecord r) => r.id == recordId,
      );
      if (recordIndex == -1) {
        throw const RepositoryException(
          'Room condition record no longer exists.',
        );
      }
      final RoomConditionRecord existing = _db.conditionRecords[recordIndex];
      if (existing.status != RoomConditionStatus.draft &&
          existing.status != RoomConditionStatus.awaitingAcknowledgment) {
        throw const RepositoryException(
          'Acknowledged or closed room condition records are locked.',
        );
      }
      resolvedRecordId = existing.id;
      _db.conditionRecords[recordIndex] = existing.copyWith(
        itemCount: items.length,
        generalNotes: _clean(generalNotes),
      );
    }

    _db.conditionItems.removeWhere(
      (RoomConditionItem i) => i.recordId == resolvedRecordId,
    );
    for (int i = 0; i < items.length; i++) {
      final RoomConditionItem item = items[i];
      _db.conditionItems.add(
        RoomConditionItem(
          id: 'rci-${now.microsecondsSinceEpoch}-$i',
          recordId: resolvedRecordId,
          itemName: item.itemName.trim(),
          condition: item.condition,
          notes: _clean(item.notes),
        ),
      );
    }
    return _db.conditionRecords[recordIndex];
  }

  @override
  Future<RoomConditionRecord> publishRecord(String recordId) async {
    await _delay(350);
    final int index = _db.conditionRecords.indexWhere(
      (RoomConditionRecord r) => r.id == recordId,
    );
    if (index == -1) {
      throw const RepositoryException(
        'Room condition record no longer exists.',
      );
    }
    final RoomConditionRecord record = _db.conditionRecords[index];
    if (record.status != RoomConditionStatus.draft) {
      throw const RepositoryException(
        'Only a draft room condition record can be published.',
      );
    }
    final int count = _db.conditionItems
        .where((RoomConditionItem i) => i.recordId == recordId)
        .length;
    if (count == 0) {
      throw const RepositoryException(
        'Add at least one item before publishing the room condition record.',
      );
    }
    final RoomConditionRecord updated = record.copyWith(
      status: RoomConditionStatus.awaitingAcknowledgment,
      itemCount: count,
      publishedAt: DateTime.now(),
    );
    _db.conditionRecords[index] = updated;
    return updated;
  }

  @override
  Future<RoomConditionRecord> acknowledgeRecord({
    required String recordId,
    required String tenantProfileId,
    String? note,
  }) async {
    await _delay(350);
    final int index = _db.conditionRecords.indexWhere(
      (RoomConditionRecord r) => r.id == recordId,
    );
    if (index == -1) {
      throw const RepositoryException(
        'Room condition record no longer exists.',
      );
    }
    final RoomConditionRecord record = _db.conditionRecords[index];
    if (record.status == RoomConditionStatus.draft) {
      throw const RepositoryException(
        'This room condition record has not been published yet.',
      );
    }
    if (record.status == RoomConditionStatus.acknowledged) {
      throw const RepositoryException(
        'This room condition record has already been acknowledged.',
      );
    }
    if (record.status == RoomConditionStatus.unacknowledgedClosed) {
      throw const RepositoryException(
        'The occupancy group is closed; this record can no longer be acknowledged.',
      );
    }
    final bool isActiveDesignated = _db.members.any(
      (OccupancyMember m) =>
          m.groupId == record.groupId &&
          m.tenantProfileId == tenantProfileId &&
          m.isActive &&
          m.membershipType == MemberType.designated,
    );
    if (!isActiveDesignated) {
      throw const RepositoryException(
        'Only the active Designated Tenant can acknowledge this room condition record.',
      );
    }
    final String cleanedNote = (note ?? '').trim();
    if (cleanedNote.length > 300) {
      throw const RepositoryException(
        'The acknowledgment note must be 300 characters or fewer.',
      );
    }
    final RoomConditionRecord updated = record.copyWith(
      status: RoomConditionStatus.acknowledged,
      acknowledgedAt: DateTime.now(),
      tenantNote: cleanedNote.isEmpty ? null : cleanedNote,
    );
    _db.conditionRecords[index] = updated;
    return updated;
  }

  OccupancyGroup? _findGroup(String groupId) {
    for (final OccupancyGroup group in _db.groups) {
      if (group.id == groupId) return group;
    }
    return null;
  }

  String? _clean(String? value) {
    final String trimmed = (value ?? '').trim();
    return trimmed.isEmpty ? null : trimmed;
  }
}
