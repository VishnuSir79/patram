import 'package:patram/features/premium/domain/entities/premium_entitlement.dart';

enum PurchaseVerificationFailureKind {
  unconfigured,
  unavailable,
  rejected,
  invalidReceipt,
}

final class PurchaseVerificationFailure implements Exception {
  const PurchaseVerificationFailure({required this.kind, required this.code});

  final PurchaseVerificationFailureKind kind;
  final String code;

  @override
  String toString() => 'PurchaseVerificationFailure($code)';
}

/// Verifies the signature and commercial scope of one entitlement receipt.
abstract interface class EntitlementReceiptVerifier {
  bool get isConfigured;

  Future<VerifiedPremiumReceipt> verify(String signedReceipt);
}

/// Trusted server boundary for Google Play purchase and lifecycle checks.
abstract interface class PurchaseVerificationRepository {
  bool get isConfigured;

  Future<void> prepare();

  Future<VerifiedPremiumReceipt> verifyPurchase(BillingPurchase purchase);

  Future<VerifiedPremiumReceipt> synchronize(String purchaseToken);
}
