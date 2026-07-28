import 'dart:async';
import 'dart:convert';

import 'package:cryptography/cryptography.dart';
import 'package:patram/core/security/secure_storage.dart';
import 'package:patram/features/premium/domain/entities/premium_entitlement.dart';
import 'package:patram/features/premium/domain/repositories/premium_access_repository.dart';
import 'package:patram/features/premium/domain/repositories/purchase_verification_repository.dart';

final class EncryptedPremiumAccessRepository
    implements PremiumAccessRepository {
  EncryptedPremiumAccessRepository(
    this._storage, {
    required this.receiptVerifier,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  static const _recordId = 'premium/access_v2';
  static const _legacyRecordId = 'premium/access_v1';

  final SecureStorage _storage;
  final EntitlementReceiptVerifier receiptVerifier;
  final DateTime Function() _clock;
  Future<void> _tail = Future<void>.value();

  @override
  Future<PremiumEntitlement> read() async {
    final value = await _readRecord();
    if (value == null) {
      return const PremiumEntitlement.free();
    }
    final ocrSessionsUsed = value['ocrSessionsUsed'] as int? ?? 0;
    final smartIdGenerationsUsed = value['smartIdGenerationsUsed'] as int? ?? 0;
    final purchaseToken = value['purchaseToken'] as String?;
    final signedReceipt = value['signedReceipt'] as String?;
    if (purchaseToken == null ||
        purchaseToken.isEmpty ||
        signedReceipt == null ||
        signedReceipt.isEmpty) {
      return PremiumEntitlement(
        isPremium: false,
        ocrSessionsUsed: ocrSessionsUsed,
        smartIdGenerationsUsed: smartIdGenerationsUsed,
        verifiedAt: null,
        purchaseToken: purchaseToken,
        subscriptionState: PremiumSubscriptionState.unknown,
        entitlementExpiresAt: null,
        receiptValidUntil: null,
      );
    }
    try {
      final receipt = await receiptVerifier.verify(signedReceipt);
      if (receipt.purchaseTokenHash != await _tokenHash(purchaseToken)) {
        throw const PurchaseVerificationFailure(
          kind: PurchaseVerificationFailureKind.invalidReceipt,
          code: 'premium_stored_token_mismatch',
        );
      }
      final now = _clock().toUtc();
      return PremiumEntitlement(
        isPremium: receipt.isEntitledAt(now),
        ocrSessionsUsed: ocrSessionsUsed,
        smartIdGenerationsUsed: smartIdGenerationsUsed,
        verifiedAt: receipt.issuedAt,
        purchaseToken: purchaseToken,
        subscriptionState: receipt.state,
        entitlementExpiresAt: receipt.entitlementExpiresAt,
        receiptValidUntil: receipt.receiptValidUntil,
      );
    } on Object {
      return PremiumEntitlement(
        isPremium: false,
        ocrSessionsUsed: ocrSessionsUsed,
        smartIdGenerationsUsed: smartIdGenerationsUsed,
        verifiedAt: null,
        purchaseToken: purchaseToken,
        subscriptionState: PremiumSubscriptionState.unknown,
        entitlementExpiresAt: null,
        receiptValidUntil: null,
      );
    }
  }

  @override
  Future<PremiumAccessDecision> request(
    PremiumCapability capability, {
    required String operationId,
  }) {
    return _exclusive(() async {
      final current = await read();
      if (current.isPremium) {
        return const PremiumAccessDecision(
          outcome: PremiumAccessOutcome.allowedPremium,
          used: 0,
          trialLimit: PremiumEntitlement.trialLimit,
        );
      }
      final used = capability == PremiumCapability.ocrSession
          ? current.ocrSessionsUsed
          : current.smartIdGenerationsUsed;
      final value = await _readRecord();
      final operationKey = capability == PremiumCapability.ocrSession
          ? 'ocrOperationIds'
          : 'smartIdOperationIds';
      final operationIds =
          (value?[operationKey] as List<dynamic>?)?.cast<String>() ??
          const <String>[];
      if (operationIds.contains(operationId)) {
        return PremiumAccessDecision(
          outcome: PremiumAccessOutcome.allowedTrial,
          used: used,
          trialLimit: PremiumEntitlement.trialLimit,
        );
      }
      if (used >= PremiumEntitlement.trialLimit) {
        return PremiumAccessDecision(
          outcome: PremiumAccessOutcome.trialEnded,
          used: used,
          trialLimit: PremiumEntitlement.trialLimit,
        );
      }
      final updated = PremiumEntitlement(
        isPremium: false,
        ocrSessionsUsed: capability == PremiumCapability.ocrSession
            ? used + 1
            : current.ocrSessionsUsed,
        smartIdGenerationsUsed:
            capability == PremiumCapability.smartIdGeneration
            ? used + 1
            : current.smartIdGenerationsUsed,
        verifiedAt: current.verifiedAt,
        purchaseToken: current.purchaseToken,
        subscriptionState: current.subscriptionState,
        entitlementExpiresAt: current.entitlementExpiresAt,
        receiptValidUntil: current.receiptValidUntil,
      );
      await _write(
        updated,
        ocrOperationIds: capability == PremiumCapability.ocrSession
            ? [...operationIds, operationId]
            : (value?['ocrOperationIds'] as List<dynamic>?)?.cast<String>(),
        smartIdOperationIds: capability == PremiumCapability.smartIdGeneration
            ? [...operationIds, operationId]
            : (value?['smartIdOperationIds'] as List<dynamic>?)?.cast<String>(),
      );
      return PremiumAccessDecision(
        outcome: PremiumAccessOutcome.allowedTrial,
        used: used + 1,
        trialLimit: PremiumEntitlement.trialLimit,
      );
    });
  }

  @override
  Future<PremiumEntitlement> applyVerifiedReceipt({
    required String purchaseToken,
    required VerifiedPremiumReceipt receipt,
  }) {
    return _exclusive(() async {
      final verified = await receiptVerifier.verify(receipt.signedReceipt);
      if (verified.purchaseTokenHash != await _tokenHash(purchaseToken)) {
        throw const PurchaseVerificationFailure(
          kind: PurchaseVerificationFailureKind.invalidReceipt,
          code: 'premium_receipt_token_mismatch',
        );
      }
      final current = await read();
      final now = _clock().toUtc();
      final updated = PremiumEntitlement(
        isPremium: verified.isEntitledAt(now),
        ocrSessionsUsed: current.ocrSessionsUsed,
        smartIdGenerationsUsed: current.smartIdGenerationsUsed,
        verifiedAt: verified.issuedAt,
        purchaseToken: purchaseToken,
        subscriptionState: verified.state,
        entitlementExpiresAt: verified.entitlementExpiresAt,
        receiptValidUntil: verified.receiptValidUntil,
      );
      await _write(updated, signedReceipt: receipt.signedReceipt);
      return updated;
    });
  }

  @override
  Future<String?> readPurchaseToken() async {
    final value = await _readRecord();
    return value?['purchaseToken'] as String?;
  }

  @override
  Future<PremiumEntitlement> revoke({bool retainPurchaseToken = true}) {
    return _exclusive(() async {
      final current = await read();
      final updated = PremiumEntitlement(
        isPremium: false,
        ocrSessionsUsed: current.ocrSessionsUsed,
        smartIdGenerationsUsed: current.smartIdGenerationsUsed,
        verifiedAt: null,
        purchaseToken: retainPurchaseToken ? current.purchaseToken : null,
        subscriptionState: PremiumSubscriptionState.revoked,
        entitlementExpiresAt: null,
        receiptValidUntil: null,
      );
      await _write(updated, clearSignedReceipt: true);
      return updated;
    });
  }

  Future<void> _write(
    PremiumEntitlement value, {
    List<String>? ocrOperationIds,
    List<String>? smartIdOperationIds,
    String? signedReceipt,
    bool clearSignedReceipt = false,
  }) async {
    final current = await _readRecord();
    await _storage.writeJson(_recordId, <String, Object?>{
      'schemaVersion': 2,
      'ocrSessionsUsed': value.ocrSessionsUsed,
      'smartIdGenerationsUsed': value.smartIdGenerationsUsed,
      'purchaseToken': value.purchaseToken,
      'signedReceipt': clearSignedReceipt
          ? null
          : signedReceipt ?? current?['signedReceipt'],
      'ocrOperationIds':
          ocrOperationIds ??
          (current?['ocrOperationIds'] as List<dynamic>?)?.cast<String>() ??
          const <String>[],
      'smartIdOperationIds':
          smartIdOperationIds ??
          (current?['smartIdOperationIds'] as List<dynamic>?)?.cast<String>() ??
          const <String>[],
    });
    if (await _storage.readJson(_legacyRecordId) != null) {
      await _storage.deleteRecord(_legacyRecordId);
    }
  }

  Future<Map<String, dynamic>?> _readRecord() async {
    return await _storage.readJson(_recordId) ??
        await _storage.readJson(_legacyRecordId);
  }

  Future<String> _tokenHash(String token) async {
    final digest = await Sha256().hash(utf8.encode(token));
    return digest.bytes
        .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
        .join();
  }

  Future<T> _exclusive<T>(Future<T> Function() action) {
    final completer = Completer<T>();
    _tail = _tail.catchError((_) {}).then((_) async {
      try {
        completer.complete(await action());
      } on Object catch (error, stackTrace) {
        completer.completeError(error, stackTrace);
      }
    });
    return completer.future;
  }
}
