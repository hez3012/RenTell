import '../models/billing.dart';

abstract class BillingRepository {
  Future<List<BillingPeriod>> getPeriodsForOwner(String ownerId);

  Future<List<BillingPeriod>> getPeriodsForGroup(String groupId);

  Future<BillingPeriod?> getPeriodById(String periodId);

  Future<List<PaymentTransaction>> getTransactionsForPeriod(String periodId);

  Future<List<PaymentTransaction>> getTransactionsForGroup(String groupId);

  Future<BillingPeriod> recordPayment({
    required String periodId,
    required int amountCentavos,
    required DateTime paymentReceivedAt,
    required String idempotencyKey,
    String? correctsTransactionId,
  });

  Future<void> voidPayment({
    required String transactionId,
    required String reason,
  });
}
