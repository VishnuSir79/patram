import 'package:patram/features/premium/domain/entities/premium_entitlement.dart';

final class VerifyPlayPurchase {
  const VerifyPlayPurchase({required this.productId});

  final String productId;

  bool call(BillingPurchase purchase) {
    return purchase.productId == productId &&
        (purchase.status == BillingPurchaseStatus.purchased ||
            purchase.status == BillingPurchaseStatus.restored) &&
        purchase.verificationSource == 'google_play' &&
        purchase.serverVerificationData.trim().isNotEmpty;
  }
}
