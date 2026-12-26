import 'dart:typed_data';

import 'package:meta/meta.dart';

import 'browser_file_adapter_stub.dart'
    if (dart.library.js_interop) 'browser_file_adapter_web.dart' as impl;

/// Immutable file payload selected by the user in the browser.
@immutable
class PickedBrowserFile {
  PickedBrowserFile({
    required this.fileName,
    required Uint8List bytes,
    required this.contentType,
  }) : bytes = Uint8List.fromList(bytes);

  final String fileName;
  final Uint8List bytes;
  final String contentType;
}

/// Platform abstraction for picking upload files and saving downloaded
/// attachments in Flutter Web.
abstract class BrowserFileAdapter {
  /// Opens a file selection dialog and returns the selected file, or `null`
  /// when canceled.
  Future<PickedBrowserFile?> pickFile({String? accept});

  /// Triggers a browser download for [bytes] using [fileName] and [contentType].
  Future<void> saveFile({
    required String fileName,
    required Uint8List bytes,
    required String contentType,
  });
}

/// Creates the active platform [BrowserFileAdapter].
BrowserFileAdapter createBrowserFileAdapter() =>
    impl.createPlatformBrowserFileAdapter();

/// Deterministic in-memory [BrowserFileAdapter] for tests and non-web runtimes.
class InMemoryBrowserFileAdapter implements BrowserFileAdapter {
  InMemoryBrowserFileAdapter({this.nextPickedFile});

  /// File returned by the next [pickFile] call.
  PickedBrowserFile? nextPickedFile;

  /// Recorded files saved via [saveFile].
  final List<PickedBrowserFile> savedFiles = <PickedBrowserFile>[];

  @override
  Future<PickedBrowserFile?> pickFile({String? accept}) async => nextPickedFile;

  @override
  Future<void> saveFile({
    required String fileName,
    required Uint8List bytes,
    required String contentType,
  }) async {
    savedFiles.add(
      PickedBrowserFile(
        fileName: fileName,
        bytes: bytes,
        contentType: contentType,
      ),
    );
  }
}

/// Infers a safe MIME type from [fileName] when the browser omits `File.type`.
String inferContentTypeFromFileName(String fileName) {
  final String lower = fileName.trim().toLowerCase();
  if (lower.endsWith('.png')) {
    return 'image/png';
  }
  if (lower.endsWith('.jpg') || lower.endsWith('.jpeg')) {
    return 'image/jpeg';
  }
  if (lower.endsWith('.webp')) {
    return 'image/webp';
  }
  if (lower.endsWith('.gif')) {
    return 'image/gif';
  }
  if (lower.endsWith('.pdf')) {
    return 'application/pdf';
  }
  if (lower.endsWith('.txt') || lower.endsWith('.log')) {
    return 'text/plain';
  }
  if (lower.endsWith('.json')) {
    return 'application/json';
  }
  if (lower.endsWith('.csv')) {
    return 'text/csv';
  }
  if (lower.endsWith('.zip')) {
    return 'application/zip';
  }
  return 'application/octet-stream';
}
