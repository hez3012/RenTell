import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app/state/app_session.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/billing_period_card.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../data/models/billing.dart';
import '../../../data/models/occupancy_group.dart';
import '../../../data/repositories/billing_repository.dart';
import '../../../data/repositories/occupancy_repository.dart';

class ClosedReceivablesScreen extends StatefulWidget {
  const ClosedReceivablesScreen({super.key});

  @override
  State<ClosedReceivablesScreen> createState() =>
      _ClosedReceivablesScreenState();
}

class _ClosedReceivablesData {
  const _ClosedReceivablesData({
    required this.closedGroupCount,
    required this.periods,
  });

  final int closedGroupCount;
  final List<BillingPeriod> periods;

  int get totalBalance => periods.fold<int>(
    0,
    (int sum, BillingPeriod p) => sum + p.balanceCentavos,
  );
}

class _ClosedReceivablesScreenState extends State<ClosedReceivablesScreen> {
  late Future<_ClosedReceivablesData> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<_ClosedReceivablesData> _load() async {
    final String? ownerId = context.read<AppSession>().profile?.id;
    if (ownerId == null) {
      return const _ClosedReceivablesData(
        closedGroupCount: 0,
        periods: <BillingPeriod>[],
      );
    }
    final OccupancyRepository occupancyRepo = context
        .read<OccupancyRepository>();
    final BillingRepository billingRepo = context.read<BillingRepository>();
    final List<OccupancyGroup> groups = await occupancyRepo.getGroupsForOwner(
      ownerId,
    );
    final List<String> closedGroupIds = groups
        .where((OccupancyGroup g) => g.status == OccupancyStatus.closed)
        .map((OccupancyGroup g) => g.id)
        .toList();
    final List<BillingPeriod> periods = await billingRepo.getPeriodsForOwner(
      ownerId,
    );
    final List<BillingPeriod> unpaid = periods
        .where(
          (BillingPeriod p) =>
              closedGroupIds.contains(p.groupId) && p.balanceCentavos > 0,
        )
        .toList();
    return _ClosedReceivablesData(
      closedGroupCount: closedGroupIds.length,
      periods: unpaid,
    );
  }

  void _reload() {
    setState(() {
      _future = _load();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Closed groups & receivables'),
        leading: IconButton(
          tooltip: 'Back',
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => context.pop(),
        ),
      ),
      body: FutureBuilder<_ClosedReceivablesData>(
        future: _future,
        builder:
            (
              BuildContext context,
              AsyncSnapshot<_ClosedReceivablesData> snapshot,
            ) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const Center(child: CircularProgressIndicator());
              }
              final _ClosedReceivablesData data =
                  snapshot.data ??
                  const _ClosedReceivablesData(
                    closedGroupCount: 0,
                    periods: <BillingPeriod>[],
                  );
              if (data.periods.isEmpty) {
                return EmptyState(
                  icon: Icons.inventory_2_outlined,
                  title: 'No outstanding receivables',
                  message: 'Closed groups with unpaid balances will appear here. Reminders stop for closed groups, but recorded balances remain payable by the Owner.',
                  action: AppButton(
                    label: 'Back',
                    variant: AppButtonVariant.secondary,
                    onPressed: () => context.pop(),
                  ),
                );
              }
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
                          'CLOSED-GROUP RECEIVABLES',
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
                          AppFormat.peso(data.totalBalance),
                          style: AppTypography.money(
                            size: 28,
                            weight: FontWeight.w800,
                            color: AppColors.limeCream,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${data.periods.length} unpaid period${data.periods.length == 1 ? '' : 's'} across ${data.closedGroupCount} closed group${data.closedGroupCount == 1 ? '' : 's'}',
                          style: TextStyle(
                            fontFamily: AppTypography.family,
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: AppColors.limeCream.withValues(alpha: 0.72),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Closed groups no longer receive payment reminders. You can still record payments against their unpaid billing periods; history remains preserved.',
                    style: AppTypography.bodySmall.copyWith(height: 1.45),
                  ),
                  const SizedBox(height: 16),
                  for (final BillingPeriod period in data.periods) ...<Widget>[
                    BillingPeriodCard(
                      period: period,
                      onTap: () async {
                        await context.push('/owner/payments/${period.id}');
                        if (mounted) _reload();
                      },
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
