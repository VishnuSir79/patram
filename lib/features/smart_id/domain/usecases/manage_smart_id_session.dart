import 'package:patram/features/document_session/domain/entities/session_image.dart';
import 'package:patram/features/document_session/domain/entities/session_page.dart';
import 'package:patram/features/scanner/domain/entities/prepared_page.dart';
import 'package:patram/features/smart_id/domain/entities/smart_id_document.dart';
import 'package:patram/features/smart_id/domain/entities/smart_id_failure.dart';
import 'package:patram/features/smart_id/domain/repositories/smart_id_session_repository.dart';

/// Starts a new local Smart ID draft.
final class StartSmartIdSession {
  /// Creates the use case.
  const StartSmartIdSession(this._repository, this._createId, this._clock);

  final SmartIdSessionRepository _repository;
  final String Function() _createId;
  final DateTime Function() _clock;

  /// Replaces draft metadata with a new empty selected type.
  SmartIdSession call(SmartIdType type) {
    final specification = SmartIdSpecification.forType(type);
    final session = SmartIdSession(
      sessionId: _createId(),
      createdAt: _clock().toUtc(),
      specification: specification,
      orientation: specification.defaultOrientation,
      marginMillimeters: 10,
      front: null,
      back: null,
    );
    _repository.saveActive(session);
    return session;
  }
}

/// Accepts one scanner-approved side while retaining full provenance.
final class AcceptSmartIdSide {
  /// Creates the use case.
  const AcceptSmartIdSide(this._repository, this._createId);

  final SmartIdSessionRepository _repository;
  final String Function() _createId;

  /// Adds or replaces [side] and returns the updated draft.
  SmartIdSession call({
    required SmartIdSession session,
    required SmartIdSide side,
    required PreparedPage preparedPage,
  }) {
    if (side == SmartIdSide.back && !session.specification.supportsBack) {
      throw const SmartIdFailure(
        kind: SmartIdFailureKind.unsupportedBack,
        code: 'smart_id_back_not_supported',
      );
    }
    final originalUri = preparedPage.originalUri;
    final originalSize = preparedPage.originalImageSize;
    final corners = preparedPage.cropCorners;
    if (originalUri == null || originalSize == null || corners == null) {
      throw const SmartIdFailure(
        kind: SmartIdFailureKind.invalidInput,
        code: 'smart_id_scan_provenance_missing',
      );
    }
    final capture = SmartIdSideCapture(
      side: side,
      page: SessionPage.fromInput(
        pageId: _createId(),
        input: NewSessionPage(
          originalImage: SessionImageReference(
            uri: originalUri,
            width: originalSize.width,
            height: originalSize.height,
          ),
          processedImage: SessionImageReference(
            uri: preparedPage.uri,
            width: preparedPage.imageSize.width,
            height: preparedPage.imageSize.height,
          ),
          cropMetadata: SessionCropMetadata(
            corners: corners.points
                .map((point) => SessionCropPoint(x: point.x, y: point.y))
                .toList(growable: false),
            sourceQuarterTurns: preparedPage.cropQuarterTurns,
          ),
        ),
      ),
    );
    final updated = side == SmartIdSide.front
        ? session.copyWith(front: capture)
        : session.copyWith(back: capture);
    _repository.saveActive(updated);
    return updated;
  }
}

/// Applies user-controlled layout settings without touching either image.
final class UpdateSmartIdLayout {
  /// Creates the use case.
  const UpdateSmartIdLayout(this._repository);

  final SmartIdSessionRepository _repository;

  /// Updates orientation and/or A4 margin.
  SmartIdSession call(
    SmartIdSession session, {
    SmartIdOrientation? orientation,
    double? marginMillimeters,
  }) {
    final margin = marginMillimeters ?? session.marginMillimeters;
    if (margin < 0 || margin > 30) {
      throw const SmartIdFailure(
        kind: SmartIdFailureKind.invalidInput,
        code: 'smart_id_margin_invalid',
      );
    }
    final updated = session.copyWith(
      orientation: orientation,
      marginMillimeters: margin,
    );
    _repository.saveActive(updated);
    return updated;
  }
}

/// Commits a processed side snapshot to the active draft.
final class SaveSmartIdSide {
  /// Creates the use case.
  const SaveSmartIdSide(this._repository);

  final SmartIdSessionRepository _repository;

  /// Replaces exactly one side.
  SmartIdSession call(SmartIdSession session, SmartIdSideCapture capture) {
    final updated = capture.side == SmartIdSide.front
        ? session.copyWith(front: capture)
        : session.copyWith(back: capture);
    _repository.saveActive(updated);
    return updated;
  }
}
