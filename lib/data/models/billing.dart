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

  BillingPeriod copyWith({int? paidCentavos, PaymentStatus? status}) {
    return BillingPeriod(
      id: id,
      groupId: groupId,
      groupName: groupName,
      propertyName: propertyName,
      roomLabel: roomLabel,
      periodLabel: periodLabel,
      dueDate: dueDate,
      amountDueCentavos: amountDueCentavos,
      paidCentavos: paidCentavos ?? this.paidCentavos,
      status: status ?? this.status,
    );
  }
}

enum PaymentTransactionStatus { recorded, voided }

extension PaymentTransactionStatusLabel on PaymentTransactionStatus {
  String get label => switch (this) {
    PaymentTransactionStatus.recorded => 'Recorded',
    PaymentTransactionStatus.voided => 'Voided',
  };
}

class PaymentTransaction {
  const PaymentTransaction({
    required this.id,
    required this.billingPeriodId,
    required this.amountCentavos,
    required this.paymentReceivedAt,
    required this.recordedAt,
    this.status = PaymentTransactionStatus.recorded,
    this.voidedAt,
    this.voidReason,
    this.correctsTransactionId,
  });

  final String id;
  final String billingPeriodId;
  final int amountCentavos;
  final DateTime paymentReceivedAt;
  final DateTime recordedAt;
  final PaymentTransactionStatus status;
  final DateTime? voidedAt;
  final String? voidReason;
  final String? correctsTransactionId;

  bool get isRecorded => status == PaymentTransactionStatus.recorded;

  PaymentTransaction copyWith({
    PaymentTransactionStatus? status,
    DateTime? voidedAt,
    String? voidReason,
  }) {
    return PaymentTransaction(
      id: id,
      billingPeriodId: billingPeriodId,
      amountCentavos: amountCentavos,
      paymentReceivedAt: paymentReceivedAt,
      recordedAt: recordedAt,
      status: status ?? this.status,
      voidedAt: voidedAt ?? this.voidedAt,
      voidReason: voidReason ?? this.voidReason,
      correctsTransactionId: correctsTransactionId,
    );
  }
}
