import 'dart:convert';

import 'package:meta/meta.dart';

import 'collection_equals.dart';

/// Rule 28 Option 2 structured application message.
///
/// Canonical wire shape:
/// `{"code": "...", "text": "...", "details": { ... }}`
@immutable
class ApiEnvelopeMessage {
  const ApiEnvelopeMessage({
    required this.code,
    required this.text,
    this.details,
  });

  final String code;
  final String text;
  final Map<String, dynamic>? details;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is ApiEnvelopeMessage &&
        other.code == code &&
        other.text == text &&
        mapsEqual(other.details, details);
  }

  @override
  int get hashCode => Object.hash(
    code,
    text,
    details == null
        ? null
        : Object.hashAll(
            details!.entries.map(
              (MapEntry<String, dynamic> e) => Object.hash(e.key, e.value),
            ),
          ),
  );

  @override
  String toString() => 'ApiEnvelopeMessage(code: $code, text: $text)';
}

/// Parsed gateway API response envelope.
@immutable
class ApiEnvelope<T> {
  const ApiEnvelope({
    required this.statusCode,
    required this.message,
    required this.data,
  });

  final int statusCode;
  final ApiEnvelopeMessage message;
  final T data;

  bool get isSuccess => statusCode >= 200 && statusCode < 300;
}

/// Typed exception raised for non-2xx gateway responses or malformed payloads.
class ApiException implements Exception {
  const ApiException({
    required this.statusCode,
    required this.code,
    required this.text,
    this.details,
  });

  final int statusCode;
  final String code;
  final String text;
  final Map<String, dynamic>? details;

  bool get isUnauthorized => statusCode == 401;
  bool get isForbidden => statusCode == 403;
  bool get isAuthenticationFailure =>
      statusCode == 401 ||
      (statusCode == 403 &&
          (code == 'authentication_required' || code == 'forbidden'));
  bool get isCsrfError => code == 'csrf_invalid';
  bool get isNotFound => statusCode == 404;
  bool get isValidationError => statusCode == 400 || statusCode == 422;
  bool get isServiceUnavailable => statusCode == 502 || statusCode == 503;

  @override
  String toString() => 'ApiException($statusCode, $code): $text';
}

/// Parser for Rule 28 Option 2 JSON envelopes with compatibility for existing
/// legacy gateway string-message and `detail` responses.
abstract final class ApiEnvelopeParser {
  /// Parses a JSON response body into an [ApiEnvelope] using [dataParser].
  ///
  /// Throws [ApiException] when [statusCode] is outside 2xx or when the
  /// response payload is not valid JSON.
  static ApiEnvelope<T> parse<T>({
    required int statusCode,
    required String rawBody,
    required T Function(dynamic rawData) dataParser,
  }) {
    final dynamic decoded = _decodeJson(statusCode: statusCode, rawBody: rawBody);
    final ApiEnvelopeMessage message = extractMessage(
      statusCode: statusCode,
      decoded: decoded,
    );

    if (statusCode < 200 || statusCode >= 300) {
      throw ApiException(
        statusCode: statusCode,
        code: message.code,
        text: message.text,
        details: message.details,
      );
    }

    final dynamic rawData = decoded is Map<String, dynamic>
        ? decoded['data']
        : decoded;
    return ApiEnvelope<T>(
      statusCode: statusCode,
      message: message,
      data: dataParser(rawData),
    );
  }

  /// Parses an error payload (typically from a non-200 JSON or binary endpoint)
  /// into an [ApiException].
  static ApiException parseError({
    required int statusCode,
    required String rawBody,
  }) {
    final String trimmed = rawBody.trim();
    if (trimmed.isEmpty) {
      return ApiException(
        statusCode: statusCode,
        code: defaultCodeForStatus(statusCode),
        text: defaultTextForStatus(statusCode),
      );
    }
    try {
      final dynamic decoded = jsonDecode(trimmed);
      final ApiEnvelopeMessage msg = extractMessage(
        statusCode: statusCode,
        decoded: decoded,
      );
      return ApiException(
        statusCode: statusCode,
        code: msg.code,
        text: msg.text,
        details: msg.details,
      );
    } catch (_) {
      return ApiException(
        statusCode: statusCode,
        code: defaultCodeForStatus(statusCode),
        text: trimmed,
      );
    }
  }

