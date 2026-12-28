import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/status_mappers.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/status_pill.dart';
import '../../../data/models/billing.dart';
import '../../../data/repositories/billing_repository.dart';
import '../../../data/repositories/repository_exception.dart';

class TenantPeriodDetailScreen extends StatefulWidget {
  const TenantPeriodDetailScreen({super.key, required this.periodId});

  final String periodId;

  @override
  State<TenantPeriodDetailScreen> createState() =>
      _TenantPeriodDetailScreenState();
}

class _TenantPeriodDetailData {
  const _TenantPeriodDetailData({
    required this.period,
    required this.transactions,
  });

  final BillingPeriod period;
  final List<PaymentTransaction> transactions;
}

class _TenantPeriodDetailScreenState extends State<TenantPeriodDetailScreen> {
  late Future<_TenantPeriodDetailData> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<_TenantPeriodDetailData> _load() async {
    final BillingRepository repo = context.read<BillingRepository>();
    final BillingPeriod? period = await repo.getPeriodById(widget.periodId);
    if (period == null) {
      throw const RepositoryException('Billing period not found.');
    }
    final List<PaymentTransaction> transactions = await repo
        .getTransactionsForPeriod(period.id);
    return _TenantPeriodDetailData(period: period, transactions: transactions);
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
      body: FutureBuilder<_TenantPeriodDetailData>(
        future: _future,
        builder:
            (
              BuildContext context,
              AsyncSnapshot<_TenantPeriodDetailData> snapshot,
            ) {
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
                  action: AppButton(
                    label: 'Back',
                    onPressed: () => context.pop(),
                  ),
                );
              }
              final _TenantPeriodDetailData data = snapshot.data!;
              final BillingPeriod period = data.period;
              final double ratio = period.amountDueCentavos == 0
                  ? 0
                  : (period.paidCentavos / period.amountDueCentavos).clamp(
                      0.0,
                      1.0,
                    );
              final Set<String> replacedVoidIds = data.transactions
                  .where(
                    (PaymentTransaction t) =>
                        t.isRecorded && t.correctsTransactionId != null,
                  )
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
                    const SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceVariant,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        'Shared group ledger — payments are recorded once by the Owner for the whole household. No payer identity is shown.',
                        style: AppTypography.bodySmall.copyWith(height: 1.45),
                      ),
                    ),
                    const SectionHeader(title: 'Payment history'),
                    if (data.transactions.isEmpty)
                      AppCard(
                        padding: const EdgeInsets.all(14),
                        child: Text(
                          'No payments recorded yet. Recorded payments and any void or replacement history will appear here.',
                          style: AppTypography.bodySmall.copyWith(height: 1.45),
                        ),
                      )
                    else
                      for (final PaymentTransaction transaction
                          in data.transactions) ...<Widget>[
                        _TenantTransactionCard(
                          transaction: transaction,
                          replaced: replacedVoidIds.contains(transaction.id),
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

class _TenantTransactionCard extends StatelessWidget {
  const _TenantTransactionCard({
    required this.transaction,
    required this.replaced,
  });

  final PaymentTransaction transaction;
  final bool replaced;

  @override
  Widget build(BuildContext context) {
    final bool voided = !transaction.isRecorded;
    final bool isReplacement = transaction.correctsTransactionId != null;
    final String label;
    final StatusTone tone;
    if (voided) {
      label = replaced ? 'Replaced' : 'Voided';
      tone = replaced ? StatusTone.neutral : StatusTone.danger;
    } else if (isReplacement) {
      label = 'Replacement';
      tone = StatusTone.info;
    } else {
      label = 'Recorded';
      tone = StatusTone.success;
    }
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
              const SizedBox(width: 8),
              StatusPill(label: label, tone: tone),
            ],
          ),
          if (isReplacement) ...<Widget>[
            const SizedBox(height: 8),
            Text(
              'Replacement payment for a voided transaction.',
              style: AppTypography.bodySmall.copyWith(fontSize: 11.5),
            ),
          ],
          if (voided) ...<Widget>[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.surfaceVariant,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    transaction.voidedAt != null
                        ? 'Voided ${AppFormat.dateTime(transaction.voidedAt!)}'
                        : 'Voided by Owner',
                    style: const TextStyle(
                      fontFamily: AppTypography.family,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  if (transaction.voidReason != null) ...<Widget>[
                    const SizedBox(height: 2),
                    Text(
                      'Reason: ${transaction.voidReason}',
                      style: AppTypography.bodySmall.copyWith(height: 1.4),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
