import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patram/core/security/secure_storage.dart';
import 'package:patram/features/premium/data/repositories/encrypted_premium_access_repository.dart';
import 'package:patram/features/premium/domain/entities/premium_entitlement.dart';
import 'package:patram/features/premium/domain/repositories/billing_repository.dart';
import 'package:patram/features/premium/domain/repositories/purchase_verification_repository.dart';
import 'package:patram/features/premium/presentation/providers/premium_provider.dart';
import 'package:patram/features/premium/presentation/providers/premium_state.dart';

import 'premium_test_doubles.dart';

void main() {
  test(
    'purchase grants and completes a verified Google Play entitlement',
    () async {
      final billing = _BillingRepository();
      final verifier = TestReceiptVerifier();
      final receipt = await verifier.issue(
        purchaseToken: 'verified-play-token',
      );
      final access = EncryptedPremiumAccessRepository(
        VolatileSecureStorage(),
        receiptVerifier: verifier,
        clock: () => DateTime.utc(2026, 7, 27, 1),
      );
      final container = _container(
        billing,
        access,
        TestPurchaseVerificationRepository(receipt),
        verifier,
      );
      addTearDown(container.dispose);
      final controller = container.read(premiumControllerProvider.notifier);
      await _waitFor(
        () =>
            container.read(premiumControllerProvider).status ==
            PremiumStatus.free,
      );

      await controller.purchase();
      expect(
        billing.purchasedProduct?.id,
        PremiumProducts.monthlySubscriptionId,
      );

      billing.emit(_purchase(BillingPurchaseStatus.purchased));
      await _waitFor(
        () =>
            container.read(premiumControllerProvider).status ==
            PremiumStatus.premium,
      );

      expect(
        container.read(premiumControllerProvider).entitlement.isPremium,
        isTrue,
      );
      expect(billing.completed, 1);
    },
  );

  test('restore re-establishes Premium after a simulated reinstall', () async {
    final billing = _BillingRepository(
      restoredPurchase: _purchase(BillingPurchaseStatus.restored),
    );
    final verifier = TestReceiptVerifier();
    final receipt = await verifier.issue(purchaseToken: 'verified-play-token');
    final access = EncryptedPremiumAccessRepository(
      VolatileSecureStorage(),
      receiptVerifier: verifier,
      clock: () => DateTime.utc(2026, 7, 27, 1),
    );
    final container = _container(
      billing,
      access,
      TestPurchaseVerificationRepository(receipt),
      verifier,
    );
    addTearDown(container.dispose);
    container.read(premiumControllerProvider);

    await _waitFor(
      () =>
          container.read(premiumControllerProvider).status ==
          PremiumStatus.premium,
    );

    final entitlement = await access.read();
    expect(entitlement.isPremium, isTrue);
    expect(entitlement.purchaseToken, 'verified-play-token');
    expect(billing.restoreCalls, greaterThanOrEqualTo(1));
  });

  test('pending and cancelled purchases never unlock Premium', () async {
    final billing = _BillingRepository();
    final verifier = TestReceiptVerifier();
    final receipt = await verifier.issue(purchaseToken: 'verified-play-token');
    final access = EncryptedPremiumAccessRepository(
      VolatileSecureStorage(),
      receiptVerifier: verifier,
      clock: () => DateTime.utc(2026, 7, 27, 1),
    );
    final container = _container(
      billing,
      access,
      TestPurchaseVerificationRepository(receipt),
      verifier,
    );
    addTearDown(container.dispose);
    await _waitFor(
      () =>
          container.read(premiumControllerProvider).status ==
          PremiumStatus.free,
    );

    billing.emit(_purchase(BillingPurchaseStatus.pending));
    await _waitFor(
      () =>
          container.read(premiumControllerProvider).status ==
          PremiumStatus.purchasing,
    );
    expect(
      container.read(premiumControllerProvider).entitlement.isPremium,
      isFalse,
    );

    billing.emit(_purchase(BillingPurchaseStatus.cancelled));
    await _waitFor(
      () =>
          container.read(premiumControllerProvider).status ==
          PremiumStatus.free,
    );
    expect(billing.completed, 0);
  });

  test('authoritative expiry removes a previously cached unlock', () async {
    final billing = _BillingRepository();
    final verifier = TestReceiptVerifier();
    final active = await verifier.issue(purchaseToken: 'verified-play-token');
    final expired = await verifier.issue(
      purchaseToken: 'verified-play-token',
      state: PremiumSubscriptionState.expired,
      entitlementExpiresAt: DateTime.utc(2026, 7, 26),
    );
    final access = EncryptedPremiumAccessRepository(
      VolatileSecureStorage(),
      receiptVerifier: verifier,
      clock: () => DateTime.utc(2026, 7, 27, 1),
    );
    await access.applyVerifiedReceipt(
      purchaseToken: 'verified-play-token',
      receipt: active,
    );
    final container = _container(
      billing,
      access,
      TestPurchaseVerificationRepository(expired),
      verifier,
    );
    addTearDown(container.dispose);
    container.read(premiumControllerProvider);

    await _waitFor(
      () =>
          container
              .read(premiumControllerProvider)
              .entitlement
              .subscriptionState ==
          PremiumSubscriptionState.expired,
    );

    expect(
      container.read(premiumControllerProvider).entitlement.isPremium,
      isFalse,
    );
  });
}

