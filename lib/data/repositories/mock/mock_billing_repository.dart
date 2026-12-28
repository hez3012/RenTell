import '../../models/billing.dart';
import '../../models/occupancy_group.dart';
import '../billing_repository.dart';
import '../repository_exception.dart';
import 'mock_database.dart';

class MockBillingRepository implements BillingRepository {
  MockBillingRepository(this._db);

  final MockDatabase _db;

  Future<void> _delay([int milliseconds = 250]) =>
      Future<void>.delayed(Duration(milliseconds: milliseconds));

  @override
  Future<List<BillingPeriod>> getPeriodsForOwner(String ownerId) async {
    final List<String> ids = _db.groupIdsForOwner(ownerId);
    return _db.periods
        .where((BillingPeriod p) => ids.contains(p.groupId))
        .toList();
  }

  @override
  Future<List<BillingPeriod>> getPeriodsForGroup(String groupId) async {
    return _db.periods
        .where((BillingPeriod p) => p.groupId == groupId)
        .toList();
  }

  @override
  Future<BillingPeriod?> getPeriodById(String periodId) async {
    for (final BillingPeriod period in _db.periods) {
      if (period.id == periodId) return period;
    }
    return null;
  }

  @override
  Future<List<PaymentTransaction>> getTransactionsForPeriod(
    String periodId,
  ) async {
    final List<PaymentTransaction> items =
        _db.transactions
            .where((PaymentTransaction t) => t.billingPeriodId == periodId)
            .toList()
          ..sort(
            (PaymentTransaction a, PaymentTransaction b) =>
                b.recordedAt.compareTo(a.recordedAt),
          );
    return items;
  }

  @override
  Future<List<PaymentTransaction>> getTransactionsForGroup(
    String groupId,
  ) async {
    final List<String> periodIds = _db.periods
        .where((BillingPeriod p) => p.groupId == groupId)
        .map((BillingPeriod p) => p.id)
        .toList();
    return _db.transactions
        .where((PaymentTransaction t) => periodIds.contains(t.billingPeriodId))
        .toList()
      ..sort(
        (PaymentTransaction a, PaymentTransaction b) =>
            b.recordedAt.compareTo(a.recordedAt),
      );
  }

  @override
  Future<BillingPeriod> recordPayment({
    required String periodId,
    required int amountCentavos,
    required DateTime paymentReceivedAt,
    required String idempotencyKey,
    String? correctsTransactionId,
  }) async {
    await _delay(400);
    final int periodIndex = _db.periods.indexWhere(
      (BillingPeriod p) => p.id == periodId,
    );
    if (periodIndex == -1) {
      throw const RepositoryException('Billing period no longer exists.');
    }
    final BillingPeriod period = _db.periods[periodIndex];
    if (amountCentavos <= 0) {
      throw const RepositoryException(
        'Payment amount must be greater than ₱0.',
      );
    }
    final int remaining = period.balanceCentavos;
    if (remaining <= 0) {
      throw const RepositoryException(
        'This billing period is already fully paid.',
      );
    }
    if (amountCentavos > remaining) {
      throw const RepositoryException(
        'Payment cannot exceed the remaining balance for this period.',
      );
    }
    if (_db.transactions.any(
      (PaymentTransaction t) => t.id == idempotencyKey,
    )) {
      throw const RepositoryException(
        'Duplicate payment submission detected. Nothing was recorded twice.',
      );
    }
    OccupancyGroup? group;
    for (final OccupancyGroup g in _db.groups) {
      if (g.id == period.groupId) {
        group = g;
        break;
      }
    }
    if (group == null ||
        group.status == OccupancyStatus.setup ||
        group.status == OccupancyStatus.cancelled) {
      throw const RepositoryException(
        'Payments cannot be recorded for this occupancy group.',
      );
    }
    if (correctsTransactionId != null) {
      final bool validCorrection = _db.transactions.any(
        (PaymentTransaction t) =>
            t.id == correctsTransactionId &&
            t.billingPeriodId == periodId &&
            t.status == PaymentTransactionStatus.voided,
      );
      if (!validCorrection) {
        throw const RepositoryException(
          'The voided transaction for this replacement was not found.',
        );
      }
      final bool alreadyReplaced = _db.transactions.any(
        (PaymentTransaction t) =>
            t.status == PaymentTransactionStatus.recorded &&
            t.correctsTransactionId == correctsTransactionId,
      );
      if (alreadyReplaced) {
        throw const RepositoryException(
          'This voided payment already has a recorded replacement.',
        );
      }
    }
    final DateTime now = DateTime.now();
    _db.transactions.add(
      PaymentTransaction(
        id: idempotencyKey,
        billingPeriodId: periodId,
        amountCentavos: amountCentavos,
        paymentReceivedAt: paymentReceivedAt,
        recordedAt: now,
        correctsTransactionId: correctsTransactionId,
      ),
    );
    final BillingPeriod updated = _recalculate(period);
    _db.periods[periodIndex] = updated;
    return updated;
  }

  @override
  Future<void> voidPayment({
    required String transactionId,
    required String reason,
  }) async {
    await _delay(350);
    final int index = _db.transactions.indexWhere(
      (PaymentTransaction t) => t.id == transactionId,
    );
    if (index == -1) {
      throw const RepositoryException('Payment transaction not found.');
    }
    final PaymentTransaction transaction = _db.transactions[index];
    if (transaction.status != PaymentTransactionStatus.recorded) {
      throw const RepositoryException('Only recorded payments can be voided.');
    }
    final String trimmedReason = reason.trim();
    if (trimmedReason.isEmpty) {
      throw const RepositoryException(
        'A written reason is required to void a payment.',
      );
    }
    _db.transactions[index] = transaction.copyWith(
      status: PaymentTransactionStatus.voided,
      voidedAt: DateTime.now(),
      voidReason: trimmedReason,
    );
    final int periodIndex = _db.periods.indexWhere(
      (BillingPeriod p) => p.id == transaction.billingPeriodId,
    );
    if (periodIndex != -1) {
      _db.periods[periodIndex] = _recalculate(_db.periods[periodIndex]);
    }
  }

  BillingPeriod _recalculate(BillingPeriod period) {
    final int paid = _db.transactions
        .where(
          (PaymentTransaction t) =>
              t.billingPeriodId == period.id &&
              t.status == PaymentTransactionStatus.recorded,
        )
        .fold<int>(
          0,
          (int sum, PaymentTransaction t) => sum + t.amountCentavos,
        );
    final PaymentStatus status;
    if (paid >= period.amountDueCentavos) {
      status = PaymentStatus.fullyPaid;
    } else {
      final DateTime endOfDueDay = DateTime(
        period.dueDate.year,
        period.dueDate.month,
        period.dueDate.day,
        23,
        59,
        59,
      );
      if (DateTime.now().isAfter(endOfDueDay)) {
        status = PaymentStatus.overdue;
      } else if (paid > 0) {
        status = PaymentStatus.partiallyPaid;
      } else {
        status = PaymentStatus.unpaid;
      }
    }
    return period.copyWith(paidCentavos: paid, status: status);
  }
}
