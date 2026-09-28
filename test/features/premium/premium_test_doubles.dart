import 'dart:convert';

import 'package:cryptography/cryptography.dart';
import 'package:patram/features/premium/domain/entities/premium_entitlement.dart';
import 'package:patram/features/premium/domain/repositories/premium_access_repository.dart';
import 'package:patram/features/premium/domain/repositories/purchase_verification_repository.dart';

final class TestReceiptVerifier implements EntitlementReceiptVerifier {
  final Map<String, VerifiedPremiumReceipt> _receipts = {};
  var _sequence = 0;

  @override
  bool get isConfigured => true;

  Future<VerifiedPremiumReceipt> issue({
    required String purchaseToken,
    PremiumSubscriptionState state = PremiumSubscriptionState.active,
    DateTime? issuedAt,
    DateTime? entitlementExpiresAt,
    DateTime? receiptValidUntil,
  }) async {
    final now = issuedAt ?? DateTime.utc(2026, 7, 27);
    final digest = await Sha256().hash(utf8.encode(purchaseToken));
    final hash = digest.bytes
        .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
        .join();
    _sequence += 1;
    final signed = 'test-signed-receipt-$_sequence';
    final receipt = VerifiedPremiumReceipt(
      signedReceipt: signed,
      productId: PremiumProducts.monthlySubscriptionId,
      packageName: PremiumProducts.androidPackageName,
      purchaseTokenHash: hash,
      state: state,
      issuedAt: now,
      entitlementExpiresAt:
          entitlementExpiresAt ?? now.add(const Duration(days: 30)),
      receiptValidUntil: receiptValidUntil ?? now.add(const Duration(days: 1)),
    );
    _receipts[signed] = receipt;
    return receipt;
  }

  @override
  Future<VerifiedPremiumReceipt> verify(String signedReceipt) async {
    final receipt = _receipts[signedReceipt];
    if (receipt == null) {
      throw const PurchaseVerificationFailure(
        kind: PurchaseVerificationFailureKind.invalidReceipt,
        code: 'test_receipt_invalid',
      );
    }
    return receipt;
  }
}

final class TestPurchaseVerificationRepository
    implements PurchaseVerificationRepository {
  TestPurchaseVerificationRepository(this.receipt);

  VerifiedPremiumReceipt receipt;
  var verifyCalls = 0;
  var synchronizeCalls = 0;

  @override
  bool get isConfigured => true;

  @override
  Future<void> prepare() async {}

  @override
  Future<VerifiedPremiumReceipt> synchronize(String purchaseToken) async {
    synchronizeCalls += 1;
    return receipt;
  }

  @override
  Future<VerifiedPremiumReceipt> verifyPurchase(
    BillingPurchase purchase,
  ) async {
    verifyCalls += 1;
    return receipt;
  }
}

final class StaticPremiumAccessRepository implements PremiumAccessRepository {
  StaticPremiumAccessRepository({required bool premium})
    : entitlement = PremiumEntitlement(
        isPremium: premium,
        ocrSessionsUsed: 0,
        smartIdGenerationsUsed: 0,
        verifiedAt: premium ? DateTime.utc(2026, 7, 27) : null,
        purchaseToken: premium ? 'test-token' : null,
        subscriptionState: premium
            ? PremiumSubscriptionState.active
            : PremiumSubscriptionState.unknown,
        entitlementExpiresAt: premium ? DateTime.utc(2026, 8, 27) : null,
        receiptValidUntil: premium ? DateTime.utc(2026, 7, 28) : null,
      );

  PremiumEntitlement entitlement;

  @override
  Future<PremiumEntitlement> applyVerifiedReceipt({
    required String purchaseToken,
    required VerifiedPremiumReceipt receipt,
  }) async {
    return entitlement;
  }

  @override
  Future<PremiumEntitlement> read() async => entitlement;

  @override
  Future<String?> readPurchaseToken() async => entitlement.purchaseToken;

  @override
  Future<PremiumAccessDecision> request(
    PremiumCapability capability, {
    required String operationId,
  }) async {
    return PremiumAccessDecision(
      outcome: entitlement.isPremium
          ? PremiumAccessOutcome.allowedPremium
          : PremiumAccessOutcome.allowedTrial,
      used: 0,
      trialLimit: PremiumEntitlement.trialLimit,
    );
  }

  @override
  Future<PremiumEntitlement> revoke({bool retainPurchaseToken = true}) async {
    return entitlement;
  }
}
