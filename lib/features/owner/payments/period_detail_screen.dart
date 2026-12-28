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
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/status_pill.dart';
import '../../../data/models/billing.dart';
import '../../../data/repositories/billing_repository.dart';
import '../../../data/repositories/repository_exception.dart';

class PeriodDetailScreen extends StatefulWidget {
  const PeriodDetailScreen({super.key, required this.periodId});

  final String periodId;

  @override
  State<PeriodDetailScreen> createState() => _PeriodDetailScreenState();
}

class _PeriodDetailData {
  const _PeriodDetailData({required this.period, required this.transactions});

  final BillingPeriod period;
  final List<PaymentTransaction> transactions;
}

class _PeriodDetailScreenState extends State<PeriodDetailScreen> {
  late Future<_PeriodDetailData> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<_PeriodDetailData> _load() async {
    final BillingRepository repo = context.read<BillingRepository>();
    final BillingPeriod? period = await repo.getPeriodById(widget.periodId);
    if (period == null) {
      throw const RepositoryException('Billing period not found.');
    }
    final List<PaymentTransaction> transactions = await repo
        .getTransactionsForPeriod(period.id);
    return _PeriodDetailData(period: period, transactions: transactions);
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

  Future<void> _recordPayment() async {
    final bool? changed = await context.push<bool>(
      '/owner/payments/${widget.periodId}/record',
    );
    if (changed == true && mounted) {
      _reload();
      _snack('Payment recorded.');
    }
  }

  Future<void> _recordReplacement(PaymentTransaction voided) async {
    final bool? changed = await context.push<bool>(
      '/owner/payments/${widget.periodId}/record?corrects=${voided.id}',
    );
    if (changed == true && mounted) {
      _reload();
      _snack('Replacement payment recorded.');
    }
  }

  Future<void> _voidPayment(PaymentTransaction transaction) async {
    final String? reason = await showDialog<String>(
      context: context,
      builder: (BuildContext dialogContext) =>
          _VoidPaymentDialog(transaction: transaction),
    );
    if (reason == null || !mounted) return;
    try {
      await context.read<BillingRepository>().voidPayment(
        transactionId: transaction.id,
        reason: reason,
      );
      if (!mounted) return;
      _reload();
      _snack('Payment voided. You can record a replacement if needed.');
    } catch (error) {
      if (!mounted) return;
      _snack(
        error is RepositoryException
            ? error.message
            : 'Could not void the payment.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Billing period'),
        leading: IconButton(
          tooltip: 'Back',
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => context.pop(),
        ),
      ),
      body: FutureBuilder<_PeriodDetailData>(
        future: _future,
        builder: (BuildContext context, AsyncSnapshot<_PeriodDetailData> snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError || !snapshot.hasData) {
            return EmptyState(
              icon: Icons.receipt_long_outlined,
              title: 'Billing period not available',
              message:
                  snapshot.error?.toString() ??
                  'This billing period no longer exists.',
              action: AppButton(label: 'Back', onPressed: () => context.pop()),
            );
          }
          final _PeriodDetailData data = snapshot.data!;
          final BillingPeriod period = data.period;
          final bool hasBalance = period.balanceCentavos > 0;
          final double ratio = period.amountDueCentavos == 0
              ? 0
              : (period.paidCentavos / period.amountDueCentavos).clamp(
                  0.0,
                  1.0,
                );
          final List<PaymentTransaction> activeTransactions = data.transactions
              .where((PaymentTransaction t) => t.isRecorded)
              .toList();
          final Set<String> correctedIds = activeTransactions
              .where((PaymentTransaction t) => t.correctsTransactionId != null)
              .map((PaymentTransaction t) => t.correctsTransactionId!)
              .toSet();

          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(period.groupName, style: AppTypography.display),
                const SizedBox(height: 4),
                Text(
                  '${period.propertyName} · ${period.roomLabel} · ${period.periodLabel}',
                  style: AppTypography.bodyLarge.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    StatusPill(
                      label: period.status.label,
                      tone: paymentTone(period.status),
                    ),
                    StatusPill(
                      label: 'Due ${AppFormat.date(period.dueDate)}',
                      tone: StatusTone.neutral,
                      icon: Icons.event_outlined,
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                AppCard(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: <Widget>[
                      _SummaryRow(
                        label: 'Amount due',
                        value: AppFormat.peso(period.amountDueCentavos),
                      ),
                      const SizedBox(height: 8),
                      _SummaryRow(
                        label: 'Paid (valid payments)',
                        value: AppFormat.peso(period.paidCentavos),
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 10),
                        child: Divider(height: 1),
                      ),
                      _SummaryRow(
                        label: 'Remaining balance',
                        value: AppFormat.peso(
                          period.balanceCentavos > 0
                              ? period.balanceCentavos
                              : 0,
                        ),
                        emphasize: true,
                      ),
                      const SizedBox(height: 12),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(999),
                        child: LinearProgressIndicator(
                          value: ratio,
                          minHeight: 7,
                          backgroundColor: AppColors.limeCream,
                          valueColor: const AlwaysStoppedAnimation<Color>(
                            AppColors.olive,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                if (hasBalance)
                  AppButton(
                    label: 'Record payment',
                    icon: Icons.add_rounded,
                    expand: true,
                    onPressed: _recordPayment,
                  )
                else
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.successBg,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Row(
                      children: <Widget>[
                        Icon(
                          Icons.check_circle_rounded,
                          size: 20,
                          color: AppColors.successText,
                        ),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'This billing period is fully paid. Reminders are skipped.',
                            style: TextStyle(
                              fontFamily: AppTypography.family,
                              fontSize: 12.5,
                              height: 1.4,
                              fontWeight: FontWeight.w600,
                              color: AppColors.successText,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                const SectionHeader(title: 'Transactions'),
                if (data.transactions.isEmpty)
                  AppCard(
                    padding: const EdgeInsets.all(14),
                    child: Text(
                      'No payments recorded yet. Every recorded payment is kept in an audit trail — corrections use void + replacement.',
                      style: AppTypography.bodySmall.copyWith(height: 1.45),
                    ),
                  )
                else
                  for (final PaymentTransaction transaction
                      in data.transactions) ...<Widget>[
                    _TransactionCard(
                      transaction: transaction,
                      replaced: correctedIds.contains(transaction.id),
                      onVoid: transaction.isRecorded
                          ? () => _voidPayment(transaction)
                          : null,
                      onReplace:
                          !transaction.isRecorded &&
                              !correctedIds.contains(transaction.id)
                          ? () => _recordReplacement(transaction)
                          : null,
                    ),
                    const SizedBox(height: 10),
                  ],
              ],
            ),
          );
        },
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
    required this.label,
    required this.value,
    this.emphasize = false,
  });

  final String label;
  final String value;
  final bool emphasize;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              fontFamily: AppTypography.family,
              fontSize: emphasize ? 13.5 : 12.5,
              fontWeight: emphasize ? FontWeight.w700 : FontWeight.w500,
              color: emphasize
                  ? AppColors.textPrimary
                  : AppColors.textSecondary,
            ),
          ),
        ),
        Text(
          value,
          style: AppTypography.money(
            size: emphasize ? 19 : 15,
            weight: emphasize ? FontWeight.w800 : FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class _TransactionCard extends StatelessWidget {
  const _TransactionCard({
    required this.transaction,
    required this.replaced,
    this.onVoid,
    this.onReplace,
  });

  final PaymentTransaction transaction;
  final bool replaced;
  final VoidCallback? onVoid;
  final VoidCallback? onReplace;

  @override
  Widget build(BuildContext context) {
    final bool voided = !transaction.isRecorded;
    return AppCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: voided ? AppColors.dangerBg : AppColors.limeCream,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  voided
                      ? Icons.history_toggle_off_rounded
                      : Icons.payments_outlined,
                  size: 19,
                  color: voided ? AppColors.dangerText : AppColors.forestDeep,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      AppFormat.peso(transaction.amountCentavos),
                      style: AppTypography.money(
                        size: 17,
                        weight: FontWeight.w700,
                        color: voided
                            ? AppColors.textSecondary
                            : AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Received ${AppFormat.dateTime(transaction.paymentReceivedAt)}',
                      style: AppTypography.bodySmall.copyWith(fontSize: 11.5),
                    ),
                    Text(
                      'Recorded ${AppFormat.dateTime(transaction.recordedAt)}',
                      style: AppTypography.bodySmall.copyWith(fontSize: 11.5),
                    ),
                  ],
                ),
              ),
              StatusPill(
                label: voided ? (replaced ? 'Replaced' : 'Voided') : 'Recorded',
                tone: voided
                    ? (replaced ? StatusTone.neutral : StatusTone.danger)
                    : StatusTone.success,
              ),
            ],
          ),
          if (transaction.correctsTransactionId != null) ...<Widget>[
            const SizedBox(height: 8),
            Text(
              'Replacement for a voided transaction.',
              style: AppTypography.bodySmall.copyWith(fontSize: 11.5),
            ),
          ],
          if (voided && transaction.voidReason != null) ...<Widget>[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.surfaceVariant,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                'Reason: ${transaction.voidReason}',
                style: AppTypography.bodySmall.copyWith(height: 1.4),
              ),
            ),
          ],
          if (onVoid != null || onReplace != null) ...<Widget>[
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: <Widget>[
                if (onReplace != null)
                  TextButton(
                    onPressed: onReplace,
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.olive,
                    ),
                    child: const Text(
                      'Record replacement',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                if (onVoid != null)
                  TextButton(
                    onPressed: onVoid,
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.dangerText,
                    ),
                    child: const Text(
                      'Void payment',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _VoidPaymentDialog extends StatefulWidget {
  const _VoidPaymentDialog({required this.transaction});

  final PaymentTransaction transaction;

  @override
  State<_VoidPaymentDialog> createState() => _VoidPaymentDialogState();
}

class _VoidPaymentDialogState extends State<_VoidPaymentDialog> {
  final TextEditingController _reasonController = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  void _confirm() {
    if (_reasonController.text.trim().isEmpty) {
      setState(() => _error = 'A written reason is required.');
      return;
    }
    Navigator.of(context).pop(_reasonController.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Text(
        'Void this payment?',
        style: AppTypography.h2.copyWith(fontSize: 18),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              'The original transaction of ${AppFormat.peso(widget.transaction.amountCentavos)} stays in the ledger as Voided. Record a replacement afterward if needed.',
              style: AppTypography.body.copyWith(
                color: AppColors.textSecondary,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 14),
            AppTextField(
              label: 'Reason for voiding',
              hint: 'e.g. Recorded the wrong amount',
              controller: _reasonController,
              maxLines: 2,
              maxLength: 200,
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
            'Cancel',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
        TextButton(
          onPressed: _confirm,
          style: TextButton.styleFrom(foregroundColor: AppColors.dangerText),
          child: const Text(
            'Void payment',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
        ),
      ],
    );
  }
}
