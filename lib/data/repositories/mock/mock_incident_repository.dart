import '../../models/incident.dart';
import '../incident_repository.dart';
import 'mock_database.dart';

class MockIncidentRepository implements IncidentRepository {
  MockIncidentRepository(this._db);

  final MockDatabase _db;

  @override
  Future<List<IncidentReport>> getIncidentsForOwner(String ownerId) async {
    final List<String> ids = _db.groupIdsForOwner(ownerId);
    return _db.incidents
        .where((IncidentReport r) => ids.contains(r.groupId))
        .toList();
  }

  @override
  Future<List<IncidentReport>> getIncidentsForGroup(String groupId) async {
    return _db.incidents
        .where((IncidentReport r) => r.groupId == groupId)
        .toList();
  }
}
