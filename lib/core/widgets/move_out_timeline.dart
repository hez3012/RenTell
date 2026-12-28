import 'package:flutter/material.dart';

import '../../data/models/move_out_request.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import '../utils/formatters.dart';

/// Vertical event timeline shared by Owner and Tenant move-out detail views.
class MoveOutTimeline extends StatelessWidget {
  const MoveOutTimeline({super.key, required this.entries});

  final List<MoveOutHistoryEntry> entries;

  @override
  Widget build(BuildContext context) {
    if (entries.isEmpty) {
      return Text('No request history yet.', style: AppTypography.bodySmall);
    }
    return Column(
      children: <Widget>[
        for (int i = 0; i < entries.length; i++)
          _MoveOutTimelineEntry(
            entry: entries[i],
            isLast: i == entries.length - 1,
          ),
      ],
    );
  }
}

class _MoveOutTimelineEntry extends StatelessWidget {
  const _MoveOutTimelineEntry({required this.entry, required this.isLast});

  final MoveOutHistoryEntry entry;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final String? transition =
        entry.fromStatus == null || entry.toStatus == null
        ? null
        : entry.fromStatus == entry.toStatus
        ? entry.toStatus!.label
        : '${entry.fromStatus!.label} → ${entry.toStatus!.label}';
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
                  color: entry.eventType == MoveOutEventType.submitted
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
                  transition == null
                      ? entry.eventType.label
                      : '${entry.eventType.label} · $transition',
                  style: const TextStyle(
                    fontFamily: AppTypography.family,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${entry.actorName} (${entry.actorRole}) · ${AppFormat.dateTime(entry.createdAt)}',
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
