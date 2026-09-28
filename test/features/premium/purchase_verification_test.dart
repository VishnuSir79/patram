import 'dart:convert';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patram/features/premium/data/repositories/ed25519_entitlement_receipt_verifier.dart';
import 'package:patram/features/premium/data/repositories/remote_purchase_verification_repository.dart';
import 'package:patram/features/premium/domain/entities/premium_entitlement.dart';
import 'package:patram/features/premium/domain/repositories/app_integrity_repository.dart';
import 'package:patram/features/premium/domain/repositories/purchase_verification_repository.dart';

void main() {
  test('accepts a correctly scoped Ed25519 entitlement receipt', () async {
    final fixture = await _ReceiptFixture.create();
    final receipt = await fixture.sign(
      tokenHash: _hash('a'),
      state: PremiumSubscriptionState.active,
    );

    final verified = await fixture.verifier.verify(receipt);

    expect(verified.packageName, PremiumProducts.androidPackageName);
    expect(verified.productId, PremiumProducts.monthlySubscriptionId);
    expect(verified.state, PremiumSubscriptionState.active);
    expect(verified.isEntitledAt(DateTime.utc(2026, 7, 27, 1)), isTrue);
  });

  test('rejects a modified or incorrectly scoped receipt', () async {
    final fixture = await _ReceiptFixture.create();
    final receipt = await fixture.sign(
      tokenHash: _hash('b'),
      state: PremiumSubscriptionState.active,
    );
    final segments = receipt.split('.');
    final payload =
        jsonDecode(
              utf8.decode(
                base64Url.decode(base64Url.normalize(segments.first)),
              ),
            )
            as Map<String, dynamic>;
    payload['packageName'] = 'invalid.package';
    final modifiedPayload = base64Url.encode(utf8.encode(jsonEncode(payload)));

    await expectLater(
      fixture.verifier.verify('$modifiedPayload.${segments.last}'),
      throwsA(
        isA<PurchaseVerificationFailure>().having(
          (failure) => failure.kind,
          'kind',
          PurchaseVerificationFailureKind.invalidReceipt,
        ),
      ),
    );
  });

  test('pending and expired lifecycle receipts never grant Premium', () async {
    final fixture = await _ReceiptFixture.create();
    final pending = await fixture.verifier.verify(
      await fixture.sign(
        tokenHash: _hash('c'),
        state: PremiumSubscriptionState.pending,
      ),
    );
    final expired = await fixture.verifier.verify(
      await fixture.sign(
        tokenHash: _hash('d'),
        state: PremiumSubscriptionState.expired,
        entitlementExpiresAt: DateTime.utc(2026, 7, 26),
      ),
    );

    expect(pending.isEntitledAt(DateTime.utc(2026, 7, 27, 1)), isFalse);
    expect(expired.isEntitledAt(DateTime.utc(2026, 7, 27, 1)), isFalse);
  });

  test(
    'remote boundary rejects non-Google client evidence before I/O',
    () async {
      final fixture = await _ReceiptFixture.create();
      final repository = RemotePurchaseVerificationRepository(
        receiptVerifier: fixture.verifier,
        appIntegrity: const _AppIntegrityRepository(),
        baseUrl: 'https://billing.patram.example/',
      );
      final purchase = BillingPurchase(
        productId: PremiumProducts.monthlySubscriptionId,
        status: BillingPurchaseStatus.purchased,
        purchaseId: 'purchase',
        verificationSource: 'local',
        serverVerificationData: 'token',
        needsCompletion: true,
        errorCode: null,
        raw: Object(),
      );

      await expectLater(
        repository.verifyPurchase(purchase),
        throwsA(
          isA<PurchaseVerificationFailure>().having(
            (failure) => failure.kind,
            'kind',
            PurchaseVerificationFailureKind.rejected,
          ),
        ),
      );
    },
  );
}

final class _AppIntegrityRepository implements AppIntegrityRepository {
  const _AppIntegrityRepository();

  @override
  bool get isConfigured => true;

  @override
  Future<void> prepare() async {}

  @override
  Future<String> requestToken(String requestHash) async => 'integrity-token';
}

String _hash(String character) => List.filled(64, character).join();

final class _ReceiptFixture {
  const _ReceiptFixture(this.keyPair, this.verifier);

  final SimpleKeyPair keyPair;
  final Ed25519EntitlementReceiptVerifier verifier;

  static Future<_ReceiptFixture> create() async {
    final keyPair = await Ed25519().newKeyPair();
    final publicKey = await keyPair.extractPublicKey();
    return _ReceiptFixture(
      keyPair,
      Ed25519EntitlementReceiptVerifier(
        publicKeyBase64: base64.encode(publicKey.bytes),
      ),
    );
  }

  Future<String> sign({
    required String tokenHash,
    required PremiumSubscriptionState state,
    DateTime? entitlementExpiresAt,
  }) async {
    final payload = utf8.encode(
      jsonEncode(<String, Object?>{
        'version': 1,
        'packageName': PremiumProducts.androidPackageName,
        'productId': PremiumProducts.monthlySubscriptionId,
        'purchaseTokenHash': tokenHash,
        'state': state.name,
        'issuedAt': DateTime.utc(2026, 7, 27).toIso8601String(),
        'entitlementExpiresAt':
            (entitlementExpiresAt ?? DateTime.utc(2026, 8, 27))
                .toIso8601String(),
        'receiptValidUntil': DateTime.utc(2026, 7, 28).toIso8601String(),
      }),
    );
    final signature = await Ed25519().sign(payload, keyPair: keyPair);
    return '${base64Url.encode(payload)}.${base64Url.encode(signature.bytes)}';
  }
}
