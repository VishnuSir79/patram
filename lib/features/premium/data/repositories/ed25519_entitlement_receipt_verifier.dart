import 'dart:convert';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:patram/features/premium/domain/entities/premium_entitlement.dart';
import 'package:patram/features/premium/domain/repositories/purchase_verification_repository.dart';

final class Ed25519EntitlementReceiptVerifier
    implements EntitlementReceiptVerifier {
  Ed25519EntitlementReceiptVerifier({
    String? publicKeyBase64,
    this.expectedPackageName = PremiumProducts.androidPackageName,
    this.expectedProductId = PremiumProducts.monthlySubscriptionId,
  }) : _publicKeyBase64 =
           publicKeyBase64 ??
           const String.fromEnvironment('PATRAM_ENTITLEMENT_PUBLIC_KEY');

  static const _maximumReceiptCharacters = 16384;
  static const _receiptVersion = 1;

  final String _publicKeyBase64;
  final String expectedPackageName;
  final String expectedProductId;
  final _algorithm = Ed25519();

  @override
  bool get isConfigured {
    try {
      return _decodePublicKey().length == 32;
    } on Object {
      return false;
    }
  }

  @override
  Future<VerifiedPremiumReceipt> verify(String signedReceipt) async {
    if (!isConfigured) {
      throw const PurchaseVerificationFailure(
        kind: PurchaseVerificationFailureKind.unconfigured,
        code: 'premium_receipt_verifier_unconfigured',
      );
    }
    if (signedReceipt.isEmpty ||
        signedReceipt.length > _maximumReceiptCharacters) {
      throw _invalidReceipt();
    }
    final segments = signedReceipt.split('.');
    if (segments.length != 2 ||
        segments.first.isEmpty ||
        segments.last.isEmpty) {
      throw _invalidReceipt();
    }
    late final Uint8List payloadBytes;
    late final Uint8List signatureBytes;
    try {
      payloadBytes = base64Url.decode(base64Url.normalize(segments.first));
      signatureBytes = base64Url.decode(base64Url.normalize(segments.last));
    } on Object {
      throw _invalidReceipt();
    }
    if (payloadBytes.isEmpty || signatureBytes.length != 64) {
      throw _invalidReceipt();
    }
    final verified = await _algorithm.verify(
      payloadBytes,
      signature: Signature(
        signatureBytes,
        publicKey: SimplePublicKey(
          _decodePublicKey(),
          type: KeyPairType.ed25519,
        ),
      ),
    );
    if (!verified) {
      throw _invalidReceipt();
    }
    late final Map<String, Object?> payload;
    try {
      final decoded = jsonDecode(utf8.decode(payloadBytes));
      if (decoded is! Map<String, Object?>) {
        throw const FormatException();
      }
      payload = decoded;
    } on Object {
      throw _invalidReceipt();
    }
    try {
      if (payload['version'] != _receiptVersion ||
          payload['packageName'] != expectedPackageName ||
          payload['productId'] != expectedProductId) {
        throw const FormatException();
      }
      final tokenHash = payload['purchaseTokenHash'] as String;
      if (!RegExp(r'^[a-f0-9]{64}$').hasMatch(tokenHash)) {
        throw const FormatException();
      }
      final issuedAt = DateTime.parse(payload['issuedAt'] as String).toUtc();
      final entitlementExpiresAt = DateTime.parse(
        payload['entitlementExpiresAt'] as String,
      ).toUtc();
      final receiptValidUntil = DateTime.parse(
        payload['receiptValidUntil'] as String,
      ).toUtc();
      if (!issuedAt.isBefore(receiptValidUntil)) {
        throw const FormatException();
      }
      return VerifiedPremiumReceipt(
        signedReceipt: signedReceipt,
        productId: expectedProductId,
        packageName: expectedPackageName,
        purchaseTokenHash: tokenHash,
        state: PremiumSubscriptionState.values.byName(
          payload['state'] as String,
        ),
        issuedAt: issuedAt,
        entitlementExpiresAt: entitlementExpiresAt,
        receiptValidUntil: receiptValidUntil,
      );
    } on Object {
      throw _invalidReceipt();
    }
  }

  Uint8List _decodePublicKey() {
    return base64.decode(base64.normalize(_publicKeyBase64.trim()));
  }
}

PurchaseVerificationFailure _invalidReceipt() {
  return const PurchaseVerificationFailure(
    kind: PurchaseVerificationFailureKind.invalidReceipt,
    code: 'premium_receipt_invalid',
  );
}
