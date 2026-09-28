import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:patram/core/security/secure_storage.dart';
import 'package:patram/features/premium/data/repositories/ed25519_entitlement_receipt_verifier.dart';
import 'package:patram/features/premium/data/repositories/encrypted_premium_access_repository.dart';
import 'package:patram/features/premium/data/repositories/google_play_billing_repository.dart';
import 'package:patram/features/premium/data/repositories/google_play_integrity_repository.dart';
import 'package:patram/features/premium/data/repositories/remote_purchase_verification_repository.dart';
import 'package:patram/features/premium/domain/entities/premium_entitlement.dart';
import 'package:patram/features/premium/domain/repositories/app_integrity_repository.dart';
import 'package:patram/features/premium/domain/repositories/billing_repository.dart';
import 'package:patram/features/premium/domain/repositories/premium_access_repository.dart';
import 'package:patram/features/premium/domain/repositories/purchase_verification_repository.dart';
import 'package:patram/features/premium/presentation/providers/premium_state.dart';

final entitlementReceiptVerifierProvider = Provider<EntitlementReceiptVerifier>(
  (ref) {
    return Ed25519EntitlementReceiptVerifier();
  },
);

final purchaseVerificationRepositoryProvider =
    Provider<PurchaseVerificationRepository>((ref) {
      return RemotePurchaseVerificationRepository(
        receiptVerifier: ref.watch(entitlementReceiptVerifierProvider),
        appIntegrity: ref.watch(appIntegrityRepositoryProvider),
      );
    });

final appIntegrityRepositoryProvider = Provider<AppIntegrityRepository>((ref) {
  return GooglePlayIntegrityRepository();
});

final premiumAccessRepositoryProvider = Provider<PremiumAccessRepository>((
  ref,
) {
  return EncryptedPremiumAccessRepository(
    ref.watch(secureStorageProvider),
    receiptVerifier: ref.watch(entitlementReceiptVerifierProvider),
  );
});

final billingRepositoryProvider = Provider<BillingRepository>((ref) {
  return GooglePlayBillingRepository();
});

final premiumControllerProvider =
    NotifierProvider<PremiumController, PremiumState>(PremiumController.new);

final premiumEntitlementProvider = Provider<PremiumEntitlement>((ref) {
  return ref.watch(
    premiumControllerProvider.select((state) => state.entitlement),
  );
});

final class PremiumController extends Notifier<PremiumState> {
  late final PremiumAccessRepository _access;
  late final BillingRepository _billing;
  late final PurchaseVerificationRepository _verification;
  StreamSubscription<BillingPurchase>? _purchaseSubscription;

  @override
  PremiumState build() {
    _access = ref.watch(premiumAccessRepositoryProvider);
    _billing = ref.watch(billingRepositoryProvider);
    _verification = ref.watch(purchaseVerificationRepositoryProvider);
    _purchaseSubscription = _billing.purchases.listen(
      (purchase) => unawaited(_handlePurchase(purchase)),
      onError: (_) {
        if (ref.mounted) {
          state = state.copyWith(
            status: PremiumStatus.failed,
            failureCode: 'billing_purchase_stream_failed',
            revision: state.revision + 1,
          );
        }
      },
    );
    ref.onDispose(() {
      unawaited(_purchaseSubscription?.cancel());
      unawaited(_billing.dispose());
    });
    unawaited(Future<void>.microtask(initialize));
    return const PremiumState.initial();
  }

  Future<void> initialize() async {
    try {
      final entitlement = await _access.read();
      if (!ref.mounted) {
        return;
      }
      state = state.copyWith(
        status: entitlement.isPremium
            ? PremiumStatus.premium
            : PremiumStatus.loading,
        entitlement: entitlement,
        clearFailure: true,
        revision: state.revision + 1,
      );
      if (_verification.isConfigured) {
        try {
          await _verification.prepare();
        } on PurchaseVerificationFailure {
          // The verification request retries preparation on demand.
        }
      }
      if (!await _billing.isAvailable()) {
        state = state.copyWith(
          status: entitlement.isPremium
              ? PremiumStatus.premium
              : PremiumStatus.unavailable,
          failureCode: entitlement.isPremium ? null : 'billing_unavailable',
          clearFailure: entitlement.isPremium,
          revision: state.revision + 1,
        );
        return;
      }
      final product = await _billing.loadPremiumProduct();
      if (!ref.mounted) {
        return;
      }
      state = state.copyWith(
        status: entitlement.isPremium
            ? PremiumStatus.premium
            : product == null || !_verification.isConfigured
            ? PremiumStatus.unavailable
            : PremiumStatus.free,
        product: product,
        clearProduct: product == null,
        failureCode: product == null
            ? 'billing_product_unavailable'
            : !_verification.isConfigured
            ? 'billing_verification_unconfigured'
            : null,
        clearFailure: product != null && _verification.isConfigured,
        revision: state.revision + 1,
      );
      await synchronize(silent: true);
      await _billing.restore();
    } on Object {
      if (!ref.mounted) {
        return;
      }
      state = state.copyWith(
        status: state.entitlement.isPremium
            ? PremiumStatus.premium
            : PremiumStatus.failed,
        failureCode: state.entitlement.isPremium
            ? null
            : 'billing_initialization_failed',
        clearFailure: state.entitlement.isPremium,
        revision: state.revision + 1,
      );
    }
  }

