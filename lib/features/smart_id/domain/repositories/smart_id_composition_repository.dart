import 'package:patram/features/smart_id/domain/entities/smart_id_layout.dart';

/// Replaceable A4 image-composition boundary.
abstract interface class SmartIdCompositionRepository {
  /// Composes one immutable print-ready A4 derivative.
  Future<SmartIdComposition> compose(SmartIdCompositionRequest request);

  /// Removes a feature-owned composition after replacement or abandonment.
  Future<void> discard(SmartIdComposition composition);
}
