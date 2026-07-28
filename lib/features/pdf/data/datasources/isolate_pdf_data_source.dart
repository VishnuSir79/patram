import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:image/image.dart' as image;
import 'package:patram/features/pdf/data/datasources/pdf_data_source.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pdf_widgets;

/// Generates PDFs in one cancellable worker isolate per active export.
final class IsolatePdfDataSource implements PdfDataSource {
  static const _latinFontAsset = 'assets/fonts/IBMPlexSans-Regular.ttf';
  static const _devanagariFontAsset =
      'assets/fonts/IBMPlexSansDevanagari-Regular.ttf';

  final Map<String, _PdfWorkerJob> _jobs = {};

  @override
  Stream<PdfDataEvent> generate(PdfDataRequest request) {
    final job = _PdfWorkerJob();
    job.controller.onCancel = () => cancel(request.exportId);
    _jobs[request.exportId] = job;
    unawaited(_start(request, job));
    return job.controller.stream;
  }

  @override
  Future<void> cancel(String exportId) async {
    final job = _jobs.remove(exportId);
    if (job == null || job.isTerminal) {
      return;
    }
    job.isTerminal = true;
    job.isolate?.kill(priority: Isolate.immediate);
    job.closePorts();
    if (!job.controller.isClosed) {
      job.controller.addError(const PdfDataException('pdf_cancelled'));
      await job.controller.close();
    }
  }

  Future<void> _start(PdfDataRequest request, _PdfWorkerJob job) async {
    try {
      final latinData = await rootBundle.load(_latinFontAsset);
      final devanagariData = await rootBundle.load(_devanagariFontAsset);
      if (job.isTerminal) {
        return;
      }
      final events = ReceivePort();
      final errors = ReceivePort();
      final exits = ReceivePort();
      job
        ..events = events
        ..errors = errors
        ..exits = exits;
      events.listen((message) => _handleWorkerEvent(request, job, message));
      errors.listen((message) {
        _fail(request.exportId, job, 'pdf_worker_failed');
      });
      exits.listen((message) {
        if (!job.isTerminal) {
          _fail(request.exportId, job, 'pdf_worker_exited');
        }
      });
      final isolate = await Isolate.spawn<Map<String, Object?>>(
        _pdfWorkerMain,
        <String, Object?>{
          'sendPort': events.sendPort,
          'request': _requestMap(request),
          'latinFont': TransferableTypedData.fromList([_copyBytes(latinData)]),
          'devanagariFont': TransferableTypedData.fromList([
            _copyBytes(devanagariData),
          ]),
        },
        onError: errors.sendPort,
        onExit: exits.sendPort,
        errorsAreFatal: true,
        debugName: 'patram_pdf_export',
      );
      if (job.isTerminal) {
        isolate.kill(priority: Isolate.immediate);
      } else {
        job.isolate = isolate;
      }
    } on Object {
      _fail(request.exportId, job, 'pdf_worker_start_failed');
    }
  }

  void _handleWorkerEvent(
    PdfDataRequest request,
    _PdfWorkerJob job,
    Object? message,
  ) {
    if (job.isTerminal || message is! Map<Object?, Object?>) {
      return;
    }
    final type = message['type'];
    if (type == 'progress') {
      job.controller.add(
        PdfDataProgress(
          currentPageIndex: _intValue(message['currentPageIndex']),
          completedPages: _intValue(message['completedPages']),
          totalPages: _intValue(message['totalPages']),
          progress: _doubleValue(message['progress']),
        ),
      );
      return;
    }
    if (type == 'completed') {
      final transferred = message['bytes'];
      if (transferred is! TransferableTypedData) {
        _fail(request.exportId, job, 'pdf_invalid_worker_result');
        return;
      }
      final bytes = transferred.materialize().asUint8List();
      _complete(request.exportId, job, PdfDataCompleted(bytes));
      return;
    }
    if (type == 'failed') {
      final code = message['code'];
      _fail(
        request.exportId,
        job,
        code is String ? code : 'pdf_generation_failed',
      );
    }
  }

  void _complete(String exportId, _PdfWorkerJob job, PdfDataCompleted event) {
    if (job.isTerminal) {
      event.bytes.fillRange(0, event.bytes.length, 0);
      return;
    }
    job.isTerminal = true;
    if (identical(_jobs[exportId], job)) {
      _jobs.remove(exportId);
    }
    job.controller.add(event);
    unawaited(job.controller.close());
    job.closePorts();
  }

