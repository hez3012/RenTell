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
import '../../../data/models/move_out_request.dart';
import '../../../data/repositories/occupancy_repository.dart';

class OwnerMoveOutRequestsScreen extends StatefulWidget {
  const OwnerMoveOutRequestsScreen({super.key});

  @override
  State<OwnerMoveOutRequestsScreen> createState() =>
      _OwnerMoveOutRequestsScreenState();
}

class _OwnerMoveOutRequestsScreenState
    extends State<OwnerMoveOutRequestsScreen> {
  late Future<List<MoveOutRequest>> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<List<MoveOutRequest>> _load() async {
    final String? ownerId = context.read<AppSession>().profile?.id;
    if (ownerId == null) return const <MoveOutRequest>[];
    final List<MoveOutRequest> items = await context
        .read<OccupancyRepository>()
        .getMoveOutRequestsForOwner(ownerId);
    items.sort(
      (MoveOutRequest a, MoveOutRequest b) =>
          a.effectiveDepartureAt.compareTo(b.effectiveDepartureAt),
    );
    return items;
  }

  void _reload() {
    setState(() {
      _future = _load();
    });
  }

  Future<void> _open(MoveOutRequest request) async {
    await context.push('/owner/move-out-requests/${request.id}');
    if (mounted) _reload();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Move-out requests'),
        leading: IconButton(
          tooltip: 'Back',
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => context.pop(),
        ),
      ),
      body: FutureBuilder<List<MoveOutRequest>>(
        future: _future,
        builder: (BuildContext context, AsyncSnapshot<List<MoveOutRequest>> snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          final List<MoveOutRequest> requests =
              snapshot.data ?? const <MoveOutRequest>[];
          if (requests.isEmpty) {
            return EmptyState(
              icon: Icons.meeting_room_outlined,
              title: 'No move-out requests',
              message: 'Requests submitted by Additional Tenants will appear here, nearest requested departure first.',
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
              Text(
                'Nearest requested departure first. Requests are private to the requesting Tenant and you.',
                style: AppTypography.bodySmall.copyWith(height: 1.45),
              ),
              const SizedBox(height: 12),
              for (final MoveOutRequest request in requests) ...<Widget>[
                AppCard(
                  padding: const EdgeInsets.all(14),
                  onTap: () => _open(request),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: AppColors.limeCream,
                          borderRadius: BorderRadius.circular(13),
                        ),
                        child: const Icon(
                          Icons.door_front_door_outlined,
                          size: 21,
                          color: AppColors.forestDeep,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              request.tenantName,
                              style: AppTypography.title.copyWith(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${request.groupName} · ${request.roomLabel}',
                              style: AppTypography.bodySmall,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              request.status == MoveOutStatus.approvedScheduled
                                  ? 'Approved departure: ${AppFormat.dateTime(request.effectiveDepartureAt)}'
                                  : 'Requested: ${AppFormat.dateTime(request.requestedDepartureAt)}',
                              style: const TextStyle(
                                fontFamily: AppTypography.family,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w500,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      StatusPill(
                        label: request.status.label,
                        tone: moveOutTone(request.status),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
              ],
            ],
          );
        },
      ),
    );
  }
}