  Future<void> purchase() async {
    final product = state.product;
    if (state.isBusy ||
        product == null ||
        state.entitlement.isPremium ||
        !_verification.isConfigured) {
      return;
    }
    state = state.copyWith(
      status: PremiumStatus.purchasing,
      clearFailure: true,
      revision: state.revision + 1,
    );
    try {
      await _billing.purchase(product);
    } on Object {
      if (ref.mounted) {
        state = state.copyWith(
          status: PremiumStatus.failed,
          failureCode: 'billing_purchase_start_failed',
          revision: state.revision + 1,
        );
      }
    }
  }

  Future<void> restore() async {
    if (state.isBusy) {
      return;
    }
    state = state.copyWith(
      status: PremiumStatus.restoring,
      clearFailure: true,
      revision: state.revision + 1,
    );
    try {
      await _billing.restore();
      if (ref.mounted && !state.entitlement.isPremium) {
        state = state.copyWith(
          status: PremiumStatus.free,
          revision: state.revision + 1,
        );
      }
    } on Object {
      if (ref.mounted) {
        state = state.copyWith(
          status: PremiumStatus.failed,
          failureCode: 'billing_restore_failed',
          revision: state.revision + 1,
        );
      }
    }
  }

  Future<void> retry() => initialize();

  Future<void> synchronize({bool silent = false}) async {
    final purchaseToken = await _access.readPurchaseToken();
    if (purchaseToken == null ||
        purchaseToken.isEmpty ||
        !_verification.isConfigured) {
      final local = await _access.read();
      if (ref.mounted) {
        state = state.copyWith(
          status: local.isPremium
              ? PremiumStatus.premium
              : state.product == null || !_verification.isConfigured
              ? PremiumStatus.unavailable
              : PremiumStatus.free,
          entitlement: local,
          failureCode:
              !local.isPremium && !_verification.isConfigured && !silent
              ? 'billing_verification_unconfigured'
              : null,
          clearFailure:
              local.isPremium ||
              (_verification.isConfigured && state.product != null),
          revision: state.revision + 1,
        );
      }
      return;
    }
    try {
      final receipt = await _verification.synchronize(purchaseToken);
      final entitlement = await _access.applyVerifiedReceipt(
        purchaseToken: purchaseToken,
        receipt: receipt,
      );
      if (ref.mounted) {
        state = state.copyWith(
          status: entitlement.isPremium
              ? PremiumStatus.premium
              : PremiumStatus.free,
          entitlement: entitlement,
          clearFailure: true,
          revision: state.revision + 1,
        );
      }
    } on PurchaseVerificationFailure {
      final local = await _access.read();
      if (ref.mounted) {
        state = state.copyWith(
          status: local.isPremium
              ? PremiumStatus.premium
              : silent
              ? PremiumStatus.free
              : PremiumStatus.failed,
          entitlement: local,
          failureCode: local.isPremium || silent
              ? null
              : 'billing_status_sync_failed',
          clearFailure: local.isPremium || silent,
          revision: state.revision + 1,
        );
      }
    }
  }

  Future<void> _handlePurchase(BillingPurchase purchase) async {
    switch (purchase.status) {
      case BillingPurchaseStatus.pending:
        if (ref.mounted) {
          state = state.copyWith(
            status: PremiumStatus.purchasing,
            clearFailure: true,
            revision: state.revision + 1,
          );
        }
      case BillingPurchaseStatus.cancelled:
        if (ref.mounted) {
          state = state.copyWith(
            status: state.entitlement.isPremium
                ? PremiumStatus.premium
                : PremiumStatus.free,
            clearFailure: true,
            revision: state.revision + 1,
          );
        }
      case BillingPurchaseStatus.error:
        if (ref.mounted) {
          state = state.copyWith(
            status: PremiumStatus.failed,
            failureCode: purchase.errorCode ?? 'billing_purchase_failed',
            revision: state.revision + 1,
          );
        }
      case BillingPurchaseStatus.purchased:
      case BillingPurchaseStatus.restored:
        try {
          final receipt = await _verification.verifyPurchase(purchase);
          final entitlement = await _access.applyVerifiedReceipt(
            purchaseToken: purchase.serverVerificationData,
            receipt: receipt,
          );
          if (purchase.needsCompletion) {
            await _billing.complete(purchase);
          }
          if (ref.mounted) {
            state = state.copyWith(
              status: entitlement.isPremium
                  ? PremiumStatus.premium
                  : PremiumStatus.free,
              entitlement: entitlement,
              clearFailure: true,
              revision: state.revision + 1,
            );
          }
        } on PurchaseVerificationFailure {
          if (ref.mounted) {
            state = state.copyWith(
              status: PremiumStatus.failed,
              failureCode: 'billing_purchase_verification_failed',
              revision: state.revision + 1,
            );
          }
        } on Object {
          if (ref.mounted) {
            state = state.copyWith(
              status: PremiumStatus.failed,
              failureCode: 'billing_entitlement_failed',
              revision: state.revision + 1,
            );
          }
        }
    }
  }
}
