import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patram/features/premium/domain/entities/premium_entitlement.dart';
import 'package:patram/features/premium/domain/repositories/billing_repository.dart';
import 'package:patram/features/premium/domain/repositories/purchase_verification_repository.dart';
import 'package:patram/features/premium/presentation/pages/premium_page.dart';
import 'package:patram/features/premium/presentation/providers/premium_provider.dart';

import 'premium_test_doubles.dart';

void main() {
  testWidgets('shows the live Play plan and truthful feature comparison', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          billingRepositoryProvider.overrideWithValue(
            const _BillingRepository(),
          ),
          premiumAccessRepositoryProvider.overrideWithValue(
            StaticPremiumAccessRepository(premium: false),
          ),
          purchaseVerificationRepositoryProvider.overrideWithValue(
            const _PurchaseVerificationRepository(),
          ),
        ],
        child: const MaterialApp(home: PremiumPage()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Compare plans'), findsOneWidget);
    expect(find.text('₹79/month'), findsWidgets);

    await tester.fling(find.byType(ListView), const Offset(0, -500), 1200);
    await tester.pumpAndSettle();
    expect(find.text('Unlimited, 25 pages each'), findsOneWidget);

    await tester.fling(find.byType(ListView), const Offset(0, -900), 1600);
    await tester.pumpAndSettle();
    expect(find.text('Restore Purchase'), findsOneWidget);
  });
}

final class _BillingRepository implements BillingRepository {
  const _BillingRepository();

  @override
  Stream<BillingPurchase> get purchases => const Stream.empty();

  @override
  Future<void> complete(BillingPurchase purchase) async {}

  @override
  Future<void> dispose() async {}

  @override
  Future<bool> isAvailable() async => true;

  @override
  Future<PremiumProduct?> loadPremiumProduct() async {
    return const PremiumProduct(
      id: PremiumProducts.monthlySubscriptionId,
      title: 'Patram Premium',
      description: 'Monthly Premium subscription',
      localizedPrice: '₹79/month',
    );
  }

  @override
  Future<void> purchase(PremiumProduct product) async {}

  @override
  Future<void> restore() async {}
}

final class _PurchaseVerificationRepository
    implements PurchaseVerificationRepository {
  const _PurchaseVerificationRepository();

  @override
  bool get isConfigured => true;

  @override
  Future<void> prepare() async {}

  @override
  Future<VerifiedPremiumReceipt> synchronize(String purchaseToken) {
    throw UnimplementedError();
  }

  @override
  Future<VerifiedPremiumReceipt> verifyPurchase(BillingPurchase purchase) {
    throw UnimplementedError();
  }
}
