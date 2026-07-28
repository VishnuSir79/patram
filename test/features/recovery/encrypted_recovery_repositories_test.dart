import 'package:flutter_test/flutter_test.dart';
import 'package:patram/core/security/secure_storage.dart';
import 'package:patram/features/document_session/data/repositories/encrypted_scan_session_recovery_repository.dart';
import 'package:patram/features/document_session/domain/entities/scan_session.dart';
import 'package:patram/features/document_session/domain/entities/session_image.dart';
import 'package:patram/features/document_session/domain/entities/session_page.dart';
import 'package:patram/features/ocr/data/repositories/encrypted_ocr_recovery_repository.dart';
import 'package:patram/features/ocr/domain/entities/ocr_document.dart';
import 'package:patram/features/ocr/domain/repositories/ocr_recovery_repository.dart';
import 'package:patram/features/ocr/presentation/providers/ocr_state.dart';
import 'package:patram/features/pdf/data/repositories/encrypted_pdf_recovery_repository.dart';
import 'package:patram/features/pdf/domain/entities/pdf_export.dart';
import 'package:patram/features/pdf/presentation/providers/pdf_export_state.dart';
import 'package:patram/features/scanner/data/repositories/encrypted_scanner_recovery_repository.dart';
import 'package:patram/features/scanner/domain/entities/captured_page.dart';
import 'package:patram/features/scanner/domain/entities/document_geometry.dart';
import 'package:patram/features/scanner/domain/entities/prepared_page.dart';
import 'package:patram/features/scanner/domain/repositories/scanner_recovery_repository.dart';
import 'package:patram/features/smart_id/data/repositories/encrypted_smart_id_recovery_repository.dart';
import 'package:patram/features/smart_id/domain/entities/smart_id_document.dart';

void main() {
  test(
    'active scan session survives an encrypted recovery round trip',
    () async {
      final storage = VolatileSecureStorage();
      final repository = EncryptedScanSessionRecoveryRepository(storage);
      final secured = await repository.secureImages(_scanSession());

      await repository.save(secured);
      final restored = await repository.read();

      expect(restored?.sessionId, 'session-1');
      expect(restored?.currentPageId, 'page-1');
      expect(restored?.pages.single.cropMetadata?.sourceQuarterTurns, 1);
      expect(
        restored?.pages.single.enhancementMetadata.filter,
        SessionEnhancementFilter.magicColor,
      );
      expect(restored?.pages.single.rotationMetadata.quarterTurns, 3);
      expect(
        storage.assetIdFor(restored!.pages.single.currentPreviewImage.uri),
        isNotNull,
      );
    },
  );

  test('scanner draft and approved order survive recovery', () async {
    final storage = VolatileSecureStorage();
    final repository = EncryptedScannerRecoveryRepository(storage, 'document');
    final secured = await repository.securePreparedPage(_preparedPage());

    await repository.save(
      ScannerRecoverySnapshot(
        batch: ScanBatch(pages: [secured]),
        cropDraft: null,
      ),
    );
    final restored = await repository.read(maximumPages: 25);

    expect(restored?.batch.pages.single.cropQuarterTurns, 1);
    expect(restored?.batch.pages.single.originalUri, isNotNull);
    expect(
      restored?.batch.pages.single.cropCorners,
      const DocumentCorners.fallback(),
    );
  });

  test(
    'OCR text, confidence, language, and progress survive recovery',
    () async {
      final storage = VolatileSecureStorage();
      final protected = await storage.protectFile(
        source: Uri.parse('file:///ocr-source.jpg'),
        assetId: 'sessions/session-1/page-1/enhancement',
      );
      final repository = EncryptedOcrRecoveryRepository(storage);
      final page = OcrPageText(
        pageId: 'page-1',
        pageIndex: 0,
        sourceText: 'Source text',
        editableText: 'Reviewed text',
        lines: const [
          OcrTextLine(
            text: 'Reviewed text',
            boundingBox: OcrBoundingBox(
              left: 0.1,
              top: 0.2,
              right: 0.8,
              bottom: 0.3,
            ),
            confidence: 0.87,
            languageTag: 'en',
          ),
        ],
        detectedLanguages: const {'en', 'hi'},
        script: OcrScript.devanagari,
        confidence: 0.87,
        engineVersion: 'test',
        recognizedAt: DateTime.utc(2026, 7, 25),
      );
      final document = OcrDocument(
        sessionId: 'session-1',
        sessionCreatedAt: DateTime.utc(2026, 7, 25),
        pageOrder: const ['page-1'],
        pages: {'page-1': page},
      );
      final state = OcrState(
        status: OcrQueueStatus.running,
        document: document,
        totalPages: 1,
        completedPages: 1,
        currentPageIndex: 0,
        currentPageId: 'page-1',
        issues: const [],
        revision: 3,
      );

      await repository.save(state, [
        OcrRecoverySource(
          pageId: 'page-1',
          pageIndex: 0,
          imageUri: protected.uri,
          rotationDegrees: 90,
        ),
      ]);
      final restored = await repository.read();

      expect(restored?.state.status, OcrQueueStatus.running);
      expect(restored?.state.completedPages, 1);
      expect(
        restored?.state.document?.pages['page-1']?.editableText,
        'Reviewed text',
      );
      expect(
        restored?.state.document?.pages['page-1']?.detectedLanguages,
        containsAll({'en', 'hi'}),
      );
      expect(restored?.sources.single.rotationDegrees, 90);
    },
  );

  test(
    'PDF configuration, searchable text, and progress survive recovery',
    () async {
      final storage = VolatileSecureStorage();
      final protected = await storage.protectFile(
        source: Uri.parse('file:///pdf-source.jpg'),
        assetId: 'sessions/session-1/page-1/crop',
      );
      final repository = EncryptedPdfRecoveryRepository(storage);
      final configuration = PdfExportConfiguration.defaults.copyWith(
        paperSize: PdfPaperSize.letter,
        compression: PdfCompressionPreset.high,
      );
      final source = PdfPageSource(
        pageId: 'page-1',
        pageIndex: 0,
        imageUri: protected.uri,
        pixelWidth: 2100,
        pixelHeight: 2970,
        rotationDegrees: 0,
        searchText: PdfSearchText(
          text: 'Reviewed text',
          hasExactLineMapping: true,
          lines: const [
            PdfSearchTextLine(
              text: 'Reviewed text',
              bounds: PdfTextBounds(
                left: 0.1,
                top: 0.1,
                right: 0.8,
                bottom: 0.2,
              ),
            ),
          ],
        ),
      );
      final state = PdfExportState(
        phase: PdfExportPhase.generating,
        sessionId: 'session-1',
        configuration: configuration,
        configurationLocked: false,
        searchableAvailable: true,
        totalPages: 1,
        completedPages: 0,
        currentPageIndex: 0,
        progress: 0.4,
        artifact: null,
        metadata: null,
        failure: null,
        handoffKind: null,
        revision: 2,
      );

      await repository.save(
        state: state,
        fileName: 'Patram-Document.pdf',
        sources: [source],
      );
      final restored = await repository.read();

      expect(restored?.phase, PdfExportPhase.generating);
      expect(restored?.configuration.paperSize, PdfPaperSize.letter);
      expect(restored?.configuration.compression, PdfCompressionPreset.high);
      expect(restored?.sources.single.searchText?.text, 'Reviewed text');
    },
  );

  test('Smart ID sides and layout survive encrypted recovery', () async {
    final storage = VolatileSecureStorage();
    final repository = EncryptedSmartIdRecoveryRepository(storage);
    final page = _scanSession().pages.single;
    final session = SmartIdSession(
      sessionId: 'smart-id-1',
      createdAt: DateTime.utc(2026, 7, 25),
      specification: SmartIdSpecification.forType(SmartIdType.aadhaar),
      orientation: SmartIdOrientation.portrait,
      marginMillimeters: 12,
      front: SmartIdSideCapture(side: SmartIdSide.front, page: page),
      back: SmartIdSideCapture(
        side: SmartIdSide.back,
        page: page.duplicate('page-2'),
      ),
    );
    final secured = await repository.secureImages(session);

    await repository.save(secured);
    final restored = await repository.read();

    expect(restored?.specification.type, SmartIdType.aadhaar);
    expect(restored?.orientation, SmartIdOrientation.portrait);
    expect(restored?.marginMillimeters, 12);
    expect(restored?.front?.page.originalImage.uri, isNotNull);
    expect(restored?.back?.page.originalImage.uri, isNotNull);
  });
}

