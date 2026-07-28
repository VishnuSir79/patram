enum PremiumCapability { ocrSession, smartIdGeneration }

enum PremiumAccessOutcome { allowedPremium, allowedTrial, trialEnded }

/// Commercial capabilities that require a currently verified subscription.
enum PremiumFeature {
  unlimitedPages,
  unlimitedOcr,
  unlimitedSmartId,
  watermarkRemoval,
  customWatermark,
  pdfMerge,
  pdfCompression,
  insertPages,
  deletePages,
  replacePages,
  encryptedBackup,
  encryptedRestore,
}

/// Google Play subscription lifecycle states understood by Patram.
enum PremiumSubscriptionState {
  active,
  inGracePeriod,
  cancelled,
  pending,
  paused,
  onHold,
  expired,
  revoked,
  unknown,
}

abstract final class PremiumProducts {
  static const monthlySubscriptionId = 'patram_premium_monthly';
  static const androidPackageName = 'in.patram.app';
}

final class PremiumAccessDecision {
  const PremiumAccessDecision({
    required this.outcome,
    required this.used,
    required this.trialLimit,
  });

  final PremiumAccessOutcome outcome;
  final int used;
  final int trialLimit;

  bool get allowed => outcome != PremiumAccessOutcome.trialEnded;
  int get remaining => (trialLimit - used).clamp(0, trialLimit);
}

final class PremiumEntitlement {
  const PremiumEntitlement({
    required this.isPremium,
    required this.ocrSessionsUsed,
    required this.smartIdGenerationsUsed,
    required this.verifiedAt,
    required this.purchaseToken,
    required this.subscriptionState,
    required this.entitlementExpiresAt,
    required this.receiptValidUntil,
  });

  const PremiumEntitlement.free()
    : isPremium = false,
      ocrSessionsUsed = 0,
      smartIdGenerationsUsed = 0,
      verifiedAt = null,
      purchaseToken = null,
      subscriptionState = PremiumSubscriptionState.unknown,
      entitlementExpiresAt = null,
      receiptValidUntil = null;

  static const trialLimit = 2;

  final bool isPremium;
  final int ocrSessionsUsed;
  final int smartIdGenerationsUsed;
  final DateTime? verifiedAt;
  final String? purchaseToken;
  final PremiumSubscriptionState subscriptionState;
  final DateTime? entitlementExpiresAt;
  final DateTime? receiptValidUntil;

  /// Whether [feature] is available under this verified entitlement.
  bool allows(PremiumFeature feature) => isPremium;
}

/// Payload authenticated by Patram's production verification service.
final class VerifiedPremiumReceipt {
  const VerifiedPremiumReceipt({
    required this.signedReceipt,
    required this.productId,
    required this.packageName,
    required this.purchaseTokenHash,
    required this.state,
    required this.issuedAt,
    required this.entitlementExpiresAt,
    required this.receiptValidUntil,
  });

  final String signedReceipt;
  final String productId;
  final String packageName;
  final String purchaseTokenHash;
  final PremiumSubscriptionState state;
  final DateTime issuedAt;
  final DateTime entitlementExpiresAt;
  final DateTime receiptValidUntil;

  bool isEntitledAt(DateTime now) {
    final lifecycleAllowsAccess =
        state == PremiumSubscriptionState.active ||
        state == PremiumSubscriptionState.inGracePeriod ||
        state == PremiumSubscriptionState.cancelled;
    return lifecycleAllowsAccess &&
        now.isBefore(entitlementExpiresAt) &&
        now.isBefore(receiptValidUntil);
  }
}

final class PremiumProduct {
  const PremiumProduct({
    required this.id,
    required this.title,
    required this.description,
    required this.localizedPrice,
  });

  final String id;
  final String title;
  final String description;
  final String localizedPrice;
}

enum BillingPurchaseStatus { pending, purchased, restored, cancelled, error }

final class BillingPurchase {
  const BillingPurchase({
    required this.productId,
    required this.status,
    required this.purchaseId,
    required this.verificationSource,
    required this.serverVerificationData,
    required this.needsCompletion,
    required this.errorCode,
    required this.raw,
  });

  final String productId;
  final BillingPurchaseStatus status;
  final String? purchaseId;
  final String verificationSource;
  final String serverVerificationData;
  final bool needsCompletion;
  final String? errorCode;
  final Object raw;
}
