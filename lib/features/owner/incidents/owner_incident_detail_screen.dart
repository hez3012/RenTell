import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/status_mappers.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_dropdown_field.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/status_pill.dart';
import '../../../data/models/incident.dart';
import '../../../data/repositories/incident_repository.dart';
import '../../../data/repositories/repository_exception.dart';
import '../../auth/widgets/auth_scaffold.dart';

class OwnerIncidentDetailScreen extends StatefulWidget {
  const OwnerIncidentDetailScreen({super.key, required this.incidentId});

  final String incidentId;

  @override
  State<OwnerIncidentDetailScreen> createState() =>
      _OwnerIncidentDetailScreenState();
}

class _IncidentDetailData {
  const _IncidentDetailData({required this.incident, required this.history});

  final IncidentReport incident;
  final List<IncidentHistoryEntry> history;
}

class _OwnerIncidentDetailScreenState extends State<OwnerIncidentDetailScreen> {
  late Future<_IncidentDetailData> _future;
  bool _openingSheet = false;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<_IncidentDetailData> _load() async {
    final IncidentRepository repo = context.read<IncidentRepository>();
    final IncidentReport? incident = await repo.getIncidentById(
      widget.incidentId,
    );
    if (incident == null) {
      throw const RepositoryException('Incident report not found.');
    }
    final List<IncidentHistoryEntry> history = await repo.getHistoryForIncident(
      incident.id,
    );
    return _IncidentDetailData(incident: incident, history: history);
  }

  void _reload() {
    setState(() {
      _future = _load();
    });
  }

