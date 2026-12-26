import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

import '../../core/logs.dart';
import '../../core/settings.dart';
import '../../core/utils/api_envelope.dart';
import '../local/browser_storage_adapter.dart';
import 'http_client_factory.dart';

/// Raw binary response returned by gateway streaming endpoints.
class GatewayBinaryResponse {
  const GatewayBinaryResponse({
    required this.statusCode,
    required this.bytes,
    required this.headers,
  });

  final int statusCode;
  final Uint8List bytes;
  final Map<String, String> headers;

  String? header(String name) {
    final String target = name.toLowerCase();
    for (final MapEntry<String, String> entry in headers.entries) {
      if (entry.key.toLowerCase() == target) {
        return entry.value;
      }
    }
    return null;
  }
}

/// Low-level gateway HTTP adapter enforcing credentialed requests, automatic
/// `X-CSRF-Token` propagation on mutations, and Rule 28 Option 2 envelope parsing.
class GatewayHttpClient {
  GatewayHttpClient({
    this.config = defaultSupportsConfig,
    http.Client? httpClient,
    BrowserStorageAdapter? browserStorage,
  }) : _client = httpClient ?? createGatewayHttpClient(),
       _ownsClient = httpClient == null,
       browserStorage = browserStorage ?? createBrowserStorageAdapter();

  final SupportsConfig config;
  final http.Client _client;
  final bool _ownsClient;
  final BrowserStorageAdapter browserStorage;

  /// Reads the active CSRF token from the browser `csrf` cookie.
  String? readCsrfToken() {
    final String? token = browserStorage.readCookie(config.csrfCookieName)?.trim();
    return (token == null || token.isEmpty) ? null : token;
  }

  /// Sends a `GET` request and parses the Rule 28 Option 2 JSON envelope.
  Future<ApiEnvelope<T>> getJson<T>(
    String path, {
    Map<String, String>? queryParameters,
    Map<String, String>? headers,
    required T Function(dynamic rawData) dataParser,
  }) async {
    final Uri uri = config.apiUri(path, queryParameters);
    final http.Response response = await _send(
      'GET',
      uri,
      () => _client.get(
        uri,
        headers: _buildHeaders(
          includeJsonContentType: false,
          includeCsrf: false,
          extra: headers,
        ),
      ),
    );
    return ApiEnvelopeParser.parse<T>(
      statusCode: response.statusCode,
      rawBody: utf8.decode(response.bodyBytes, allowMalformed: true),
      dataParser: dataParser,
    );
  }

  /// Sends a `POST` JSON request with optional CSRF header propagation.
  Future<ApiEnvelope<T>> postJson<T>(
    String path, {
    Object? body,
    bool includeCsrf = true,
    Map<String, String>? headers,
    required T Function(dynamic rawData) dataParser,
  }) async {
    final Uri uri = config.apiUri(path);
    final String? encodedBody = body == null
        ? null
        : (body is String ? body : jsonEncode(body));
    final http.Response response = await _send(
      'POST',
      uri,
      () => _client.post(
        uri,
        headers: _buildHeaders(
          includeJsonContentType: encodedBody != null,
          includeCsrf: includeCsrf,
          extra: headers,
        ),
        body: encodedBody,
      ),
    );
    return ApiEnvelopeParser.parse<T>(
      statusCode: response.statusCode,
      rawBody: utf8.decode(response.bodyBytes, allowMalformed: true),
      dataParser: dataParser,
    );
  }

  /// Sends a `PATCH` JSON request with automatic CSRF header propagation.
  Future<ApiEnvelope<T>> patchJson<T>(
    String path, {
    Object? body,
    bool includeCsrf = true,
    Map<String, String>? headers,
    required T Function(dynamic rawData) dataParser,
  }) async {
    final Uri uri = config.apiUri(path);
    final String? encodedBody = body == null
        ? null
        : (body is String ? body : jsonEncode(body));
    final http.Response response = await _send(
      'PATCH',
      uri,
      () => _client.patch(
        uri,
        headers: _buildHeaders(
          includeJsonContentType: encodedBody != null,
          includeCsrf: includeCsrf,
          extra: headers,
        ),
        body: encodedBody,
      ),
    );
    return ApiEnvelopeParser.parse<T>(
      statusCode: response.statusCode,
      rawBody: utf8.decode(response.bodyBytes, allowMalformed: true),
      dataParser: dataParser,
    );
  }

  /// Uploads a multipart file field with automatic CSRF header propagation.
  Future<ApiEnvelope<T>> postMultipartFile<T>(
    String path, {
    required String fieldName,
    required String fileName,
    required Uint8List bytes,
    String contentType = 'application/octet-stream',
    bool includeCsrf = true,
    required T Function(dynamic rawData) dataParser,
  }) async {
    final Uri uri = config.apiUri(path);
    final http.MultipartRequest request = http.MultipartRequest('POST', uri);
    request.headers.addAll(
      _buildHeaders(
        includeJsonContentType: false,
        includeCsrf: includeCsrf,
      ),
    );
    MediaType? mediaType;
    try {
      mediaType = MediaType.parse(contentType);
    } catch (_) {
      mediaType = MediaType('application', 'octet-stream');
    }
    request.files.add(
      http.MultipartFile.fromBytes(
        fieldName,
        bytes,
        filename: fileName,
        contentType: mediaType,
      ),
    );

    final http.StreamedResponse streamed = await _send(
      'POST',
      uri,
      () => _client.send(request),
    );
    final http.Response response = await http.Response.fromStream(streamed);
    return ApiEnvelopeParser.parse<T>(
      statusCode: response.statusCode,
      rawBody: utf8.decode(response.bodyBytes, allowMalformed: true),
      dataParser: dataParser,
    );
  }

  /// Fetches an authenticated binary stream from the gateway.
  ///
  /// Non-200 responses are parsed as Rule 28 Option 2 [ApiException] errors.
  Future<GatewayBinaryResponse> getBinary(String path) async {
    final Uri uri = config.apiUri(path);
    final http.Response response = await _send(
      'GET',
      uri,
      () => _client.get(
        uri,
        headers: const <String, String>{
          'Accept': '*/*',
        },
      ),
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ApiEnvelopeParser.parseError(
        statusCode: response.statusCode,
        rawBody: utf8.decode(response.bodyBytes, allowMalformed: true),
      );
    }
    return GatewayBinaryResponse(
      statusCode: response.statusCode,
      bytes: response.bodyBytes,
      headers: response.headers,
    );
  }

  Map<String, String> _buildHeaders({
    required bool includeJsonContentType,
    required bool includeCsrf,
    Map<String, String>? extra,
  }) {
    final Map<String, String> headers = <String, String>{
      'Accept': 'application/json',
      if (includeJsonContentType) 'Content-Type': 'application/json',
    };
    if (includeCsrf) {
      final String? csrf = readCsrfToken();
      if (csrf != null) {
        headers[config.csrfHeaderName] = csrf;
      }
    }
    if (extra != null) {
      headers.addAll(extra);
    }
    return headers;
  }

  Future<R> _send<R>(
    String method,
    Uri uri,
    Future<R> Function() operation,
  ) async {
    try {
      return await operation().timeout(config.requestTimeout);
    } catch (error) {
      logError('gateway_http', '$method ${uri.path} failed', error);
      rethrow;
    }
  }

  void close() {
    if (_ownsClient) {
      _client.close();
    }
  }
}
