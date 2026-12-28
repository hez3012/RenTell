import 'package:supabase_flutter/supabase_flutter.dart';

import '../../models/incident.dart';
import '../incident_repository.dart';
import '../repository_exception.dart';
import 'supabase_mappers.dart';

class SupabaseIncidentRepository implements IncidentRepository {
  SupabaseIncidentRepository(this._client);

  final SupabaseClient _client;

  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on PostgrestException catch (error) {
      throw RepositoryException(error.message);
    }
  }

  @override
  Future<List<IncidentReport>> getIncidentsForOwner(String ownerId) {
    return _guard(() async {
      final dynamic raw = await _client
          .from('incident_report_details')
          .select()
          .order('created_at', ascending: false);
      return listOfMaps(raw).map(incidentFromMap).toList();
    });
  }

  @override
  Future<List<IncidentReport>> getIncidentsForGroup(String groupId) {
    return _guard(() async {
      final dynamic raw = await _client
          .from('incident_report_details')
          .select()
          .eq('occupancy_group_id', groupId)
          .order('created_at', ascending: false);
      return listOfMaps(raw).map(incidentFromMap).toList();
    });
  }

  Future<IncidentReport> _detailsById(String incidentId) async {
    final Map<String, dynamic>? row = mapOrNull(
      await _client
          .from('incident_report_details')
          .select()
          .eq('id', incidentId)
          .maybeSingle(),
    );
    if (row == null) {
      throw const RepositoryException('Incident report not found.');
    }
    return incidentFromMap(row);
  }

  @override
  Future<IncidentReport?> getIncidentById(String incidentId) {
    return _guard(() async {
      final Map<String, dynamic>? row = mapOrNull(
        await _client
            .from('incident_report_details')
            .select()
            .eq('id', incidentId)
            .maybeSingle(),
      );
      return row == null ? null : incidentFromMap(row);
    });
  }

  @override
  Future<List<IncidentHistoryEntry>> getHistoryForIncident(String incidentId) {
    return _guard(() async {
      final dynamic raw = await _client
          .from('incident_history_details')
          .select()
          .eq('incident_id', incidentId)
          .order('created_at', ascending: true);
      return listOfMaps(raw).map(incidentHistoryFromMap).toList();
    });
  }

  @override
  Future<IncidentReport> createIncident({
    required String groupId,
    required IncidentCategory category,
    String? otherCategoryDetails,
    String? locationArea,
    required String description,
    required String reportedByName,
  }) {
    return _guard(() async {
      final dynamic raw = await _client.rpc(
        'create_incident',
        params: <String, dynamic>{
          'p_group_id': groupId,
          'p_category': incidentCategoryCode(category),
          'p_description': description,
          'p_other_category_details': otherCategoryDetails,
          'p_location_area': locationArea,
        },
      );
      return _detailsById(mapOf(raw)['id'] as String);
    });
  }

  @override
  Future<IncidentReport> updateIncidentStatus({
    required String incidentId,
    required IncidentStatus newStatus,
    String? note,
    String? resolutionDetails,
  }) {
    return _guard(() async {
      final dynamic raw = await _client.rpc(
        'update_incident_status',
        params: <String, dynamic>{
          'p_incident_id': incidentId,
          'p_new_status': incidentStatusCode(newStatus),
          'p_note': note,
          'p_resolution_details': resolutionDetails,
        },
      );
      return _detailsById(mapOf(raw)['id'] as String);
    });
  }
}
