import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/info_row.dart';
import '../../../data/models/billing.dart';
import '../../../data/repositories/billing_repository.dart';
import '../../../data/repositories/repository_exception.dart';
import '../../auth/widgets/auth_scaffold.dart';

class RecordPaymentScreen extends StatefulWidget {
  const RecordPaymentScreen({
    super.key,
    required this.periodId,
    this.correctsTransactionId,
  });

  final String periodId;
  final String? correctsTransactionId;

  @override
  State<RecordPaymentScreen> createState() => _RecordPaymentScreenState();
}

class _RecordPaymentScreenState extends State<RecordPaymentScreen> {
  final TextEditingController _amountController = TextEditingController();
  BillingPeriod? _period;
  bool _loading = true;
  bool _touched = false;
  String? _errorText;
  DateTime _receivedAt = DateTime.now();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final BillingPeriod? period = await context
        .read<BillingRepository>()
        .getPeriodById(widget.periodId);
    if (!mounted) return;
    setState(() {
      _loading = false;
      _period = period;
      if (period == null) {
        _errorText = 'Billing period not found.';
      }
    });
  }

  int? get _amountCentavos =>
      AppFormat.parsePesoToCentavos(_amountController.text);

  String? get _amountError {
    if (!_touched) return null;
    final BillingPeriod? period = _period;
    if (period == null) return null;
    final int? amount = _amountCentavos;
    if (amount == null) return 'Enter a valid amount greater than ₱0.';
    if (amount > period.balanceCentavos) {
      return 'Amount cannot exceed the remaining balance of ${AppFormat.peso(period.balanceCentavos)}.';
    }
    return null;
  }

  Future<void> _pickDate() async {
    final DateTime now = DateTime.now();
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _receivedAt.isAfter(now) ? now : _receivedAt,
      firstDate: DateTime(2020),
      lastDate: now,
    );
    if (picked == null || !mounted) return;
    setState(() {
      _receivedAt = DateTime(
        picked.year,
        picked.month,
        picked.day,
        _receivedAt.hour,
        _receivedAt.minute,
      );
    });
  }

  Future<void> _pickTime() async {
    final TimeOfDay? picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_receivedAt),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _receivedAt = DateTime(
        _receivedAt.year,
        _receivedAt.month,
        _receivedAt.day,
        picked.hour,
        picked.minute,
      );
    });
  }

  Future<void> _review() async {
    FocusScope.of(context).unfocus();
    setState(() => _touched = true);
    final BillingPeriod? period = _period;
    final int? amount = _amountCentavos;
    if (period == null ||
        amount == null ||
        amount <= 0 ||
        amount > period.balanceCentavos) {
      return;
    }
    final bool? confirmed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext sheetContext) => _PaymentConfirmSheet(
        period: period,
        amountCentavos: amount,
        receivedAt: _receivedAt,
        correctsTransactionId: widget.correctsTransactionId,
      ),
    );
    if (confirmed == true && mounted) {
      context.pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final BillingPeriod? period = _period;
    final int? amount = _amountCentavos;
    final bool canContinue =
        period != null &&
        amount != null &&
        amount > 0 &&
        amount <= period.balanceCentavos &&
        !_loading;

    return AuthScaffold(
      onBack: () => context.pop(),
      title: widget.correctsTransactionId != null
          ? 'Record replacement'
          : 'Record payment',
      subtitle: 'Record a payment received for this billing period. It is saved once on the shared group ledger.',
      child: _loading
          ? const Padding(
              padding: EdgeInsets.symmetric(vertical: 48),
              child: Center(child: CircularProgressIndicator()),
            )
          : period == null
          ? InlineError(message: _errorText ?? 'Billing period not found.')
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                AppCard(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: <Widget>[
                      InfoRow(
                        icon: Icons.apartment_rounded,
                        label: 'Property',
                        value: period.propertyName,
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 10),
                        child: Divider(height: 1),
                      ),
                      InfoRow(
                        icon: Icons.meeting_room_outlined,
                        label: 'Room',
                        value: period.roomLabel,
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 10),
                        child: Divider(height: 1),
                      ),
                      InfoRow(
                        icon: Icons.groups_outlined,
                        label: 'Occupancy group',
                        value: period.groupName,
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 10),
                        child: Divider(height: 1),
                      ),
                      InfoRow(
                        icon: Icons.event_outlined,
                        label: 'Billing period',
                        value:
                            '${period.periodLabel} · due ${AppFormat.date(period.dueDate)}',
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 10),
                        child: Divider(height: 1),
                      ),
                      InfoRow(
                        icon: Icons.account_balance_wallet_outlined,
                        label: 'Remaining balance',
                        value: AppFormat.peso(period.balanceCentavos),
                      ),
                    ],
                  ),
                ),
                if (widget.correctsTransactionId != null) ...<Widget>[
                  const SizedBox(height: 12),
                  const _InfoBanner(
                    'This replacement payment will be linked to the voided transaction.',
                  ),
                ],
                const SizedBox(height: 16),
                AppTextField(
                  label: 'Amount received (₱)',
                  hint: 'Up to ${AppFormat.peso(period.balanceCentavos)}',
                  controller: _amountController,
                  prefixIcon: Icons.payments_outlined,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  errorText: _amountError,
                  textInputAction: TextInputAction.done,
                  onChanged: (_) => setState(() => _errorText = null),
                ),
                const SizedBox(height: 6),
                Text(
                  'Cannot exceed the remaining balance for this period. Use separate payments for other periods.',
                  style: AppTypography.bodySmall.copyWith(height: 1.4),
                ),
                const SizedBox(height: 16),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: _PickerField(
                        label: 'Payment received date',
                        value: AppFormat.date(_receivedAt),
                        icon: Icons.calendar_today_outlined,
                        onTap: _pickDate,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _PickerField(
                        label: 'Time (PHT)',
                        value: AppFormat.timePht(_receivedAt),
                        icon: Icons.schedule_rounded,
                        onTap: _pickTime,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                const _InfoBanner(
                  'One payment is recorded once and reflected in the shared billing ledger for all authorized group members. No payer identity is stored.',
                ),
                if (_errorText != null) ...<Widget>[
                  const SizedBox(height: 12),
                  InlineError(message: _errorText!),
                ],
                const SizedBox(height: 20),
                AppButton(
                  label: 'Review payment',
                  expand: true,
                  onPressed: canContinue ? _review : null,
                ),
              ],
            ),
    );
  }
}

