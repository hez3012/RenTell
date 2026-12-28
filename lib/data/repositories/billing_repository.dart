import '../models/billing.dart';

abstract class BillingRepository {
  Future<List<BillingPeriod>> getPeriodsForOwner(String ownerId);

  Future<List<BillingPeriod>> getPeriodsForGroup(String groupId);
}