ScanSession _scanSession() {
  final page = SessionPage(
    pageId: 'page-1',
    originalImage: SessionImageReference(
      uri: Uri.parse('file:///original.jpg'),
      width: 2400,
      height: 3200,
    ),
    processedImage: SessionImageReference(
      uri: Uri.parse('file:///crop.jpg'),
      width: 2100,
      height: 2970,
    ),
    cropMetadata: SessionCropMetadata(
      corners: const [
        SessionCropPoint(x: 0.05, y: 0.05),
        SessionCropPoint(x: 0.95, y: 0.05),
        SessionCropPoint(x: 0.95, y: 0.95),
        SessionCropPoint(x: 0.05, y: 0.95),
      ],
      sourceQuarterTurns: 1,
    ),
    enhancementMetadata: SessionEnhancementMetadata(
      filter: SessionEnhancementFilter.magicColor,
      parameters: SessionEnhancementParameters(
        adaptiveContrast: 0.5,
        adaptiveBrightness: 0.4,
        shadowRemoval: 0.6,
        highlightRecovery: 0.3,
        noiseReduction: 0.2,
        backgroundWhitening: 0.5,
        sharpening: 0.4,
        colorSaturation: 0.7,
      ),
      outputImage: SessionImageReference(
        uri: Uri.parse('file:///enhanced.jpg'),
        width: 2100,
        height: 2970,
      ),
      processorVersion: 'test-v1',
    ),
    rotationMetadata: const SessionRotationMetadata(quarterTurns: 3),
  );
  return ScanSession(
    sessionId: 'session-1',
    createdAt: DateTime.utc(2026, 7, 25),
    pages: [page],
    currentPageId: page.pageId,
    scanMode: ScanMode.document,
    coverPageId: page.pageId,
  );
}

PreparedPage _preparedPage() {
  return PreparedPage(
    uri: Uri.parse('file:///crop.jpg'),
    source: CapturedPageSource.camera,
    createdAt: DateTime.utc(2026, 7, 25),
    imageSize: const DocumentImageSize(width: 2100, height: 2970),
    originalUri: Uri.parse('file:///original.jpg'),
    originalImageSize: const DocumentImageSize(width: 2400, height: 3200),
    cropCorners: const DocumentCorners.fallback(),
    cropQuarterTurns: 1,
  );
}
