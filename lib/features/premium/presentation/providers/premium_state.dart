import 'package:patram/features/premium/domain/entities/premium_entitlement.dart';

enum PremiumStatus {
  loading,
  free,
  premium,
  purchasing,
  restoring,
  unavailable,
  failed,
}

final class PremiumState {
  const PremiumState({
    required this.status,
    required this.entitlement,
    required this.product,
    required this.failureCode,
    required this.revision,
  });

  const PremiumState.initial()
    : status = PremiumStatus.loading,
      entitlement = const PremiumEntitlement.free(),
      product = null,
      failureCode = null,
      revision = 0;

  final PremiumStatus status;
  final PremiumEntitlement entitlement;
  final PremiumProduct? product;
  final String? failureCode;
  final int revision;

  bool get isBusy =>
      status == PremiumStatus.purchasing || status == PremiumStatus.restoring;

  PremiumState copyWith({
    PremiumStatus? status,
    PremiumEntitlement? entitlement,
    PremiumProduct? product,
    bool clearProduct = false,
    String? failureCode,
    bool clearFailure = false,
    int? revision,
  }) {
    return PremiumState(
      status: status ?? this.status,
      entitlement: entitlement ?? this.entitlement,
      product: clearProduct ? null : product ?? this.product,
      failureCode: clearFailure ? null : failureCode ?? this.failureCode,
      revision: revision ?? this.revision,
    );
  }
}
