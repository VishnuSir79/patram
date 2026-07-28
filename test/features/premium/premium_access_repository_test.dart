import 'package:flutter_test/flutter_test.dart';
import 'package:patram/core/security/secure_storage.dart';
import 'package:patram/features/premium/data/repositories/encrypted_premium_access_repository.dart';
import 'package:patram/features/premium/domain/entities/premium_entitlement.dart';

import 'premium_test_doubles.dart';

void main() {
  test('free trials are separate, durable, limited, and idempotent', () async {
    final storage = VolatileSecureStorage();
    final repository = EncryptedPremiumAccessRepository(
      storage,
      receiptVerifier: TestReceiptVerifier(),
    );

    final first = await repository.request(
      PremiumCapability.ocrSession,
      operationId: 'ocr-1',
    );
    final repeated = await repository.request(
      PremiumCapability.ocrSession,
      operationId: 'ocr-1',
    );
    final second = await repository.request(
      PremiumCapability.ocrSession,
      operationId: 'ocr-2',
    );
    final ended = await repository.request(
      PremiumCapability.ocrSession,
      operationId: 'ocr-3',
    );
    final smartId = await repository.request(
      PremiumCapability.smartIdGeneration,
      operationId: 'smart-id-1',
    );

    expect(first.outcome, PremiumAccessOutcome.allowedTrial);
    expect(repeated.used, 1);
    expect(second.used, PremiumEntitlement.trialLimit);
    expect(ended.outcome, PremiumAccessOutcome.trialEnded);
    expect(smartId.outcome, PremiumAccessOutcome.allowedTrial);
    expect((await repository.read()).ocrSessionsUsed, 2);
    expect((await repository.read()).smartIdGenerationsUsed, 1);
  });

  test(
    'verified entitlement unlocks access and preserves trial history',
    () async {
      final verifier = TestReceiptVerifier();
      final repository = EncryptedPremiumAccessRepository(
        VolatileSecureStorage(),
        receiptVerifier: verifier,
        clock: () => DateTime.utc(2026, 7, 27, 1),
      );
      await repository.request(
        PremiumCapability.ocrSession,
        operationId: 'ocr-1',
      );

      final receipt = await verifier.issue(purchaseToken: 'play-token');
      final granted = await repository.applyVerifiedReceipt(
        purchaseToken: 'play-token',
        receipt: receipt,
      );
      final decision = await repository.request(
        PremiumCapability.ocrSession,
        operationId: 'ocr-premium',
      );
      final revoked = await repository.revoke();

      expect(granted.isPremium, isTrue);
      expect(decision.outcome, PremiumAccessOutcome.allowedPremium);
      expect(revoked.isPremium, isFalse);
      expect(revoked.ocrSessionsUsed, 1);
    },
  );

  test(
    'expired signed entitlement fails closed while retaining trials',
    () async {
      final verifier = TestReceiptVerifier();
      final repository = EncryptedPremiumAccessRepository(
        VolatileSecureStorage(),
        receiptVerifier: verifier,
        clock: () => DateTime.utc(2026, 7, 29),
      );
      await repository.request(
        PremiumCapability.ocrSession,
        operationId: 'ocr-1',
      );
      final receipt = await verifier.issue(
        purchaseToken: 'play-token',
        receiptValidUntil: DateTime.utc(2026, 7, 28),
      );

      final entitlement = await repository.applyVerifiedReceipt(
        purchaseToken: 'play-token',
        receipt: receipt,
      );

      expect(entitlement.isPremium, isFalse);
      expect(entitlement.ocrSessionsUsed, 1);
    },
  );
}
