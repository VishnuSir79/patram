import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:patram/features/developer_scanner_lab/domain/entities/developer_scanner_lab_models.dart';
import 'package:patram/features/scanner/domain/entities/document_geometry.dart';

enum DeveloperScannerLabStatus { empty, loading, ready, processing, failure }

@immutable
final class DeveloperScannerLabState {
  DeveloperScannerLabState({
    required this.status,
    required this.geometryControls,
    required this.enhancementControls,
    required Map<DeveloperLabFilter, Uint8List> filterPreviews,
    required Map<DeveloperLabFilter, double> enhancementTimesMs,
    required this.selectedFilter,
    this.source,
    this.corners,
    this.confidence = 0,
    this.confidences = const DeveloperGeometryConfidences(),
    this.detectionTimeMs,
    this.edgeBytes,
    this.maskBytes,
    this.perspectiveBytes,
    this.illuminationBytes,
    this.candidateContoursBytes,
    this.winningPolygonBytes,
    this.ocrInputBytes,
    this.candidates = const <DeveloperGeometryCandidateDiagnostic>[],
    this.showEdges = true,
    this.showMask = false,
    this.ocrText,
    this.ocrConfidence,
    this.ocrLanguages = const <String>{},
    this.ocrTimeMs,
    this.exportDirectory,
    this.failure,
  }) : filterPreviews = Map.unmodifiable(filterPreviews),
       enhancementTimesMs = Map.unmodifiable(enhancementTimesMs);

  factory DeveloperScannerLabState.initial() => DeveloperScannerLabState(
    status: DeveloperScannerLabStatus.empty,
    geometryControls: const DeveloperGeometryControls(),
    enhancementControls: const DeveloperEnhancementControls(),
    filterPreviews: const <DeveloperLabFilter, Uint8List>{},
    enhancementTimesMs: const <DeveloperLabFilter, double>{},
    selectedFilter: DeveloperLabFilter.magicColor,
  );

  final DeveloperScannerLabStatus status;
  final DeveloperLabSource? source;
  final DeveloperGeometryControls geometryControls;
  final DeveloperEnhancementControls enhancementControls;
  final Map<DeveloperLabFilter, Uint8List> filterPreviews;
  final Map<DeveloperLabFilter, double> enhancementTimesMs;
  final DeveloperLabFilter selectedFilter;
  final DocumentCorners? corners;
  final double confidence;
  final DeveloperGeometryConfidences confidences;
  final double? detectionTimeMs;
  final Uint8List? edgeBytes;
  final Uint8List? maskBytes;
  final Uint8List? perspectiveBytes;
  final Uint8List? illuminationBytes;
  final Uint8List? candidateContoursBytes;
  final Uint8List? winningPolygonBytes;
  final Uint8List? ocrInputBytes;
  final List<DeveloperGeometryCandidateDiagnostic> candidates;
  final bool showEdges;
  final bool showMask;
  final String? ocrText;
  final double? ocrConfidence;
  final Set<String> ocrLanguages;
  final double? ocrTimeMs;
  final String? exportDirectory;
  final String? failure;

  bool get hasSource => source != null;

  double? get cropRatio => corners?.signedArea.abs();

  double? get perspectiveAngle {
    final points = corners?.points;
    if (points == null) return null;
    final top = math.atan2(
      points[1].y - points[0].y,
      points[1].x - points[0].x,
    );
    final bottom = math.atan2(
      points[2].y - points[3].y,
      points[2].x - points[3].x,
    );
    final left = math.atan2(
      points[3].x - points[0].x,
      points[3].y - points[0].y,
    );
    final right = math.atan2(
      points[2].x - points[1].x,
      points[2].y - points[1].y,
    );
    return (_angleDistance(top, bottom) + _angleDistance(left, right)) *
        90 /
        math.pi;
  }

  double? get skewAngle {
    final points = corners?.points;
    if (points == null) return null;
    final top = math.atan2(
      points[1].y - points[0].y,
      points[1].x - points[0].x,
    );
    final bottom = math.atan2(
      points[2].y - points[3].y,
      points[2].x - points[3].x,
    );
    return ((top + bottom) / 2) * 180 / math.pi;
  }

