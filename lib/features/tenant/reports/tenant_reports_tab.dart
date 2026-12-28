import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/status_mappers.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_tab_header.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/notification_bell.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/status_pill.dart';
import '../../../data/models/incident.dart';
import '../../../data/models/occupancy_group.dart';
import '../../../data/models/user_profile.dart';
import '../../../data/repositories/incident_repository.dart';
import '../../../data/repositories/occupancy_repository.dart';

class TenantReportsTab extends StatefulWidget {
  const TenantReportsTab({
    super.key,
    required this.profile,
    required this.unreadCount,
    required this.onBell,
    required this.onSoon,
  });

  final UserProfile profile;
  final int unreadCount;
  final VoidCallback onBell;
  final void Function(String label) onSoon;

  @override
  State<TenantReportsTab> createState() => _TenantReportsTabState();
}

class _TenantReportsTabState extends State<TenantReportsTab> {
  late final Future<List<IncidentReport>> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<List<IncidentReport>> _load() async {
    final OccupancyRepository occupancyRepo = context
        .read<OccupancyRepository>();
    final IncidentRepository incidentRepo = context.read<IncidentRepository>();
    final OccupancyGroup? group = await occupancyRepo.getActiveGroupForTenant(
      widget.profile.id,
    );
    if (group == null) return const <IncidentReport>[];
    return incidentRepo.getIncidentsForGroup(group.id);
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: Column(
        children: <Widget>[
          AppTabHeader(
            title: 'Reports',
            subtitle: 'Concerns shared within your household',
            trailing: NotificationBell(
              unreadCount: widget.unreadCount,
              onTap: widget.onBell,
            ),
          ),
          Expanded(
            child: FutureBuilder<List<IncidentReport>>(
              future: _future,
              builder:
                  (
                    BuildContext context,
                    AsyncSnapshot<List<IncidentReport>> snapshot,
                  ) {
                    if (snapshot.connectionState != ConnectionState.done) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    final List<IncidentReport> incidents =
                        snapshot.data ?? const <IncidentReport>[];
                    return ListView(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
                      children: <Widget>[
                        AppButton(
                          label: 'Report a concern',
                          icon: Icons.campaign_outlined,
                          expand: true,
                          onPressed: () => widget.onSoon('New incident report'),
                        ),
                        const SectionHeader(title: 'Household reports'),
                        if (incidents.isEmpty)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 24),
                            child: EmptyState(
                              icon: Icons.campaign_outlined,
                              title: 'No reports yet',
                              message: 'Report maintenance issues, damaged or missing items, or other concerns.',
                            ),
                          )
                        else
                          for (final IncidentReport incident
                              in incidents) ...<Widget>[
                            _IncidentCard(
                              incident: incident,
                              onTap: () => widget.onSoon('Incident details'),
                            ),
                            const SizedBox(height: 12),
                          ],
                      ],
                    );
                  },
            ),
          ),
        ],
      ),
    );
  }
}

class _IncidentCard extends StatelessWidget {
  const _IncidentCard({required this.incident, required this.onTap});

  final IncidentReport incident;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final String location = incident.locationArea ?? incident.roomLabel;
    return AppCard(
      padding: const EdgeInsets.all(14),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppColors.limeCream,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  incidentCategoryIcon(incident.category),
                  size: 20,
                  color: AppColors.forestDeep,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      incident.description,
                      style: AppTypography.title.copyWith(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${incident.category.label} · $location',
                      style: AppTypography.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              StatusPill(
                label: incident.status.label,
                tone: incidentTone(incident.status),
              ),
              const Spacer(),
              Flexible(
                child: Text(
                  '${incident.reportedBy} · ${AppFormat.date(incident.reportedAt)}',
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.right,
                  style: const TextStyle(
                    fontFamily: AppTypography.family,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
