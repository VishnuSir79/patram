import 'dart:io';

import 'package:flutter/services.dart';
import 'package:patram/features/premium/domain/repositories/app_integrity_repository.dart';

final class GooglePlayIntegrityRepository implements AppIntegrityRepository {
  GooglePlayIntegrityRepository({String? cloudProjectNumber})
    : _cloudProjectNumber = _parseProjectNumber(
        cloudProjectNumber ??
            const String.fromEnvironment('PATRAM_PLAY_CLOUD_PROJECT_NUMBER'),
      );

  static const _channel = MethodChannel('in.patram.app/play_integrity');
  static final _requestHashPattern = RegExp(r'^[A-Fa-f0-9]{64}$');

  final int? _cloudProjectNumber;
  Future<void>? _preparation;

  @override
  bool get isConfigured => Platform.isAndroid && _cloudProjectNumber != null;

  @override
  Future<void> prepare() {
    if (!isConfigured) {
      throw const AppIntegrityFailure(
        kind: AppIntegrityFailureKind.unconfigured,
        code: 'play_integrity_unconfigured',
      );
    }
    return _preparation ??= _prepare().whenComplete(() {
      _preparation = null;
    });
  }

  @override
  Future<String> requestToken(String requestHash) async {
    if (!isConfigured) {
      throw const AppIntegrityFailure(
        kind: AppIntegrityFailureKind.unconfigured,
        code: 'play_integrity_unconfigured',
      );
    }
    if (!_requestHashPattern.hasMatch(requestHash)) {
      throw const AppIntegrityFailure(
        kind: AppIntegrityFailureKind.rejected,
        code: 'play_integrity_request_hash_invalid',
      );
    }
    try {
      final token = await _channel
          .invokeMethod<String>('requestToken', <String, Object?>{
            'cloudProjectNumber': _cloudProjectNumber,
            'requestHash': requestHash.toLowerCase(),
          });
      if (token == null || token.trim().isEmpty) {
        throw const AppIntegrityFailure(
          kind: AppIntegrityFailureKind.unavailable,
          code: 'play_integrity_token_missing',
        );
      }
      return token;
    } on AppIntegrityFailure {
      rethrow;
    } on PlatformException {
      throw const AppIntegrityFailure(
        kind: AppIntegrityFailureKind.unavailable,
        code: 'play_integrity_request_failed',
      );
    }
  }

  Future<void> _prepare() async {
    try {
      await _channel.invokeMethod<void>('prepare', <String, Object?>{
        'cloudProjectNumber': _cloudProjectNumber,
      });
    } on PlatformException {
      throw const AppIntegrityFailure(
        kind: AppIntegrityFailureKind.unavailable,
        code: 'play_integrity_prepare_failed',
      );
    }
  }
}

int? _parseProjectNumber(String value) {
  final parsed = int.tryParse(value.trim());
  return parsed != null && parsed > 0 ? parsed : null;
}
