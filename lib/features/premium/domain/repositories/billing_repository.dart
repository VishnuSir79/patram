import 'package:patram/features/premium/domain/entities/premium_entitlement.dart';

abstract interface class BillingRepository {
  Stream<BillingPurchase> get purchases;

  Future<bool> isAvailable();

  Future<PremiumProduct?> loadPremiumProduct();

  Future<void> purchase(PremiumProduct product);

  Future<void> restore();

  Future<void> complete(BillingPurchase purchase);

  Future<void> dispose();
}