  double _angleDistance(double first, double second) {
    final difference = (first - second).abs() % math.pi;
    return math.min(difference, math.pi - difference);
  }

  DeveloperScannerLabState copyWith({
    DeveloperScannerLabStatus? status,
    DeveloperLabSource? source,
    DeveloperGeometryControls? geometryControls,
    DeveloperEnhancementControls? enhancementControls,
    Map<DeveloperLabFilter, Uint8List>? filterPreviews,
    Map<DeveloperLabFilter, double>? enhancementTimesMs,
    DeveloperLabFilter? selectedFilter,
    DocumentCorners? corners,
    double? confidence,
    DeveloperGeometryConfidences? confidences,
    double? detectionTimeMs,
    Uint8List? edgeBytes,
    Uint8List? maskBytes,
    Uint8List? perspectiveBytes,
    Uint8List? illuminationBytes,
    Uint8List? candidateContoursBytes,
    Uint8List? winningPolygonBytes,
    Uint8List? ocrInputBytes,
    List<DeveloperGeometryCandidateDiagnostic>? candidates,
    bool? showEdges,
    bool? showMask,
    String? ocrText,
    double? ocrConfidence,
    Set<String>? ocrLanguages,
    double? ocrTimeMs,
    String? exportDirectory,
    String? failure,
    bool clearGeometry = false,
    bool clearCorners = false,
    bool clearPerspective = false,
    bool clearOcr = false,
    bool clearExport = false,
    bool clearFailure = false,
  }) {
    return DeveloperScannerLabState(
      status: status ?? this.status,
      source: source ?? this.source,
      geometryControls: geometryControls ?? this.geometryControls,
      enhancementControls: enhancementControls ?? this.enhancementControls,
      filterPreviews: filterPreviews ?? this.filterPreviews,
      enhancementTimesMs: enhancementTimesMs ?? this.enhancementTimesMs,
      selectedFilter: selectedFilter ?? this.selectedFilter,
      corners: clearGeometry || clearCorners ? null : corners ?? this.corners,
      confidences: clearGeometry
          ? const DeveloperGeometryConfidences()
          : confidences ?? this.confidences,
      confidence: clearGeometry || clearCorners
          ? 0
          : confidence ?? this.confidence,
      detectionTimeMs: clearGeometry
          ? null
          : detectionTimeMs ?? this.detectionTimeMs,
      edgeBytes: clearGeometry ? null : edgeBytes ?? this.edgeBytes,
      maskBytes: clearGeometry ? null : maskBytes ?? this.maskBytes,
      perspectiveBytes: clearGeometry || clearCorners || clearPerspective
          ? null
          : perspectiveBytes ?? this.perspectiveBytes,
      illuminationBytes: clearGeometry
          ? null
          : illuminationBytes ?? this.illuminationBytes,
      candidateContoursBytes: clearGeometry
          ? null
          : candidateContoursBytes ?? this.candidateContoursBytes,
      winningPolygonBytes: clearGeometry
          ? null
          : winningPolygonBytes ?? this.winningPolygonBytes,
      ocrInputBytes: clearGeometry ? null : ocrInputBytes ?? this.ocrInputBytes,
      candidates: clearGeometry
          ? const <DeveloperGeometryCandidateDiagnostic>[]
          : candidates ?? this.candidates,
      showEdges: showEdges ?? this.showEdges,
      showMask: showMask ?? this.showMask,
      ocrText: clearOcr ? null : ocrText ?? this.ocrText,
      ocrConfidence: clearOcr ? null : ocrConfidence ?? this.ocrConfidence,
      ocrLanguages: clearOcr
          ? const <String>{}
          : ocrLanguages ?? this.ocrLanguages,
      ocrTimeMs: clearOcr ? null : ocrTimeMs ?? this.ocrTimeMs,
      exportDirectory: clearExport
          ? null
          : exportDirectory ?? this.exportDirectory,
      failure: clearFailure ? null : failure ?? this.failure,
    );
  }
}
