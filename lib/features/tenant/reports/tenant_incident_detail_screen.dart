import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app/state/app_session.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/status_mappers.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/incident_timeline.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/status_pill.dart';
import '../../../data/models/incident.dart';
import '../../../data/models/occupancy_group.dart';
import '../../../data/repositories/incident_repository.dart';
import '../../../data/repositories/occupancy_repository.dart';
import '../../../data/repositories/repository_exception.dart';

class TenantIncidentDetailScreen extends StatefulWidget {
  const TenantIncidentDetailScreen({super.key, required this.incidentId});

  final String incidentId;

  @override
  State<TenantIncidentDetailScreen> createState() =>
      _TenantIncidentDetailScreenState();
}

class _TenantIncidentDetailData {
  const _TenantIncidentDetailData({
    required this.incident,
    required this.history,
  });

  final IncidentReport incident;
  final List<IncidentHistoryEntry> history;
}

class _TenantIncidentDetailScreenState
    extends State<TenantIncidentDetailScreen> {
  late Future<_TenantIncidentDetailData> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<_TenantIncidentDetailData> _load() async {
    final String? profileId = context.read<AppSession>().profile?.id;
    final OccupancyRepository occupancyRepo = context
        .read<OccupancyRepository>();
    final IncidentRepository repo = context.read<IncidentRepository>();
    final OccupancyGroup? group = profileId == null
        ? null
        : await occupancyRepo.getActiveGroupForTenant(profileId);
    if (group == null) {
      throw const RepositoryException('No active occupancy group found.');
    }
    final IncidentReport? incident = await repo.getIncidentById(
      widget.incidentId,
    );
    if (incident == null || incident.groupId != group.id) {
      throw const RepositoryException('Incident report not found.');
    }
    final List<IncidentHistoryEntry> history = await repo.getHistoryForIncident(
      incident.id,
    );
    return _TenantIncidentDetailData(incident: incident, history: history);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Concern report'),
        leading: IconButton(
          tooltip: 'Back',
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => context.pop(),
        ),
      ),
      body: FutureBuilder<_TenantIncidentDetailData>(
        future: _future,
        builder:
            (
              BuildContext context,
              AsyncSnapshot<_TenantIncidentDetailData> snapshot,
            ) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.hasError || !snapshot.hasData) {
                return EmptyState(
                  icon: Icons.campaign_outlined,
                  title: 'Report not available',
                  message: snapshot.error?.toString() ?? 'This incident report is not available for your household.',
                  action: AppButton(
                    label: 'Back',
                    onPressed: () => context.pop(),
                  ),
                );
              }
              final _TenantIncidentDetailData data = snapshot.data!;
              final IncidentReport incident = data.incident;
              final String location =
                  incident.locationArea ?? incident.roomLabel;
              return SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Container(
                          width: 46,
                          height: 46,
                          decoration: BoxDecoration(
                            color: AppColors.limeCream,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Icon(
                            incidentCategoryIcon(incident.category),
                            size: 23,
                            color: AppColors.forestDeep,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            incident.description,
                            style: AppTypography.title.copyWith(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              height: 1.35,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      '${incident.groupName} · ${incident.roomLabel} · $location',
                      style: AppTypography.bodyLarge.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: <Widget>[
                        StatusPill(
                          label: incident.status.label,
                          tone: incidentTone(incident.status),
                        ),
                        StatusPill(
                          label: incident.categoryDisplay,
                          tone: StatusTone.neutral,
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Reported by ${incident.reportedBy} · ${AppFormat.dateTime(incident.reportedAt)}',
                      style: AppTypography.bodySmall.copyWith(fontSize: 12),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceVariant,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        'A report documents an observation or concern and does not determine fault or liability. Submitted reports cannot be edited or deleted; the Owner updates status and resolution details.',
                        style: AppTypography.bodySmall.copyWith(height: 1.45),
                      ),
                    ),
                    if (incident.resolutionDetails != null) ...<Widget>[
                      const SizedBox(height: 16),
                      AppCard(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            const Text(
                              'RESOLUTION DETAILS',
                              style: TextStyle(
                                fontFamily: AppTypography.family,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 1.0,
                                color: AppColors.olive,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              incident.resolutionDetails!,
                              style: AppTypography.body.copyWith(height: 1.45),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SectionHeader(title: 'Timeline'),
                    AppCard(
                      padding: const EdgeInsets.all(16),
                      child: IncidentTimeline(entries: data.history),
                    ),
                  ],
                ),
              );
            },
      ),
    );
  }
}
