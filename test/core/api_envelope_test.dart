import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:supports/core/utils/api_envelope.dart';

void main() {
  group('ApiEnvelopeParser', () {
    test('parses Rule 28 Option 2 success envelope with details', () {
      final String body = jsonEncode(<String, dynamic>{
        'message': <String, dynamic>{
          'code': 'support_ticket_status_updated',
          'text': 'Support ticket status updated successfully.',
          'details': <String, dynamic>{'ticket_id': 't-1'},
        },
        'data': <String, dynamic>{'id': 't-1', 'status': 'closed'},
      });

      final ApiEnvelope<Map<String, dynamic>> envelope =
          ApiEnvelopeParser.parse<Map<String, dynamic>>(
        statusCode: 200,
        rawBody: body,
        dataParser: (dynamic raw) => Map<String, dynamic>.from(raw as Map),
      );

      expect(envelope.isSuccess, isTrue);
      expect(envelope.message.code, 'support_ticket_status_updated');
      expect(envelope.message.text, 'Support ticket status updated successfully.');
      expect(envelope.message.details, <String, dynamic>{'ticket_id': 't-1'});
      expect(envelope.data['status'], 'closed');
    });

    test('throws ApiException for Rule 28 Option 2 error envelope', () {
      final String body = jsonEncode(<String, dynamic>{
        'message': <String, dynamic>{
          'code': 'csrf_invalid',
          'text': 'A valid CSRF token is required.',
          'details': <String, dynamic>{'header': 'X-CSRF-Token'},
        },
        'data': null,
      });

      expect(
        () => ApiEnvelopeParser.parse<dynamic>(
          statusCode: 403,
          rawBody: body,
          dataParser: (dynamic raw) => raw,
        ),
        throwsA(
          isA<ApiException>()
              .having((ApiException e) => e.statusCode, 'statusCode', 403)
              .having((ApiException e) => e.code, 'code', 'csrf_invalid')
              .having((ApiException e) => e.isCsrfError, 'isCsrfError', isTrue)
              .having((ApiException e) => e.details?['header'], 'details', 'X-CSRF-Token'),
        ),
      );
    });

    test('parses legacy gateway string-message success envelope', () {
      final String body = jsonEncode(<String, dynamic>{
        'message': 'Support tickets retrieved successfully.',
        'data': <dynamic>[
          <String, dynamic>{'id': 't-1'},
        ],
      });

      final ApiEnvelope<List<dynamic>> envelope =
          ApiEnvelopeParser.parse<List<dynamic>>(
        statusCode: 200,
        rawBody: body,
        dataParser: (dynamic raw) => raw as List<dynamic>,
      );

      expect(envelope.message.code, 'ok');
      expect(envelope.message.text, 'Support tickets retrieved successfully.');
      expect(envelope.data, hasLength(1));
    });

    test('parses gateway detail error payload cleanly', () {
      final String body = jsonEncode(<String, dynamic>{
        'detail': 'Support tickets require an authenticated user session',
      });

      final ApiException exception = ApiEnvelopeParser.parseError(
        statusCode: 403,
        rawBody: body,
      );

      expect(exception.statusCode, 403);
      expect(exception.code, 'authentication_required');
      expect(exception.isAuthenticationFailure, isTrue);
      expect(
        exception.text,
        'Support tickets require an authenticated user session',
      );
    });

    test('rejects invalid JSON on 200 responses with ApiException', () {
      expect(
        () => ApiEnvelopeParser.parse<dynamic>(
          statusCode: 200,
          rawBody: '{not-valid-json',
          dataParser: (dynamic raw) => raw,
        ),
        throwsA(
          isA<ApiException>().having(
            (ApiException e) => e.code,
            'code',
            'invalid_response_json',
          ),
        ),
      );
    });
  });
}
