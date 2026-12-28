import '../../models/billing.dart';
import '../billing_repository.dart';
import 'mock_database.dart';

class MockBillingRepository implements BillingRepository {
  MockBillingRepository(this._db);

  final MockDatabase _db;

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
}