  void _fail(String exportId, _PdfWorkerJob job, String code) {
    if (job.isTerminal) {
      return;
    }
    job.isTerminal = true;
    if (identical(_jobs[exportId], job)) {
      _jobs.remove(exportId);
    }
    job.isolate?.kill(priority: Isolate.immediate);
    job.controller.addError(PdfDataException(code));
    unawaited(job.controller.close());
    job.closePorts();
  }

  Uint8List _copyBytes(ByteData data) {
    return Uint8List.fromList(
      data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
    );
  }

  int _intValue(Object? value) {
    if (value case final int result) {
      return result;
    }
    throw const PdfDataException('pdf_invalid_worker_result');
  }

  double _doubleValue(Object? value) {
    if (value case final num result) {
      return result.toDouble();
    }
    throw const PdfDataException('pdf_invalid_worker_result');
  }
}

final class _PdfWorkerJob {
  // The owning data source closes this controller on every terminal path.
  // ignore: close_sinks
  final StreamController<PdfDataEvent> controller =
      StreamController<PdfDataEvent>();
  Isolate? isolate;
  ReceivePort? events;
  ReceivePort? errors;
  ReceivePort? exits;
  bool isTerminal = false;

  void closePorts() {
    events?.close();
    errors?.close();
    exits?.close();
  }
}

Map<String, Object?> _requestMap(PdfDataRequest request) {
  return <String, Object?>{
    'paperSize': request.paperSize,
    'marginMillimeters': request.marginMillimeters,
    'compression': request.compression,
    'searchable': request.searchable,
    'watermarkText': request.watermarkText,
    'pages': request.pages.map(_pageMap).toList(growable: false),
  };
}

Map<String, Object?> _pageMap(PdfPageData page) {
  final searchText = page.searchText;
  return <String, Object?>{
    'path': page.path,
    'pageIndex': page.pageIndex,
    'rotationDegrees': page.rotationDegrees,
    'searchText': searchText == null
        ? null
        : <String, Object?>{
            'text': searchText.text,
            'hasExactLineMapping': searchText.hasExactLineMapping,
            'lines': searchText.lines
                .map(
                  (line) => <String, Object?>{
                    'text': line.text,
                    'left': line.left,
                    'top': line.top,
                    'right': line.right,
                    'bottom': line.bottom,
                  },
                )
                .toList(growable: false),
          },
  };
}

Future<void> _pdfWorkerMain(Map<String, Object?> message) async {
  final sendPort = message['sendPort']! as SendPort;
  try {
    final request = _workerMap(message['request']);
    final latinTransfer = message['latinFont']! as TransferableTypedData;
    final devanagariTransfer =
        message['devanagariFont']! as TransferableTypedData;
    final latinFont = pdf_widgets.Font.ttf(
      ByteData.sublistView(latinTransfer.materialize().asUint8List()),
    );
    final devanagariFont = pdf_widgets.Font.ttf(
      ByteData.sublistView(devanagariTransfer.materialize().asUint8List()),
    );
    final document = pdf_widgets.Document(
      title: 'Patram Document',
      creator: 'Patram',
      producer: 'Patram PDF Engine 1',
      compress: true,
    );
    final pages = _workerList(request['pages']);
    final paperSize = _workerString(request['paperSize']);
    final pageFormat = paperSize == 'letter'
        ? PdfPageFormat.letter
        : PdfPageFormat.a4;
    final margin =
        _workerDouble(request['marginMillimeters']) * PdfPageFormat.mm;
    final compression = _workerString(request['compression']);
    final searchable = request['searchable'] == true;
    final watermarkText = request['watermarkText'] is String
        ? request['watermarkText']! as String
        : null;

    for (var index = 0; index < pages.length; index += 1) {
      final page = _workerMap(pages[index]);
      final rendered = await _renderPageImage(page, compression);
      final searchText = page['searchText'];
      document.addPage(
        _buildPdfPage(
          format: pageFormat,
          margin: margin,
          imageBytes: rendered.bytes,
          imageWidth: rendered.width,
          imageHeight: rendered.height,
          searchText: searchable && searchText != null
              ? _workerMap(searchText)
              : null,
          watermarkText: watermarkText,
          latinFont: latinFont,
          devanagariFont: devanagariFont,
        ),
      );
      final completed = index + 1;
      sendPort.send(<String, Object?>{
        'type': 'progress',
        'currentPageIndex': index,
        'completedPages': completed,
        'totalPages': pages.length,
        'progress': (completed / pages.length) * 0.9,
      });
    }
    final bytes = await document.save(enableEventLoopBalancing: true);
    sendPort.send(<String, Object?>{
      'type': 'completed',
      'bytes': TransferableTypedData.fromList([bytes]),
    });
  } on FileSystemException {
    sendPort.send(<String, Object?>{
      'type': 'failed',
      'code': 'pdf_image_unavailable',
    });
  } on Object {
    sendPort.send(<String, Object?>{
      'type': 'failed',
      'code': 'pdf_generation_failed',
    });
  }
}

