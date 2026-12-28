enum PaymentStatus { unpaid, partiallyPaid, fullyPaid, overdue }

extension PaymentStatusLabel on PaymentStatus {
  String get label => switch (this) {
    PaymentStatus.unpaid => 'Unpaid',
    PaymentStatus.partiallyPaid => 'Partially Paid',
    PaymentStatus.fullyPaid => 'Fully Paid',
    PaymentStatus.overdue => 'Overdue',
  };
}

class BillingPeriod {
  const BillingPeriod({
    required this.id,
    required this.groupId,
    required this.groupName,
    required this.propertyName,
    required this.roomLabel,
    required this.periodLabel,
    required this.dueDate,
    required this.amountDueCentavos,
    required this.paidCentavos,
    required this.status,
  });

  final String id;
  final String groupId;
  final String groupName;
  final String propertyName;
  final String roomLabel;
  final String periodLabel;
  final DateTime dueDate;
  final int amountDueCentavos;
  final int paidCentavos;
  final PaymentStatus status;

  int get balanceCentavos => amountDueCentavos - paidCentavos;
}