  /// Extracts a normalized [ApiEnvelopeMessage] from a decoded JSON object.
  static ApiEnvelopeMessage extractMessage({
    required int statusCode,
    required dynamic decoded,
  }) {
    if (decoded is Map) {
      final dynamic rawMessage = decoded['message'];
      if (rawMessage is Map) {
        final String code = _readNonEmptyString(rawMessage['code']) ??
            defaultCodeForStatus(statusCode);
        final String text = _readNonEmptyString(rawMessage['text']) ??
            defaultTextForStatus(statusCode);
        final dynamic rawDetails = rawMessage['details'];
        final Map<String, dynamic>? details = rawDetails is Map
            ? Map<String, dynamic>.from(rawDetails)
            : null;
        return ApiEnvelopeMessage(code: code, text: text, details: details);
      }
      if (rawMessage is String && rawMessage.trim().isNotEmpty) {
        return ApiEnvelopeMessage(
          code: defaultCodeForStatus(statusCode),
          text: rawMessage.trim(),
        );
      }
      final String? detailText = _readNonEmptyString(decoded['detail']);
      if (detailText != null) {
        return ApiEnvelopeMessage(
          code: _deriveDetailCode(statusCode, detailText),
          text: detailText,
        );
      }
    }

    return ApiEnvelopeMessage(
      code: defaultCodeForStatus(statusCode),
      text: defaultTextForStatus(statusCode),
    );
  }

  static dynamic _decodeJson({
    required int statusCode,
    required String rawBody,
  }) {
    final String trimmed = rawBody.trim();
    if (trimmed.isEmpty) {
      if (statusCode >= 200 && statusCode < 300) {
        return <String, dynamic>{};
      }
      throw ApiException(
        statusCode: statusCode,
        code: defaultCodeForStatus(statusCode),
        text: defaultTextForStatus(statusCode),
      );
    }

    try {
      return jsonDecode(trimmed);
    } catch (_) {
      throw ApiException(
        statusCode: statusCode,
        code: statusCode >= 200 && statusCode < 300
            ? 'invalid_response_json'
            : defaultCodeForStatus(statusCode),
        text: statusCode >= 200 && statusCode < 300
            ? 'Server returned invalid JSON.'
            : trimmed,
      );
    }
  }

  static String? _readNonEmptyString(dynamic value) {
    if (value is String) {
      final String trimmed = value.trim();
      if (trimmed.isNotEmpty) {
        return trimmed;
      }
    }
    return null;
  }

  static String _deriveDetailCode(int statusCode, String detail) {
    final String lower = detail.toLowerCase();
    if (lower.contains('csrf')) {
      return 'csrf_invalid';
    }
    if (statusCode == 403 && lower.contains('session')) {
      return 'authentication_required';
    }
    return defaultCodeForStatus(statusCode);
  }

  static String defaultCodeForStatus(int statusCode) {
    if (statusCode >= 200 && statusCode < 300) {
      return 'ok';
    }
    switch (statusCode) {
      case 400:
        return 'bad_request';
      case 401:
        return 'authentication_required';
      case 403:
        return 'forbidden';
      case 404:
        return 'not_found';
      case 409:
        return 'conflict';
      case 413:
        return 'payload_too_large';
      case 415:
        return 'unsupported_media_type';
      case 422:
        return 'validation_error';
      case 429:
        return 'rate_limited';
      case 502:
        return 'upstream_failed';
      case 503:
        return 'service_unavailable';
      default:
        return 'http_$statusCode';
    }
  }

  static String defaultTextForStatus(int statusCode) {
    if (statusCode >= 200 && statusCode < 300) {
      return 'Request completed successfully.';
    }
    switch (statusCode) {
      case 400:
        return 'The request could not be processed.';
      case 401:
        return 'Authentication is required.';
      case 403:
        return 'You do not have permission to perform this action.';
      case 404:
        return 'The requested resource was not found.';
      case 422:
        return 'The submitted values are not valid.';
      case 502:
        return 'An upstream service failed to respond.';
      case 503:
        return 'The service is temporarily unavailable.';
      default:
        return 'Request failed with status $statusCode.';
    }
  }
}
