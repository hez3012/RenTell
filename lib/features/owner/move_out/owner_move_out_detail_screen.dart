import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/status_mappers.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/info_row.dart';
import '../../../core/widgets/status_pill.dart';
import '../../../data/models/move_out_request.dart';
import '../../../data/repositories/occupancy_repository.dart';
import '../../../data/repositories/repository_exception.dart';
import '../../auth/widgets/auth_scaffold.dart';

class OwnerMoveOutDetailScreen extends StatefulWidget {
  const OwnerMoveOutDetailScreen({super.key, required this.requestId});

  final String requestId;

  @override
  State<OwnerMoveOutDetailScreen> createState() =>
      _OwnerMoveOutDetailScreenState();
}

class _OwnerMoveOutDetailScreenState extends State<OwnerMoveOutDetailScreen> {
  late Future<MoveOutRequest?> _future;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<MoveOutRequest?> _load() {
    return context.read<OccupancyRepository>().getMoveOutRequestById(
      widget.requestId,
    );
  }

  void _reload() {
    setState(() {
      _future = _load();
    });
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _approve(MoveOutRequest request) async {
    final bool? done = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext sheetContext) =>
          _ApproveMoveOutSheet(request: request),
    );
    if (done == true && mounted) {
      _reload();
      _snack('Move-out request approved and scheduled.');
    }
  }

  Future<void> _reject(MoveOutRequest request) async {
    final String? reason = await showDialog<String>(
      context: context,
      builder: (BuildContext dialogContext) => _ReasonDialog(
        title: 'Reject move-out request',
        message:
            '${request.tenantName} stays an active member of ${request.groupName}. A written explanation is required and is shown privately to the Tenant.',
        label: 'Reason for rejection',
        confirmLabel: 'Reject request',
      ),
    );
    if (reason == null || !mounted) return;
    await _runAction(
      () => context.read<OccupancyRepository>().reviewMoveOutRequest(
        request.id,
        approve: false,
        rejectionReason: reason,
      ),
      'Move-out request rejected.',
    );
  }

  Future<void> _cancelApproved(MoveOutRequest request) async {
    final String? reason = await showDialog<String>(
      context: context,
      builder: (BuildContext dialogContext) => _ReasonDialog(
        title: 'Cancel approved request',
        message:
            '${request.tenantName} stays an active member. Cancellation must happen before the exact approved departure time (${AppFormat.dateTime(request.effectiveDepartureAt)}). A written reason is required.',
        label: 'Reason for cancellation',
        confirmLabel: 'Cancel request',
      ),
    );
    if (reason == null || !mounted) return;
    await _runAction(
      () => context.read<OccupancyRepository>().cancelApprovedMoveOut(
        request.id,
        reason: reason,
      ),
      'Approved move-out request cancelled.',
    );
  }

  Future<void> _runAction(
    Future<MoveOutRequest> Function() action,
    String successMessage,
  ) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
      if (!mounted) return;
      _reload();
      _snack(successMessage);
    } catch (error) {
      if (!mounted) return;
      _snack(
        error is RepositoryException
            ? error.message
            : 'Something went wrong. Please try again.',
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Move-out request'),
        leading: IconButton(
          tooltip: 'Back',
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => context.pop(),
        ),
      ),
      body: FutureBuilder<MoveOutRequest?>(
        future: _future,
        builder: (BuildContext context, AsyncSnapshot<MoveOutRequest?> snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          final MoveOutRequest? request = snapshot.data;
          if (request == null) {
            return EmptyState(
              icon: Icons.meeting_room_outlined,
              title: 'Request not available',
              message: 'This move-out request no longer exists.',
              action: AppButton(label: 'Back', onPressed: () => context.pop()),
            );
          }
          final bool isPending = request.status == MoveOutStatus.pendingReview;
          final bool isApproved =
              request.status == MoveOutStatus.approvedScheduled;
          final bool wasAdjusted =
              request.currentApprovedDepartureAt != null &&
              request.currentApprovedDepartureAt !=
                  request.requestedDepartureAt;

          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(request.tenantName, style: AppTypography.display),
                const SizedBox(height: 4),
                Text(
                  '${request.groupName} · ${request.roomLabel}',
                  style: AppTypography.bodyLarge.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 10),
                StatusPill(
                  label: request.status.label,
                  tone: moveOutTone(request.status),
                ),
                const SizedBox(height: 16),
                AppCard(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: <Widget>[
                      InfoRow(
                        icon: Icons.event_outlined,
                        label: 'Requested departure',
                        value: AppFormat.dateTime(request.requestedDepartureAt),
                      ),
                      if (request.currentApprovedDepartureAt !=
                          null) ...<Widget>[
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 10),
                          child: Divider(height: 1),
                        ),
                        InfoRow(
                          icon: Icons.event_available_outlined,
                          label: 'Approved departure schedule',
                          value: AppFormat.dateTime(
                            request.currentApprovedDepartureAt!,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          wasAdjusted
                              ? 'Adjusted from the original request. Original schedule is preserved.'
                              : 'Matches the Tenant’s original requested schedule.',
                          style: AppTypography.bodySmall.copyWith(
                            fontSize: 11.5,
                          ),
                        ),
                      ],
                      if (request.reason != null) ...<Widget>[
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 10),
                          child: Divider(height: 1),
                        ),
                        InfoRow(
                          icon: Icons.list_alt_outlined,
                          label: 'Reason for moving out',
                          value: request.reasonDisplay!,
                        ),
                      ],
                      if (request.message != null &&
                          request.message!.isNotEmpty) ...<Widget>[
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 10),
                          child: Divider(height: 1),
                        ),
                        InfoRow(
                          icon: Icons.chat_bubble_outline_rounded,
                          label: 'Message to Owner',
                          value: request.message!,
                        ),
                      ],
                      if (request.decisionReason != null &&
                          request.decisionReason!.isNotEmpty) ...<Widget>[
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 10),
                          child: Divider(height: 1),
                        ),
                        InfoRow(
                          icon: Icons.notes_rounded,
                          label: 'Decision / cancellation note',
                          value: request.decisionReason!,
                        ),
                      ],
                      if (isApproved) ...<Widget>[
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 10),
                          child: Divider(height: 1),
                        ),
                        InfoRow(
                          icon: request.acknowledgedAt != null
                              ? Icons.check_circle_outline_rounded
                              : Icons.hourglass_empty_rounded,
                          label: 'Schedule acknowledgment',
                          value: request.acknowledgedAt != null
                              ? 'Acknowledged ${AppFormat.dateTime(request.acknowledgedAt!)}'
                              : 'Not yet acknowledged — departure still proceeds on schedule.',
                        ),
                      ],
                    ],
                  ),
                ),
                if (isPending) ...<Widget>[
                  const SizedBox(height: 18),
                  AppButton(
                    label: 'Approve request',
                    icon: Icons.check_circle_outline_rounded,
                    expand: true,
                    onPressed: _busy ? null : () => _approve(request),
                  ),
                  const SizedBox(height: 10),
                  AppButton(
                    label: 'Reject request',
                    icon: Icons.cancel_outlined,
                    variant: AppButtonVariant.danger,
                    expand: true,
                    onPressed: _busy ? null : () => _reject(request),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Approving confirms or adjusts the effective departure schedule. Rejecting requires a written explanation; the Tenant stays an active member.',
                    style: AppTypography.bodySmall.copyWith(height: 1.45),
                  ),
                ] else if (isApproved) ...<Widget>[
                  const SizedBox(height: 18),
                  AppButton(
                    label: 'Cancel approved request',
                    icon: Icons.block_outlined,
                    variant: AppButtonVariant.danger,
                    expand: true,
                    onPressed: _busy ? null : () => _cancelApproved(request),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Cancellation is only possible before the exact approved departure time. The Tenant is notified with your written reason.',
                    style: AppTypography.bodySmall.copyWith(height: 1.45),
                  ),
                ] else ...<Widget>[
                  const SizedBox(height: 16),
                  Text(
                    'No further actions are available for this request. Its history is preserved.',
                    style: AppTypography.bodySmall.copyWith(height: 1.45),
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

class _ApproveMoveOutSheet extends StatefulWidget {
  const _ApproveMoveOutSheet({required this.request});

  final MoveOutRequest request;

  @override
  State<_ApproveMoveOutSheet> createState() => _ApproveMoveOutSheetState();
}

class _ApproveMoveOutSheetState extends State<_ApproveMoveOutSheet> {
  late DateTime _departureAt;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _departureAt = widget.request.requestedDepartureAt;
  }

  Future<void> _pickDate() async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _departureAt,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _departureAt = DateTime(
        picked.year,
        picked.month,
        picked.day,
        _departureAt.hour,
        _departureAt.minute,
      );
    });
  }

  Future<void> _pickTime() async {
    final TimeOfDay? picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_departureAt),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _departureAt = DateTime(
        _departureAt.year,
        _departureAt.month,
        _departureAt.day,
        picked.hour,
        picked.minute,
      );
    });
  }

  Future<void> _confirm() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await context.read<OccupancyRepository>().reviewMoveOutRequest(
        widget.request.id,
        approve: true,
        approvedDepartureAt: _departureAt,
      );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = error is RepositoryException
            ? error.message
            : 'Could not approve the request. Please try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool adjusted = _departureAt != widget.request.requestedDepartureAt;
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
                'Approve move-out request',
                style: AppTypography.h2.copyWith(fontSize: 20),
              ),
              const SizedBox(height: 4),
              Text(
                'Confirm or adjust the effective departure date and time (Philippine Time). ${widget.request.tenantName} remains an active member until that moment.',
                style: AppTypography.bodySmall.copyWith(height: 1.45),
              ),
              const SizedBox(height: 16),
              Row(
                children: <Widget>[
                  Expanded(
                    child: _DateTimeBox(
                      label: 'Departure date',
                      value: AppFormat.date(_departureAt),
                      icon: Icons.calendar_today_outlined,
                      onTap: _pickDate,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _DateTimeBox(
                      label: 'Time (PHT)',
                      value: AppFormat.timePht(_departureAt),
                      icon: Icons.schedule_rounded,
                      onTap: _pickTime,
                    ),
                  ),
                ],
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
                  adjusted
                      ? 'Adjusted schedule. Original requested departure (${AppFormat.dateTime(widget.request.requestedDepartureAt)}) is preserved, and the Tenant is notified of the change.'
                      : 'Matches the original requested departure. The Tenant is notified of the approval.',
                  style: AppTypography.bodySmall.copyWith(height: 1.45),
                ),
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
                      label: 'Approve',
                      isLoading: _busy,
                      onPressed: _busy ? null : _confirm,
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

class _DateTimeBox extends StatelessWidget {
  const _DateTimeBox({
    required this.label,
    required this.value,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final String value;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          label,
          style: const TextStyle(
            fontFamily: AppTypography.family,
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 6),
        Material(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(12),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Container(
              height: 54,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.outline),
              ),
              child: Row(
                children: <Widget>[
                  Icon(icon, size: 18, color: AppColors.olive),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      value,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: AppTypography.family,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _ReasonDialog extends StatefulWidget {
  const _ReasonDialog({
    required this.title,
    required this.message,
    required this.label,
    required this.confirmLabel,
  });

  final String title;
  final String message;
  final String label;
  final String confirmLabel;

  @override
  State<_ReasonDialog> createState() => _ReasonDialogState();
}

class _ReasonDialogState extends State<_ReasonDialog> {
  final TextEditingController _controller = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _confirm() {
    if (_controller.text.trim().isEmpty) {
      setState(() => _error = 'A written explanation is required.');
      return;
    }
    Navigator.of(context).pop(_controller.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Text(widget.title, style: AppTypography.h2.copyWith(fontSize: 18)),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              widget.message,
              style: AppTypography.body.copyWith(
                color: AppColors.textSecondary,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 14),
            AppTextField(
              label: widget.label,
              hint: 'Type your explanation',
              controller: _controller,
              maxLines: 3,
              maxLength: 300,
              errorText: _error,
              onChanged: (_) {
                if (_error != null) setState(() => _error = null);
              },
            ),
          ],
        ),
      ),
      actionsPadding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          style: TextButton.styleFrom(foregroundColor: AppColors.olive),
          child: const Text(
            'Go back',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
        TextButton(
          onPressed: _confirm,
          style: TextButton.styleFrom(foregroundColor: AppColors.dangerText),
          child: Text(
            widget.confirmLabel,
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
        ),
      ],
    );
  }
}
