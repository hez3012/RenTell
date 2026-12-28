import '../models/incident.dart';

abstract class IncidentRepository {
  Future<List<IncidentReport>> getIncidentsForOwner(String ownerId);

  Future<List<IncidentReport>> getIncidentsForGroup(String groupId);
}
