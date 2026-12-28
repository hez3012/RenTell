import 'package:supabase_flutter/supabase_flutter.dart';

import '../../models/billing.dart';
import '../billing_repository.dart';
import '../repository_exception.dart';
import 'supabase_mappers.dart';

class SupabaseBillingRepository implements BillingRepository {
  SupabaseBillingRepository(this._client);

  final SupabaseClient _client;

  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on PostgrestException catch (error) {
      throw RepositoryException(error.message);
    }
  }

  @override
  Future<List<BillingPeriod>> getPeriodsForOwner(String ownerId) {
    return _guard(() async {
      final dynamic propertiesRaw = await _client
          .from('properties')
          .select('id')
          .eq('owner_id', ownerId);
      final List<String> propertyIds = listOfMaps(propertiesRaw)
          .map((Map<String, dynamic> p) => p['id'] as String)
          .toList();
      if (propertyIds.isEmpty) return const <BillingPeriod>[];
      final dynamic groupsRaw = await _client
          .from('occupancy_group_summaries')
          .select('id')
          .inFilter('property_id', propertyIds);
      final List<String> groupIds = listOfMaps(groupsRaw)
          .map((Map<String, dynamic> g) => g['id'] as String)
          .toList();
      if (groupIds.isEmpty) return const <BillingPeriod>[];
      final dynamic raw = await _client
          .from('billing_period_details')
          .select()
          .inFilter('group_id', groupIds)
          .order('period_key', ascending: false);
      return listOfMaps(raw).map(billingPeriodFromMap).toList();
    });
  }

  @override
  Future<List<BillingPeriod>> getPeriodsForGroup(String groupId) {
    return _guard(() async {
      final dynamic raw = await _client
          .from('billing_period_details')
          .select()
          .eq('group_id', groupId)
          .order('period_key', ascending: false);
      return listOfMaps(raw).map(billingPeriodFromMap).toList();
    });
  }

  @override
  Future<BillingPeriod?> getPeriodById(String periodId) {
    return _guard(() async {
      final Map<String, dynamic>? row = mapOrNull(
        await _client
            .from('billing_period_details')
            .select()
            .eq('id', periodId)
            .maybeSingle(),
      );
      return row == null ? null : billingPeriodFromMap(row);
    });
  }

  @override
  Future<List<PaymentTransaction>> getTransactionsForPeriod(String periodId) {
    return _guard(() async {
      final dynamic raw = await _client
          .from('payment_transactions')
          .select()
          .eq('billing_period_id', periodId)
          .order('recorded_at', ascending: false);
      return listOfMaps(raw).map(paymentTransactionFromMap).toList();
    });
  }

  @override
  Future<List<PaymentTransaction>> getTransactionsForGroup(String groupId) {
    return _guard(() async {
      final dynamic periodsRaw = await _client
          .from('billing_period_summaries')
          .select('id')
          .eq('group_id', groupId);
      final List<String> periodIds = listOfMaps(periodsRaw)
          .map((Map<String, dynamic> p) => p['id'] as String)
          .toList();
      if (periodIds.isEmpty) return const <PaymentTransaction>[];
      final dynamic raw = await _client
          .from('payment_transactions')
          .select()
          .inFilter('billing_period_id', periodIds)
          .order('recorded_at', ascending: false);
      return listOfMaps(raw).map(paymentTransactionFromMap).toList();
    });
  }

  @override
  Future<BillingPeriod> recordPayment({
    required String periodId,
    required int amountCentavos,
    required DateTime paymentReceivedAt,
    required String idempotencyKey,
    String? correctsTransactionId,
  }) {
    return _guard(() async {
      await _client.rpc(
        'record_payment',
        params: <String, dynamic>{
          'p_period_id': periodId,
          'p_amount_centavos': amountCentavos,
          'p_payment_received_at': paymentReceivedAt.toUtc().toIso8601String(),
          'p_idempotency_key': idempotencyKey,
          'p_corrects_transaction_id': correctsTransactionId,
        },
      );
      final BillingPeriod? updated = await getPeriodById(periodId);
      if (updated == null) {
        throw const RepositoryException('Billing period no longer exists.');
      }
      return updated;
    });
  }

  @override
  Future<void> voidPayment({
    required String transactionId,
    required String reason,
  }) {
    return _guard(() async {
      await _client.rpc(
        'void_payment',
        params: <String, dynamic>{
          'p_transaction_id': transactionId,
          'p_reason': reason,
        },
      );
    });
  }
}
