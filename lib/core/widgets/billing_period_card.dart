import 'package:flutter/material.dart';

import '../../data/models/billing.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import '../utils/formatters.dart';
import '../utils/status_mappers.dart';
import 'app_card.dart';
import 'status_pill.dart';

/// Billing-period summary card shared by Owner and Tenant payment lists.
class BillingPeriodCard extends StatelessWidget {
  const BillingPeriodCard({super.key, required this.period, this.onTap});

  final BillingPeriod period;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final bool hasBalance = period.balanceCentavos > 0;
    final double ratio = period.amountDueCentavos == 0
        ? 0
        : (period.paidCentavos / period.amountDueCentavos).clamp(0.0, 1.0);

    return AppCard(
      padding: const EdgeInsets.all(14),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      period.groupName,
                      style: AppTypography.title.copyWith(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${period.propertyName} · ${period.roomLabel}',
                      style: AppTypography.bodySmall,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              StatusPill(
                label: period.status.label,
                tone: paymentTone(period.status),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              Expanded(
                child: Text(
                  '${period.periodLabel} · Due ${AppFormat.date(period.dueDate)}',
                  style: const TextStyle(
                    fontFamily: AppTypography.family,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: <Widget>[
                  Text(
                    AppFormat.peso(
                      hasBalance
                          ? period.balanceCentavos
                          : period.amountDueCentavos,
                    ),
                    style: AppTypography.money(
                      size: 16,
                      weight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    hasBalance ? 'remaining balance' : 'paid in full',
                    style: const TextStyle(
                      fontFamily: AppTypography.family,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w500,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: ratio,
              minHeight: 6,
              backgroundColor: AppColors.limeCream,
              valueColor: const AlwaysStoppedAnimation<Color>(AppColors.olive),
            ),
          ),
        ],
      ),
    );
  }
}
