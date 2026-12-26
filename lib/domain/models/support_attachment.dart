import 'dart:typed_data';

import 'package:meta/meta.dart';

import '../../core/utils/collection_equals.dart';

/// Immutable metadata for an uploaded or referenced support ticket attachment.
@immutable
class SupportAttachment {
  const SupportAttachment({
    required this.reference,
    required this.downloadUri,
    this.fileName,
    this.contentType,
    this.sizeBytes,
  });

  final String reference;
  final Uri downloadUri;
  final String? fileName;
  final String? contentType;
  final int? sizeBytes;

  bool get isImage {
    final String mime = (contentType ?? '').toLowerCase();
    return mime.startsWith('image/');
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is SupportAttachment &&
        other.reference == reference &&
        other.downloadUri == downloadUri &&
        other.fileName == fileName &&
        other.contentType == contentType &&
        other.sizeBytes == sizeBytes;
  }

  @override
  int get hashCode =>
      Object.hash(reference, downloadUri, fileName, contentType, sizeBytes);
}

/// Immutable downloaded attachment payload returned by
/// `GET /apps/support/v1/attachments/{attachment_ref}`.
@immutable
class SupportAttachmentDownload {
  SupportAttachmentDownload({
    required this.reference,
    required this.fileName,
    required this.contentType,
    required Uint8List bytes,
    this.contentLength,
    this.etag,
  }) : bytes = Uint8List.fromList(bytes);

  final String reference;
  final String fileName;
  final String contentType;
  final Uint8List bytes;
  final int? contentLength;
  final String? etag;

  int get actualByteLength => bytes.length;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is SupportAttachmentDownload &&
        other.reference == reference &&
        other.fileName == fileName &&
        other.contentType == contentType &&
        other.contentLength == contentLength &&
        other.etag == etag &&
        listsEqual(other.bytes, bytes);
  }

  @override
  int get hashCode => Object.hash(
    reference,
    fileName,
    contentType,
    contentLength,
    etag,
    Object.hashAll(bytes),
  );
}