ProviderContainer _container(
  BillingRepository billing,
  EncryptedPremiumAccessRepository access,
  PurchaseVerificationRepository verification,
  EntitlementReceiptVerifier receiptVerifier,
) {
  return ProviderContainer(
    overrides: [
      billingRepositoryProvider.overrideWithValue(billing),
      premiumAccessRepositoryProvider.overrideWithValue(access),
      purchaseVerificationRepositoryProvider.overrideWithValue(verification),
      entitlementReceiptVerifierProvider.overrideWithValue(receiptVerifier),
    ],
  );
}

BillingPurchase _purchase(BillingPurchaseStatus status) {
  return BillingPurchase(
    productId: PremiumProducts.monthlySubscriptionId,
    status: status,
    purchaseId: 'purchase-1',
    verificationSource: 'google_play',
    serverVerificationData: 'verified-play-token',
    needsCompletion: true,
    errorCode: null,
    raw: Object(),
  );
}

Future<void> _waitFor(bool Function() condition) async {
  for (var attempt = 0; attempt < 100; attempt += 1) {
    if (condition()) {
      return;
    }
    await Future<void>.delayed(Duration.zero);
  }
  fail('Timed out waiting for the Premium state transition.');
}

final class _BillingRepository implements BillingRepository {
  _BillingRepository({this.restoredPurchase});

  final BillingPurchase? restoredPurchase;
  final _purchases = StreamController<BillingPurchase>.broadcast();
  PremiumProduct? purchasedProduct;
  var completed = 0;
  var restoreCalls = 0;

  @override
  Stream<BillingPurchase> get purchases => _purchases.stream;

  void emit(BillingPurchase purchase) => _purchases.add(purchase);

  @override
  Future<void> complete(BillingPurchase purchase) async {
    completed += 1;
  }

  @override
  Future<void> dispose() => _purchases.close();

  @override
  Future<bool> isAvailable() async => true;

  @override
  Future<PremiumProduct?> loadPremiumProduct() async {
    return const PremiumProduct(
      id: PremiumProducts.monthlySubscriptionId,
      title: 'Patram Premium',
      description: 'Subscription',
      localizedPrice: '₹99.00',
    );
  }

  @override
  Future<void> purchase(PremiumProduct product) async {
    purchasedProduct = product;
  }

  @override
  Future<void> restore() async {
    restoreCalls += 1;
    final purchase = restoredPurchase;
    if (purchase != null) {
      scheduleMicrotask(() => emit(purchase));
    }
  }
}
