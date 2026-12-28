import 'package:flutter/material.dart';

import '../../data/models/billing.dart';
import '../../data/models/enrollment_request.dart';
import '../../data/models/incident.dart';
import '../../data/models/invitation.dart';
import '../../data/models/move_out_request.dart';
import '../../data/models/room.dart';
import '../../data/models/room_condition.dart';
import '../widgets/status_pill.dart';

StatusTone paymentTone(PaymentStatus status) => switch (status) {
  PaymentStatus.unpaid => StatusTone.neutral,
  PaymentStatus.partiallyPaid => StatusTone.warning,
  PaymentStatus.fullyPaid => StatusTone.success,
  PaymentStatus.overdue => StatusTone.danger,
};

StatusTone incidentTone(IncidentStatus status) => switch (status) {
  IncidentStatus.submitted => StatusTone.neutral,
  IncidentStatus.underReview => StatusTone.warning,
  IncidentStatus.inProgress => StatusTone.info,
  IncidentStatus.resolved => StatusTone.success,
};

IconData incidentCategoryIcon(IncidentCategory category) => switch (category) {
  IncidentCategory.damage => Icons.home_repair_service_outlined,
  IncidentCategory.missingItem => Icons.inventory_2_outlined,
  IncidentCategory.maintenance => Icons.build_outlined,
  IncidentCategory.safetySecurity => Icons.shield_outlined,
  IncidentCategory.cleanliness => Icons.cleaning_services_outlined,
  IncidentCategory.other => Icons.more_horiz_rounded,
};

StatusTone moveOutTone(MoveOutStatus status) => switch (status) {
  MoveOutStatus.pendingReview => StatusTone.warning,
  MoveOutStatus.approvedScheduled => StatusTone.info,
  MoveOutStatus.completed => StatusTone.success,
  MoveOutStatus.rejected => StatusTone.danger,
  MoveOutStatus.withdrawn => StatusTone.neutral,
  MoveOutStatus.cancelled => StatusTone.neutral,
  MoveOutStatus.expired => StatusTone.danger,
};

StatusTone conditionTone(RoomConditionStatus status) => switch (status) {
  RoomConditionStatus.draft => StatusTone.neutral,
  RoomConditionStatus.awaitingAcknowledgment => StatusTone.warning,
  RoomConditionStatus.acknowledged => StatusTone.success,
  RoomConditionStatus.unacknowledgedClosed => StatusTone.danger,
};

StatusTone roomAvailabilityTone(RoomAvailability availability) =>
    switch (availability) {
      RoomAvailability.vacant => StatusTone.neutral,
      RoomAvailability.reserved => StatusTone.warning,
      RoomAvailability.occupied => StatusTone.success,
    };

StatusTone invitationTone(InvitationStatus status) => switch (status) {
  InvitationStatus.active => StatusTone.success,
  InvitationStatus.used => StatusTone.neutral,
  InvitationStatus.revoked => StatusTone.danger,
  InvitationStatus.expired => StatusTone.neutral,
};

StatusTone enrollmentRequestTone(EnrollmentRequestStatus status) =>
    switch (status) {
      EnrollmentRequestStatus.pending => StatusTone.warning,
      EnrollmentRequestStatus.accepted => StatusTone.success,
      EnrollmentRequestStatus.rejected => StatusTone.danger,
      EnrollmentRequestStatus.cancelled => StatusTone.neutral,
    };
