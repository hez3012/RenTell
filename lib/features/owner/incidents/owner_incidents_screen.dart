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
import '../../../core/widgets/status_pill.dart';
import '../../../data/models/incident.dart';
import '../../../data/repositories/incident_repository.dart';

class OwnerIncidentsScreen extends StatefulWidget {
  const OwnerIncidentsScreen({super.key});

  @override
  State<OwnerIncidentsScreen> createState() => _OwnerIncidentsScreenState();
}

class _OwnerIncidentsScreenState extends State<OwnerIncidentsScreen> {
  late Future<List<IncidentReport>> _future;
  IncidentStatus? _filter;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<List<IncidentReport>> _load() async {
    final String? ownerId = context.read<AppSession>().profile?.id;
    if (ownerId == null) return const <IncidentReport>[];
    return context.read<IncidentRepository>().getIncidentsForOwner(ownerId);
  }

  void _reload() {
    setState(() {
      _future = _load();
    });
  }

  Future<void> _create() async {
    final bool? created = await context.push<bool>('/owner/incidents/new');
    if (created == true && mounted) {
      _reload();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Incident report submitted.')),
      );
    }
  }

  Future<void> _open(IncidentReport incident) async {
    await context.push('/owner/incidents/${incident.id}');
    if (mounted) _reload();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Incidents'),
        leading: IconButton(
          tooltip: 'Back',
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => context.pop(),
        ),
      ),
      body: FutureBuilder<List<IncidentReport>>(
        future: _future,
        builder:
            (
              BuildContext context,
              AsyncSnapshot<List<IncidentReport>> snapshot,
            ) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const Center(child: CircularProgressIndicator());
              }
              final List<IncidentReport> all =
                  snapshot.data ?? const <IncidentReport>[];
              final List<IncidentReport> filtered = _filter == null
                  ? all
                  : all
                        .where((IncidentReport r) => r.status == _filter)
                        .toList();
              return ListView(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
                children: <Widget>[
                  AppButton(
                    label: 'Report an incident',
                    icon: Icons.campaign_outlined,
                    expand: true,
                    onPressed: _create,
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: <Widget>[
                      _FilterChip(
                        label: 'All',
                        selected: _filter == null,
                        onTap: () => setState(() => _filter = null),
                      ),
                      for (final IncidentStatus status in IncidentStatus.values)
                        _FilterChip(
                          label: status.label,
                          selected: _filter == status,
                          onTap: () => setState(() => _filter = status),
                        ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  if (all.isEmpty)
                    EmptyState(
                      icon: Icons.campaign_outlined,
                      title: 'No incident reports yet',
                      message: 'Reports from you and your tenants will appear here. A report documents an observation or concern and does not determine fault or liability.',
                      action: AppButton(
                        label: 'Report an incident',
                        icon: Icons.campaign_outlined,
                        onPressed: _create,
                      ),
                    )
                  else if (filtered.isEmpty)
                    AppCard(
                      padding: const EdgeInsets.all(14),
                      child: Text(
                        'No reports match this filter.',
                        style: AppTypography.bodySmall,
                      ),
                    )
                  else
                    for (final IncidentReport incident in filtered) ...<Widget>[
                      _OwnerIncidentCard(
                        incident: incident,
                        onTap: () => _open(incident),
                      ),
                      const SizedBox(height: 12),
                    ],
                ],
              );
            },
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.forestDeep : AppColors.surface,
      borderRadius: BorderRadius.circular(999),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: selected ? AppColors.forestDeep : AppColors.outline,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontFamily: AppTypography.family,
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: selected ? AppColors.limeCream : AppColors.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}

class _OwnerIncidentCard extends StatelessWidget {
  const _OwnerIncidentCard({required this.incident, required this.onTap});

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
          Text(
            '${incident.groupName} · ${incident.roomLabel}',
            style: const TextStyle(
              fontFamily: AppTypography.family,
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: AppColors.olive,
            ),
          ),
          const SizedBox(height: 6),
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
                      '${incident.categoryDisplay} · $location',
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
