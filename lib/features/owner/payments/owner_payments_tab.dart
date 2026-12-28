import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../app/state/app_session.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_tab_header.dart';
import '../../../core/widgets/billing_period_card.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/notification_bell.dart';
import '../../../core/widgets/section_header.dart';
import '../../../data/models/billing.dart';
import '../../../data/repositories/billing_repository.dart';

class OwnerPaymentsTab extends StatefulWidget {
  const OwnerPaymentsTab({
    super.key,
    required this.unreadCount,
    required this.onBell,
    required this.onSoon,
  });

  final int unreadCount;
  final VoidCallback onBell;
  final void Function(String label) onSoon;

  @override
  State<OwnerPaymentsTab> createState() => _OwnerPaymentsTabState();
}

class _OwnerPaymentsTabState extends State<OwnerPaymentsTab> {
  late final Future<List<BillingPeriod>> _future;

  @override
  void initState() {
    super.initState();
    final repo = context.read<BillingRepository>();
    final profile = context.read<AppSession>().profile;
    _future = profile == null
        ? Future<List<BillingPeriod>>.value(const <BillingPeriod>[])
        : repo.getPeriodsForOwner(profile.id);
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: Column(
        children: <Widget>[
          AppTabHeader(
            title: 'Payments',
            subtitle: 'Shared billing ledger by occupancy group',
            trailing: NotificationBell(
              unreadCount: widget.unreadCount,
              onTap: widget.onBell,
            ),
          ),
          Expanded(
            child: FutureBuilder<List<BillingPeriod>>(
              future: _future,
              builder:
                  (
                    BuildContext context,
                    AsyncSnapshot<List<BillingPeriod>> snapshot,
                  ) {
                    if (snapshot.connectionState != ConnectionState.done) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    final List<BillingPeriod> periods =
                        snapshot.data ?? const <BillingPeriod>[];
                    if (periods.isEmpty) {
                      return EmptyState(
                        icon: Icons.payments_outlined,
                        title: 'No billing periods yet',
                        message: 'Billing periods are generated automatically for active occupancy groups.',
                      );
                    }
                    final int outstanding = periods.fold<int>(
                      0,
                      (int sum, BillingPeriod p) =>
                          sum + (p.balanceCentavos > 0 ? p.balanceCentavos : 0),
                    );
                    final int withBalance = periods
                        .where((BillingPeriod p) => p.balanceCentavos > 0)
                        .length;

                    return ListView(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
                      children: <Widget>[
                        AppCard(
                          gradient: AppColors.heroGradient,
                          padding: const EdgeInsets.all(18),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              const Text(
                                'OUTSTANDING BALANCE',
                                style: TextStyle(
                                  fontFamily: AppTypography.family,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 1.2,
                                  color: AppColors.limeSoft,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                AppFormat.peso(outstanding),
                                style: AppTypography.money(
                                  size: 28,
                                  weight: FontWeight.w800,
                                  color: AppColors.limeCream,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '$withBalance billing period${withBalance == 1 ? '' : 's'} with a remaining balance',
                                style: TextStyle(
                                  fontFamily: AppTypography.family,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                  color: AppColors.limeCream.withValues(
                                    alpha: 0.72,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SectionHeader(title: 'Billing periods'),
                        for (final BillingPeriod period in periods) ...<Widget>[
                          BillingPeriodCard(
                            period: period,
                            onTap: () =>
                                widget.onSoon('Billing period details'),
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