  Future<void> _updateStatus(IncidentReport incident) async {
    if (_openingSheet) return;
    _openingSheet = true;
    final bool? updated = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext sheetContext) =>
          _StatusUpdateSheet(incident: incident),
    );
    _openingSheet = false;
    if (updated == true && mounted) {
      _reload();
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Incident status updated.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Incident report'),
        leading: IconButton(
          tooltip: 'Back',
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => context.pop(),
        ),
      ),
      body: FutureBuilder<_IncidentDetailData>(
        future: _future,
        builder: (BuildContext context, AsyncSnapshot<_IncidentDetailData> snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError || !snapshot.hasData) {
            return EmptyState(
              icon: Icons.campaign_outlined,
              title: 'Report not available',
              message:
                  snapshot.error?.toString() ??
                  'This incident report no longer exists.',
              action: AppButton(label: 'Back', onPressed: () => context.pop()),
            );
          }
          final _IncidentDetailData data = snapshot.data!;
          final IncidentReport incident = data.incident;
          final String location = incident.locationArea ?? incident.roomLabel;
          final bool resolved = incident.status == IncidentStatus.resolved;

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
                if (!resolved) ...<Widget>[
                  const SizedBox(height: 18),
                  AppButton(
                    label: 'Update status',
                    icon: Icons.edit_note_rounded,
                    expand: true,
                    onPressed: () => _updateStatus(incident),
                  ),
                ],
                const SectionHeader(title: 'Timeline'),
                AppCard(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: <Widget>[
                      if (data.history.isEmpty)
                        Text(
                          'No status history yet.',
                          style: AppTypography.bodySmall,
                        )
                      else
                        for (int i = 0; i < data.history.length; i++)
                          _TimelineEntry(
                            entry: data.history[i],
                            isLast: i == data.history.length - 1,
                          ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _TimelineEntry extends StatelessWidget {
  const _TimelineEntry({required this.entry, required this.isLast});

  final IncidentHistoryEntry entry;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final String transition = entry.fromStatus == null
        ? entry.toStatus.label
        : '${entry.fromStatus!.label} → ${entry.toStatus.label}';
    return Padding(
      padding: EdgeInsets.only(bottom: isLast ? 0 : 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Column(
            children: <Widget>[
              Container(
                width: 11,
                height: 11,
                margin: const EdgeInsets.only(top: 3),
                decoration: BoxDecoration(
                  color: entry.fromStatus == null
                      ? AppColors.limeNeon
                      : AppColors.olive,
                  shape: BoxShape.circle,
                ),
              ),
              if (!isLast)
                Container(
                  width: 2,
                  height: 44,
                  margin: const EdgeInsets.symmetric(vertical: 3),
                  color: AppColors.outline,
                ),
            ],
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  transition,
                  style: const TextStyle(
                    fontFamily: AppTypography.family,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${entry.changedBy} · ${AppFormat.dateTime(entry.changedAt)}',
                  style: AppTypography.bodySmall.copyWith(fontSize: 11.5),
                ),
                if (entry.note != null && entry.note!.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 4),
                  Text(
                    '“${entry.note!}”',
                    style: AppTypography.bodySmall.copyWith(height: 1.4),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusUpdateSheet extends StatefulWidget {
  const _StatusUpdateSheet({required this.incident});

  final IncidentReport incident;

  @override
  State<_StatusUpdateSheet> createState() => _StatusUpdateSheetState();
}

class _StatusUpdateSheetState extends State<_StatusUpdateSheet> {
  final TextEditingController _noteController = TextEditingController();
  final TextEditingController _resolutionController = TextEditingController();

  IncidentStatus? _selected;
  bool _busy = false;
  bool _touched = false;
  String? _error;

  List<IncidentStatus> get _allowedNext => IncidentStatus.values
      .where((IncidentStatus s) => s.order > widget.incident.status.order)
      .toList();

  @override
  void initState() {
    super.initState();
    _selected = _allowedNext.isEmpty ? null : _allowedNext.first;
  }

  @override
  void dispose() {
    _noteController.dispose();
    _resolutionController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _touched = true;
      _error = null;
    });
    final IncidentStatus? selected = _selected;
    if (selected == null) return;
    final bool isResolved = selected == IncidentStatus.resolved;
    if (isResolved && _resolutionController.text.trim().isEmpty) {
      setState(() => _error = 'Resolution details are required.');
      return;
    }
    setState(() => _busy = true);
    try {
      await context.read<IncidentRepository>().updateIncidentStatus(
        incidentId: widget.incident.id,
        newStatus: selected,
        note: _noteController.text.trim().isEmpty
            ? null
            : _noteController.text.trim(),
        resolutionDetails: isResolved ? _resolutionController.text : null,
      );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = error is RepositoryException
            ? error.message
            : 'Could not update the status. Please try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isResolved = _selected == IncidentStatus.resolved;
    return SafeArea(
      top: false,
      child: Container(
        decoration: const BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Center(
                child: Container(
                  width: 44,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.outline,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Update status',
                style: AppTypography.h2.copyWith(fontSize: 20),
              ),
              const SizedBox(height: 4),
              Text(
                'Current status: ${widget.incident.status.label}. Status only moves forward through Submitted → Under Review → In Progress → Resolved.',
                style: AppTypography.bodySmall.copyWith(height: 1.45),
              ),
              const SizedBox(height: 16),
              AppDropdownField<IncidentStatus>(
                label: 'New status',
                hint: 'Select the next status',
                value: _selected,
                prefixIcon: Icons.flag_outlined,
                items: _allowedNext
                    .map(
                      (IncidentStatus s) => DropdownMenuItem<IncidentStatus>(
                        value: s,
                        child: Text(s.label),
                      ),
                    )
                    .toList(),
                onChanged: (IncidentStatus? value) {
                  setState(() {
                    _selected = value;
                    _error = null;
                  });
                },
                errorText: _touched && _selected == null
                    ? 'Select a new status.'
                    : null,
              ),
              const SizedBox(height: 14),
              if (isResolved)
                AppTextField(
                  label: 'Resolution details (required)',
                  hint: 'Describe how the issue was resolved.',
                  controller: _resolutionController,
                  maxLines: 3,
                  maxLength: 500,
                  errorText:
                      _touched && _resolutionController.text.trim().isEmpty
                      ? 'Resolution details are required.'
                      : null,
                  onChanged: (_) => setState(() => _error = null),
                )
              else
                AppTextField(
                  label: 'Note (optional)',
                  hint: 'Optional update note for the timeline.',
                  controller: _noteController,
                  maxLines: 2,
                  maxLength: 300,
                ),
              if (_error != null) ...<Widget>[
                const SizedBox(height: 12),
                InlineError(message: _error!),
              ],
              const SizedBox(height: 16),
              Row(
                children: <Widget>[
                  Expanded(
                    child: AppButton(
                      label: 'Cancel',
                      variant: AppButtonVariant.secondary,
                      onPressed: _busy
                          ? null
                          : () => Navigator.of(context).pop(false),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: AppButton(
                      label: 'Save status',
                      isLoading: _busy,
                      onPressed: _busy ? null : _save,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