class _InfoBanner extends StatelessWidget {
  const _InfoBanner(this.message);

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surfaceVariant,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        message,
        style: AppTypography.bodySmall.copyWith(height: 1.45),
      ),
    );
  }
}

class _PickerField extends StatelessWidget {
  const _PickerField({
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

class _PaymentConfirmSheet extends StatefulWidget {
  const _PaymentConfirmSheet({
    required this.period,
    required this.amountCentavos,
    required this.receivedAt,
    this.correctsTransactionId,
  });

  final BillingPeriod period;
  final int amountCentavos;
  final DateTime receivedAt;
  final String? correctsTransactionId;

  @override
  State<_PaymentConfirmSheet> createState() => _PaymentConfirmSheetState();
}

class _PaymentConfirmSheetState extends State<_PaymentConfirmSheet> {
  bool _busy = false;
  String? _error;

  Future<void> _confirm() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final String key = 'pay-${DateTime.now().microsecondsSinceEpoch}';
      await context.read<BillingRepository>().recordPayment(
        periodId: widget.period.id,
        amountCentavos: widget.amountCentavos,
        paymentReceivedAt: widget.receivedAt,
        idempotencyKey: key,
        correctsTransactionId: widget.correctsTransactionId,
      );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = error is RepositoryException
            ? error.message
            : 'Could not record the payment. Please try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final BillingPeriod period = widget.period;
    final int newBalance = period.balanceCentavos - widget.amountCentavos;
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
                'Confirm payment',
                style: AppTypography.h2.copyWith(fontSize: 20),
              ),
              const SizedBox(height: 4),
              Text(
                'Review before saving. This action updates the shared billing ledger.',
                style: AppTypography.bodySmall,
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.surfaceVariant,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  children: <Widget>[
                    _ConfirmRow(label: 'Property', value: period.propertyName),
                    _ConfirmRow(label: 'Room', value: period.roomLabel),
                    _ConfirmRow(
                      label: 'Occupancy group',
                      value: period.groupName,
                    ),
                    _ConfirmRow(
                      label: 'Billing period',
                      value: period.periodLabel,
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 8),
                      child: Divider(height: 1),
                    ),
                    _ConfirmRow(
                      label: 'Payment amount',
                      value: AppFormat.peso(widget.amountCentavos),
                      bold: true,
                    ),
                    _ConfirmRow(
                      label: 'Payment received',
                      value: AppFormat.dateTime(widget.receivedAt),
                    ),
                    _ConfirmRow(
                      label: 'Previous balance',
                      value: AppFormat.peso(period.balanceCentavos),
                    ),
                    _ConfirmRow(
                      label: 'New balance',
                      value: AppFormat.peso(newBalance < 0 ? 0 : newBalance),
                      highlight: true,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'This payment will be recorded once and reflected in the shared billing ledger for all authorized members of this occupancy group.',
                style: AppTypography.bodySmall.copyWith(height: 1.45),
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
                      label: 'Confirm payment',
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

class _ConfirmRow extends StatelessWidget {
  const _ConfirmRow({
    required this.label,
    required this.value,
    this.bold = false,
    this.highlight = false,
  });

  final String label;
  final String value;
  final bool bold;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                fontFamily: AppTypography.family,
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: AppColors.textSecondary,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: TextStyle(
                fontFamily: AppTypography.family,
                fontSize: highlight ? 15 : 13,
                fontWeight: (bold || highlight)
                    ? FontWeight.w800
                    : FontWeight.w600,
                color: highlight ? AppColors.forestDeep : AppColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