Future<_RenderedPageImage> _renderPageImage(
  Map<Object?, Object?> page,
  String compression,
) async {
  final bytes = await File(_workerString(page['path'])).readAsBytes();
  var decoded = image.decodeImage(bytes);
  if (decoded == null) {
    throw const FormatException('Unsupported image.');
  }
  final rotation = _workerInt(page['rotationDegrees']);
  if (rotation != 0) {
    decoded = image.copyRotate(decoded, angle: rotation);
  }
  final settings = switch (compression) {
    'low' => (maximumDimension: 4096, quality: 94),
    'high' => (maximumDimension: 2200, quality: 70),
    _ => (maximumDimension: 3200, quality: 84),
  };
  if (max(decoded.width, decoded.height) > settings.maximumDimension) {
    decoded = decoded.width >= decoded.height
        ? image.copyResize(
            decoded,
            width: settings.maximumDimension,
            interpolation: image.Interpolation.linear,
          )
        : image.copyResize(
            decoded,
            height: settings.maximumDimension,
            interpolation: image.Interpolation.linear,
          );
  }
  final encoded = image.encodeJpg(
    decoded,
    quality: settings.quality,
    chroma: compression == 'low'
        ? image.JpegChroma.yuv444
        : image.JpegChroma.yuv420,
  );
  return _RenderedPageImage(
    bytes: encoded,
    width: decoded.width,
    height: decoded.height,
  );
}

pdf_widgets.Page _buildPdfPage({
  required PdfPageFormat format,
  required double margin,
  required Uint8List imageBytes,
  required int imageWidth,
  required int imageHeight,
  required Map<Object?, Object?>? searchText,
  required String? watermarkText,
  required pdf_widgets.Font latinFont,
  required pdf_widgets.Font devanagariFont,
}) {
  final contentWidth = format.width - (margin * 2);
  final contentHeight = format.height - (margin * 2);
  final scale = min(contentWidth / imageWidth, contentHeight / imageHeight);
  final displayWidth = imageWidth * scale;
  final displayHeight = imageHeight * scale;
  final offsetX = (contentWidth - displayWidth) / 2;
  final offsetY = (contentHeight - displayHeight) / 2;
  final children = <pdf_widgets.Widget>[
    pdf_widgets.Positioned(
      left: offsetX,
      top: offsetY,
      right: contentWidth - offsetX - displayWidth,
      bottom: contentHeight - offsetY - displayHeight,
      child: pdf_widgets.Image(
        pdf_widgets.MemoryImage(imageBytes),
        fit: pdf_widgets.BoxFit.fill,
      ),
    ),
  ];
  if (searchText != null) {
    children.addAll(
      _searchTextWidgets(
        searchText: searchText,
        offsetX: offsetX,
        offsetY: offsetY,
        displayWidth: displayWidth,
        displayHeight: displayHeight,
        latinFont: latinFont,
        devanagariFont: devanagariFont,
      ),
    );
  }
  if (watermarkText != null && watermarkText.trim().isNotEmpty) {
    children.add(
      pdf_widgets.Positioned(
        right: 6,
        bottom: 6,
        child: pdf_widgets.Container(
          padding: const pdf_widgets.EdgeInsets.symmetric(
            horizontal: 6,
            vertical: 3,
          ),
          color: const PdfColor(1, 1, 1, 0.82),
          child: pdf_widgets.Text(
            watermarkText,
            style: pdf_widgets.TextStyle(
              color: const PdfColor(0.345, 0.231, 0.322, 0.9),
              font: latinFont,
              fontFallback: [devanagariFont],
              fontSize: 8,
            ),
          ),
        ),
      ),
    );
  }
  return pdf_widgets.Page(
    pageFormat: format,
    margin: pdf_widgets.EdgeInsets.all(margin),
    build: (context) =>
        pdf_widgets.Stack(fit: pdf_widgets.StackFit.expand, children: children),
  );
}

