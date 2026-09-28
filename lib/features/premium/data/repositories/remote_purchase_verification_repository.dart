import 'dart:convert';
import 'dart:io';

import 'package:cryptography/cryptography.dart';
import 'package:patram/features/premium/domain/entities/premium_entitlement.dart';
import 'package:patram/features/premium/domain/repositories/app_integrity_repository.dart';
import 'package:patram/features/premium/domain/repositories/purchase_verification_repository.dart';

final class RemotePurchaseVerificationRepository
    implements PurchaseVerificationRepository {
  RemotePurchaseVerificationRepository({
    required this.receiptVerifier,
    required this.appIntegrity,
    String? baseUrl,
    HttpClient Function()? clientFactory,
  }) : _baseUrl = _parseBaseUrl(
         baseUrl ??
             const String.fromEnvironment('PATRAM_PURCHASE_VERIFICATION_URL'),
       ),
       _clientFactory = clientFactory ?? HttpClient.new;

  static const _maximumResponseBytes = 65536;
  static const _timeout = Duration(seconds: 15);

  final EntitlementReceiptVerifier receiptVerifier;
  final AppIntegrityRepository appIntegrity;
  final Uri? _baseUrl;
  final HttpClient Function() _clientFactory;

  @override
  bool get isConfigured =>
      _baseUrl != null &&
      receiptVerifier.isConfigured &&
      appIntegrity.isConfigured;

  @override
  Future<void> prepare() async {
    if (!isConfigured) {
      throw const PurchaseVerificationFailure(
        kind: PurchaseVerificationFailureKind.unconfigured,
        code: 'premium_verification_unconfigured',
      );
    }
    try {
      await appIntegrity.prepare();
    } on AppIntegrityFailure {
      throw const PurchaseVerificationFailure(
        kind: PurchaseVerificationFailureKind.unavailable,
        code: 'premium_integrity_prepare_failed',
      );
    }
  }

  @override
  Future<VerifiedPremiumReceipt> verifyPurchase(
    BillingPurchase purchase,
  ) async {
    if (purchase.productId != PremiumProducts.monthlySubscriptionId ||
        purchase.verificationSource != 'google_play' ||
        purchase.serverVerificationData.trim().isEmpty ||
        (purchase.status != BillingPurchaseStatus.purchased &&
            purchase.status != BillingPurchaseStatus.restored)) {
      throw const PurchaseVerificationFailure(
        kind: PurchaseVerificationFailureKind.rejected,
        code: 'premium_purchase_evidence_rejected',
      );
    }
    return _verifyToken(purchase.serverVerificationData, action: 'purchase');
  }

  @override
  Future<VerifiedPremiumReceipt> synchronize(String purchaseToken) {
    if (purchaseToken.trim().isEmpty) {
      throw const PurchaseVerificationFailure(
        kind: PurchaseVerificationFailureKind.rejected,
        code: 'premium_purchase_token_missing',
      );
    }
    return _verifyToken(purchaseToken, action: 'synchronize');
  }

  Future<VerifiedPremiumReceipt> _verifyToken(
    String purchaseToken, {
    required String action,
  }) async {
    final baseUrl = _baseUrl;
    if (!isConfigured || baseUrl == null) {
      throw const PurchaseVerificationFailure(
        kind: PurchaseVerificationFailureKind.unconfigured,
        code: 'premium_verification_unconfigured',
      );
    }
    final client = _clientFactory()
      ..connectionTimeout = _timeout
      ..idleTimeout = _timeout;
    try {
      final tokenHash = await _sha256Hex(purchaseToken);
      final requestHash = await _sha256Hex(
        '$action|${PremiumProducts.androidPackageName}|'
        '${PremiumProducts.monthlySubscriptionId}|$tokenHash',
      );
      final integrityToken = await appIntegrity.requestToken(requestHash);
      final endpoint = baseUrl.resolve('v1/google-play/subscriptions/verify');
      final request = await client.postUrl(endpoint).timeout(_timeout);
      request.headers.contentType = ContentType.json;
      request.headers.set(HttpHeaders.acceptHeader, ContentType.json.mimeType);
      request.write(
        jsonEncode(<String, Object?>{
          'packageName': PremiumProducts.androidPackageName,
          'productId': PremiumProducts.monthlySubscriptionId,
          'purchaseToken': purchaseToken,
          'requestHash': requestHash,
          'integrityToken': integrityToken,
        }),
      );
      final response = await request.close().timeout(_timeout);
      final bytes = <int>[];
      await for (final chunk in response.timeout(_timeout)) {
        bytes.addAll(chunk);
        if (bytes.length > _maximumResponseBytes) {
          throw const PurchaseVerificationFailure(
            kind: PurchaseVerificationFailureKind.invalidReceipt,
            code: 'premium_verification_response_too_large',
          );
        }
      }
      if (response.statusCode != HttpStatus.ok) {
        throw PurchaseVerificationFailure(
          kind:
              response.statusCode == HttpStatus.unauthorized ||
                  response.statusCode == HttpStatus.forbidden
              ? PurchaseVerificationFailureKind.rejected
              : PurchaseVerificationFailureKind.unavailable,
          code: 'premium_verification_http_${response.statusCode}',
        );
      }
      final decoded = jsonDecode(utf8.decode(bytes));
      if (decoded is! Map<String, Object?> || decoded['receipt'] is! String) {
        throw const PurchaseVerificationFailure(
          kind: PurchaseVerificationFailureKind.invalidReceipt,
          code: 'premium_verification_response_invalid',
        );
      }
      final receipt = await receiptVerifier.verify(
        decoded['receipt']! as String,
      );
      if (receipt.purchaseTokenHash != tokenHash) {
        throw const PurchaseVerificationFailure(
          kind: PurchaseVerificationFailureKind.invalidReceipt,
          code: 'premium_receipt_token_mismatch',
        );
      }
      return receipt;
    } on PurchaseVerificationFailure {
      rethrow;
    } on AppIntegrityFailure {
      throw const PurchaseVerificationFailure(
        kind: PurchaseVerificationFailureKind.unavailable,
        code: 'premium_integrity_request_failed',
      );
    } on Object {
      throw const PurchaseVerificationFailure(
        kind: PurchaseVerificationFailureKind.unavailable,
        code: 'premium_verification_unavailable',
      );
    } finally {
      client.close(force: true);
    }
  }
}

Uri? _parseBaseUrl(String value) {
  if (value.trim().isEmpty) {
    return null;
  }
  final uri = Uri.tryParse(value.trim());
  if (uri == null ||
      uri.scheme != 'https' ||
      uri.host.isEmpty ||
      uri.userInfo.isNotEmpty ||
      uri.hasQuery ||
      uri.hasFragment) {
    return null;
  }
  return uri.path.endsWith('/') ? uri : uri.replace(path: '${uri.path}/');
}

Future<String> _sha256Hex(String value) async {
  final digest = await Sha256().hash(utf8.encode(value));
  return digest.bytes
      .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
      .join();
}
