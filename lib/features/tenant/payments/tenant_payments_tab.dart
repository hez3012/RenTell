import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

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
import '../../../data/models/occupancy_group.dart';
import '../../../data/models/user_profile.dart';
import '../../../data/repositories/billing_repository.dart';
import '../../../data/repositories/occupancy_repository.dart';

class TenantPaymentsTab extends StatefulWidget {
  const TenantPaymentsTab({
    super.key,
    required this.profile,
    required this.unreadCount,
    required this.onBell,
  });

  final UserProfile profile;
  final int unreadCount;
  final VoidCallback onBell;

  @override
  State<TenantPaymentsTab> createState() => _TenantPaymentsTabState();
}

class _TenantPaymentsTabState extends State<TenantPaymentsTab> {
  late Future<List<BillingPeriod>> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<List<BillingPeriod>> _load() async {
    final OccupancyRepository occupancyRepo = context
        .read<OccupancyRepository>();
    final BillingRepository billingRepo = context.read<BillingRepository>();
    final OccupancyGroup? group = await occupancyRepo.getActiveGroupForTenant(
      widget.profile.id,
    );
    if (group == null) return const <BillingPeriod>[];
    return billingRepo.getPeriodsForGroup(group.id);
  }

  void _reload() {
    setState(() {
      _future = _load();
    });
  }

  Future<void> _openPeriod(BillingPeriod period) async {
    await context.push('/tenant/payments/${period.id}');
    if (mounted) _reload();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: Column(
        children: <Widget>[
          AppTabHeader(
            title: 'Payments',
            subtitle: 'Shared ledger for your household',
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
                      return const EmptyState(
                        icon: Icons.account_balance_wallet_outlined,
                        title: 'No billing periods yet',
                        message: 'When the Owner activates your occupancy group, your shared billing periods will appear here.',
                      );
                    }
                    final int balance = periods.fold<int>(
                      0,
                      (int sum, BillingPeriod p) =>
                          sum + (p.balanceCentavos > 0 ? p.balanceCentavos : 0),
                    );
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
                                AppFormat.peso(balance),
                                style: AppTypography.money(
                                  size: 28,
                                  weight: FontWeight.w800,
                                  color: AppColors.limeCream,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Shared across all active members of your group.',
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
                            onTap: () => _openPeriod(period),
                          ),
                          const SizedBox(height: 12),
                        ],
                        const SizedBox(height: 4),
                        Text(
                          'Every payment recorded by the Owner appears once on the shared ledger. '
                          'Payments are tracked at the room level — no payer identity is shown.',
                          style: AppTypography.bodySmall.copyWith(height: 1.45),
                        ),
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
