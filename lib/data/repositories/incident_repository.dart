import '../models/incident.dart';

abstract class IncidentRepository {
  Future<List<IncidentReport>> getIncidentsForOwner(String ownerId);

  Future<List<IncidentReport>> getIncidentsForGroup(String groupId);

  Future<IncidentReport?> getIncidentById(String incidentId);

  Future<List<IncidentHistoryEntry>> getHistoryForIncident(String incidentId);

  Future<IncidentReport> createIncident({
    required String groupId,
    required IncidentCategory category,
    String? otherCategoryDetails,
    String? locationArea,
    required String description,
    required String reportedByName,
  });

  Future<IncidentReport> updateIncidentStatus({
    required String incidentId,
    required IncidentStatus newStatus,
    String? note,
    String? resolutionDetails,
  });
}
