import '../../models/incident.dart';
import '../../models/occupancy_group.dart';
import '../../models/room.dart';
import '../incident_repository.dart';
import '../repository_exception.dart';
import 'mock_database.dart';

class MockIncidentRepository implements IncidentRepository {
  MockIncidentRepository(this._db);

  final MockDatabase _db;

  Future<void> _delay([int milliseconds = 250]) =>
      Future<void>.delayed(Duration(milliseconds: milliseconds));

  @override
  Future<List<IncidentReport>> getIncidentsForOwner(String ownerId) async {
    final List<String> ids = _db.groupIdsForOwner(ownerId);
    final List<IncidentReport> items =
        _db.incidents
            .where((IncidentReport r) => ids.contains(r.groupId))
            .toList()
          ..sort(
            (IncidentReport a, IncidentReport b) =>
                b.reportedAt.compareTo(a.reportedAt),
          );
    return items;
  }

  @override
  Future<List<IncidentReport>> getIncidentsForGroup(String groupId) async {
    final List<IncidentReport> items =
        _db.incidents.where((IncidentReport r) => r.groupId == groupId).toList()
          ..sort(
            (IncidentReport a, IncidentReport b) =>
                b.reportedAt.compareTo(a.reportedAt),
          );
    return items;
  }

  @override
  Future<IncidentReport?> getIncidentById(String incidentId) async {
    for (final IncidentReport report in _db.incidents) {
      if (report.id == incidentId) return report;
    }
    return null;
  }

  @override
  Future<List<IncidentHistoryEntry>> getHistoryForIncident(
    String incidentId,
  ) async {
    return _db.incidentHistory
        .where((IncidentHistoryEntry e) => e.incidentId == incidentId)
        .toList()
      ..sort(
        (IncidentHistoryEntry a, IncidentHistoryEntry b) =>
            a.changedAt.compareTo(b.changedAt),
      );
  }

  @override
  Future<IncidentReport> createIncident({
    required String groupId,
    required IncidentCategory category,
    String? otherCategoryDetails,
    String? locationArea,
    required String description,
    required String reportedByName,
  }) async {
    await _delay(350);
    final OccupancyGroup? group = _findGroup(groupId);
    if (group == null || group.status != OccupancyStatus.active) {
      throw const RepositoryException(
        'Incident reports can only be created for active occupancy groups.',
      );
    }
    final String trimmedDescription = description.trim();
    if (trimmedDescription.isEmpty || trimmedDescription.length > 1000) {
      throw const RepositoryException(
        'Description is required and must be 1–1000 characters.',
      );
    }
    String? otherDetails = (otherCategoryDetails ?? '').trim();
    if (category == IncidentCategory.other) {
      if (otherDetails.isEmpty) {
        throw const RepositoryException('Please specify the other concern.');
      }
    } else {
      otherDetails = null;
    }
    final String? location = (locationArea ?? '').trim().isEmpty
        ? null
        : locationArea!.trim();
    final Room? room = _findRoom(group.roomId);
    final DateTime now = DateTime.now();
    final IncidentReport report = IncidentReport(
      id: 'inc-${now.microsecondsSinceEpoch}',
      groupId: group.id,
      groupName: group.groupName,
      roomLabel: room?.label ?? group.roomLabel,
      category: category,
      status: IncidentStatus.submitted,
      description: trimmedDescription,
      reportedBy: reportedByName,
      reportedAt: now,
      locationArea: location,
      otherCategoryDetails: otherDetails,
    );
    _db.incidents.add(report);
    _db.incidentHistory.add(
      IncidentHistoryEntry(
        id: 'ih-${now.microsecondsSinceEpoch}',
        incidentId: report.id,
        toStatus: IncidentStatus.submitted,
        changedBy: reportedByName,
        changedAt: now,
        note: 'Report submitted.',
      ),
    );
    return report;
  }

  @override
  Future<IncidentReport> updateIncidentStatus({
    required String incidentId,
    required IncidentStatus newStatus,
    String? note,
    String? resolutionDetails,
  }) async {
    await _delay(350);
    final int index = _db.incidents.indexWhere(
      (IncidentReport r) => r.id == incidentId,
    );
    if (index == -1) {
      throw const RepositoryException('Incident report no longer exists.');
    }
    final IncidentReport report = _db.incidents[index];
    if (report.status == IncidentStatus.resolved) {
      throw const RepositoryException(
        'Resolved reports are final. Submit a new report if the issue recurs.',
      );
    }
    if (newStatus.order <= report.status.order) {
      throw const RepositoryException(
        'Status can only move forward through the lifecycle.',
      );
    }
    String? resolution;
    if (newStatus == IncidentStatus.resolved) {
      resolution = (resolutionDetails ?? '').trim();
      if (resolution.isEmpty) {
        throw const RepositoryException(
          'Resolution details are required when marking a report Resolved.',
        );
      }
    }
    final DateTime now = DateTime.now();
    final IncidentReport updated = report.copyWith(
      status: newStatus,
      resolutionDetails: resolution,
    );
    _db.incidents[index] = updated;
    final String? trimmedNote = (note ?? '').trim().isEmpty
        ? null
        : note!.trim();
    _db.incidentHistory.add(
      IncidentHistoryEntry(
        id: 'ih-${now.microsecondsSinceEpoch}',
        incidentId: incidentId,
        fromStatus: report.status,
        toStatus: newStatus,
        changedBy: 'Owner',
        changedAt: now,
        note: resolution ?? trimmedNote,
      ),
    );
    return updated;
  }

  OccupancyGroup? _findGroup(String id) {
    for (final OccupancyGroup g in _db.groups) {
      if (g.id == id) return g;
    }
    return null;
  }

  Room? _findRoom(String id) {
    for (final Room r in _db.rooms) {
      if (r.id == id) return r;
    }
    return null;
  }
}
