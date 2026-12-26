import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

import '../../core/logs.dart';
import 'browser_file_adapter.dart';

class _WebBrowserFileAdapter implements BrowserFileAdapter {
  @override
  Future<PickedBrowserFile?> pickFile({String? accept}) {
    final Completer<PickedBrowserFile?> completer =
        Completer<PickedBrowserFile?>();
    try {
      final web.HTMLInputElement input =
          web.document.createElement('input') as web.HTMLInputElement;
      input.type = 'file';
      if (accept != null && accept.trim().isNotEmpty) {
        input.accept = accept.trim();
      }

      void onChange(web.Event _) {
        unawaited(_readSelectedFile(input, completer));
      }

      void onCancel(web.Event _) {
        if (!completer.isCompleted) {
          completer.complete(null);
        }
      }

      input.addEventListener('change', onChange.toJS);
      input.addEventListener('cancel', onCancel.toJS);
      input.click();
    } catch (error) {
      logWarning('browser_file', 'pickFile failed: $error');
      if (!completer.isCompleted) {
        completer.complete(null);
      }
    }
    return completer.future;
  }

  Future<void> _readSelectedFile(
    web.HTMLInputElement input,
    Completer<PickedBrowserFile?> completer,
  ) async {
    try {
      final web.FileList? files = input.files;
      if (files == null || files.length == 0) {
        if (!completer.isCompleted) {
          completer.complete(null);
        }
        return;
      }
      final web.File? file = files.item(0);
      if (file == null) {
        if (!completer.isCompleted) {
          completer.complete(null);
        }
        return;
      }
      final JSArrayBuffer buffer = await file.arrayBuffer().toDart;
      final Uint8List bytes = buffer.toDart.asUint8List();
      final String contentType = file.type.trim().isNotEmpty
          ? file.type.trim()
          : inferContentTypeFromFileName(file.name);
      if (!completer.isCompleted) {
        completer.complete(
          PickedBrowserFile(
            fileName: file.name,
            bytes: bytes,
            contentType: contentType,
          ),
        );
      }
    } catch (error) {
      logWarning('browser_file', 'Failed reading selected file: $error');
      if (!completer.isCompleted) {
        completer.complete(null);
      }
    }
  }

  @override
  Future<void> saveFile({
    required String fileName,
    required Uint8List bytes,
    required String contentType,
  }) async {
    try {
      final web.Blob blob = web.Blob(
        <JSAny>[bytes.toJS].toJS,
        web.BlobPropertyBag(type: contentType),
      );
      final String objectUrl = web.URL.createObjectURL(blob);
      final web.HTMLAnchorElement anchor =
          web.document.createElement('a') as web.HTMLAnchorElement;
      anchor.href = objectUrl;
      anchor.download = fileName;
      anchor.style.display = 'none';
      web.document.body?.append(anchor);
      anchor.click();
      anchor.remove();
      Future<void>.delayed(
        const Duration(seconds: 5),
        () => web.URL.revokeObjectURL(objectUrl),
      );
    } catch (error) {
      logWarning('browser_file', 'saveFile($fileName) failed: $error');
    }
  }
}

BrowserFileAdapter createPlatformBrowserFileAdapter() =>
    _WebBrowserFileAdapter();
