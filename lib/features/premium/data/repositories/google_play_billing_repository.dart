import 'dart:async';

import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:patram/features/premium/domain/entities/premium_entitlement.dart';
import 'package:patram/features/premium/domain/repositories/billing_repository.dart';

final class GooglePlayBillingRepository implements BillingRepository {
  GooglePlayBillingRepository({
    InAppPurchase? purchases,
    this.productId = premiumProductId,
  }) : _purchases = purchases ?? InAppPurchase.instance {
    _subscription = _purchases.purchaseStream.listen(
      (updates) {
        for (final update in updates) {
          _controller.add(_mapPurchase(update));
        }
      },
      onError: (Object error) {
        _controller.addError(error);
      },
    );
  }

  static const premiumProductId = PremiumProducts.monthlySubscriptionId;

  final InAppPurchase _purchases;
  final String productId;
  final _controller = StreamController<BillingPurchase>.broadcast();
  late final StreamSubscription<List<PurchaseDetails>> _subscription;
  final Map<String, ProductDetails> _products = {};

  @override
  Stream<BillingPurchase> get purchases => _controller.stream;

  @override
  Future<bool> isAvailable() => _purchases.isAvailable();

  @override
  Future<PremiumProduct?> loadPremiumProduct() async {
    final response = await _purchases.queryProductDetails({productId});
    if (response.error != null || response.productDetails.isEmpty) {
      return null;
    }
    final details = response.productDetails.single;
    _products[details.id] = details;
    return PremiumProduct(
      id: details.id,
      title: details.title,
      description: details.description,
      localizedPrice: details.price,
    );
  }

  @override
  Future<void> purchase(PremiumProduct product) async {
    final response = await _purchases.queryProductDetails({product.id});
    if (response.error != null || response.productDetails.length != 1) {
      throw StateError('The Google Play product is unavailable.');
    }
    final details = response.productDetails.single;
    if (details.id != productId) {
      throw StateError(
        'The Google Play product does not match Patram Premium.',
      );
    }
    _products[details.id] = details;
    final started = await _purchases.buyNonConsumable(
      purchaseParam: PurchaseParam(productDetails: details),
    );
    if (!started) {
      throw StateError('Google Play did not start the purchase flow.');
    }
  }

  @override
  Future<void> restore() => _purchases.restorePurchases();

  @override
  Future<void> complete(BillingPurchase purchase) async {
    final raw = purchase.raw;
    if (raw is PurchaseDetails && raw.pendingCompletePurchase) {
      await _purchases.completePurchase(raw);
    }
  }

  @override
  Future<void> dispose() async {
    await _subscription.cancel();
    await _controller.close();
  }
}

BillingPurchase _mapPurchase(PurchaseDetails details) {
  return BillingPurchase(
    productId: details.productID,
    status: switch (details.status) {
      PurchaseStatus.pending => BillingPurchaseStatus.pending,
      PurchaseStatus.purchased => BillingPurchaseStatus.purchased,
      PurchaseStatus.restored => BillingPurchaseStatus.restored,
      PurchaseStatus.canceled => BillingPurchaseStatus.cancelled,
      PurchaseStatus.error => BillingPurchaseStatus.error,
    },
    purchaseId: details.purchaseID,
    verificationSource: details.verificationData.source,
    serverVerificationData: details.verificationData.serverVerificationData,
    needsCompletion: details.pendingCompletePurchase,
    errorCode: details.error?.code,
    raw: details,
  );
}