List<pdf_widgets.Widget> _searchTextWidgets({
  required Map<Object?, Object?> searchText,
  required double offsetX,
  required double offsetY,
  required double displayWidth,
  required double displayHeight,
  required pdf_widgets.Font latinFont,
  required pdf_widgets.Font devanagariFont,
}) {
  final text = _workerString(searchText['text']);
  if (text.trim().isEmpty) {
    return const [];
  }
  final style = pdf_widgets.TextStyle(
    font: latinFont,
    fontFallback: [devanagariFont],
    fontSize: 12,
    renderingMode: PdfTextRenderingMode.invisible,
  );
  final hasExactMapping = searchText['hasExactLineMapping'] == true;
  final lines = _workerList(searchText['lines']);
  if (hasExactMapping && lines.isNotEmpty) {
    return lines
        .map(_workerMap)
        .where(
          (line) => _hasBounds(line) && _workerString(line['text']).isNotEmpty,
        )
        .map(
          (line) => _positionedSearchLine(
            text: _workerString(line['text']),
            left: offsetX + _workerDouble(line['left']) * displayWidth,
            top: offsetY + _workerDouble(line['top']) * displayHeight,
            right: offsetX + _workerDouble(line['right']) * displayWidth,
            bottom: offsetY + _workerDouble(line['bottom']) * displayHeight,
            contentWidth: displayWidth + (offsetX * 2),
            contentHeight: displayHeight + (offsetY * 2),
            style: style,
          ),
        )
        .toList(growable: false);
  }
  final logicalLines = text
      .split(RegExp(r'\r?\n'))
      .where((line) => line.trim().isNotEmpty)
      .toList(growable: false);
  if (logicalLines.isEmpty) {
    return const [];
  }
  final lineHeight = displayHeight / logicalLines.length;
  return logicalLines.indexed
      .map((entry) {
        final (index, line) = entry;
        return _positionedSearchLine(
          text: line,
          left: offsetX,
          top: offsetY + (index * lineHeight),
          right: offsetX + displayWidth,
          bottom: offsetY + ((index + 1) * lineHeight),
          contentWidth: displayWidth + (offsetX * 2),
          contentHeight: displayHeight + (offsetY * 2),
          style: style,
        );
      })
      .toList(growable: false);
}

pdf_widgets.Widget _positionedSearchLine({
  required String text,
  required double left,
  required double top,
  required double right,
  required double bottom,
  required double contentWidth,
  required double contentHeight,
  required pdf_widgets.TextStyle style,
}) {
  return pdf_widgets.Positioned(
    left: left,
    top: top,
    right: max(0, contentWidth - right),
    bottom: max(0, contentHeight - bottom),
    child: pdf_widgets.FittedBox(
      fit: pdf_widgets.BoxFit.scaleDown,
      alignment: pdf_widgets.Alignment.centerLeft,
      child: pdf_widgets.Text(text, style: style, maxLines: 1, softWrap: false),
    ),
  );
}

bool _hasBounds(Map<Object?, Object?> line) {
  return line['left'] is num &&
      line['top'] is num &&
      line['right'] is num &&
      line['bottom'] is num;
}

Map<Object?, Object?> _workerMap(Object? value) {
  if (value case final Map<Object?, Object?> map) {
    return map;
  }
  throw const FormatException('Expected map.');
}

List<Object?> _workerList(Object? value) {
  if (value case final List<Object?> list) {
    return list;
  }
  throw const FormatException('Expected list.');
}

String _workerString(Object? value) {
  if (value case final String result) {
    return result;
  }
  throw const FormatException('Expected string.');
}

int _workerInt(Object? value) {
  if (value case final int result) {
    return result;
  }
  throw const FormatException('Expected integer.');
}

double _workerDouble(Object? value) {
  if (value case final num result) {
    return result.toDouble();
  }
  throw const FormatException('Expected number.');
}

final class _RenderedPageImage {
  const _RenderedPageImage({
    required this.bytes,
    required this.width,
    required this.height,
  });

  final Uint8List bytes;
  final int width;
  final int height;
}
