import 'package:aranestech_vendor_pos/core/network/api_client.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  DioException makeErr(int status, Map<String, dynamic> body) {
    final opts = RequestOptions(path: '/api/vendor/analytics');
    return DioException(
      requestOptions: opts,
      response: Response(requestOptions: opts, statusCode: status, data: body),
      type: DioExceptionType.badResponse,
    );
  }

  test('treats 401 and expired-token 403 as auth expiration', () {
    expect(isAuthExpiredError(makeErr(401, {'error': 'Authentication token required'})), isTrue);
    expect(isAuthExpiredError(makeErr(403, {'error': 'Invalid or expired token'})), isTrue);
  });

  test('does NOT treat staff role 403 as auth expiration', () {
    expect(
      isAuthExpiredError(
        makeErr(403, {
          'error':
              'Hindi kasama ito sa pwede mong gawin. Live Orders at Lista ng Utang lang ang nasa iyo.',
        }),
      ),
      isFalse,
    );
    expect(
      isAuthExpiredError(makeErr(403, {'error': 'Sa may-ari lang ang Account Manager.'})),
      isFalse,
    );
  });
}
