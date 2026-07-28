import 'package:patram/features/premium/domain/entities/premium_entitlement.dart';

abstract interface class PremiumAccessRepository {
  Future<PremiumEntitlement> read();

  Future<PremiumAccessDecision> request(
    PremiumCapability capability, {
    required String operationId,
  });

  Future<PremiumEntitlement> applyVerifiedReceipt({
    required String purchaseToken,
    required VerifiedPremiumReceipt receipt,
  });

  Future<String?> readPurchaseToken();

  Future<PremiumEntitlement> revoke({bool retainPurchaseToken = true});
}
