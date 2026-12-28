import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/app_config.dart';
import '../storage/token_storage.dart';

bool isAuthExpiredError(DioException err) {
  final status = err.response?.statusCode;
  if (status == 401) return true;
  if (status == 403) {
    final data = err.response?.data;
    if (data is Map) {
      final msg = (data['error'] ?? '').toString().toLowerCase();
      if (msg.contains('invalid or expired token') ||
          msg.contains('authentication token required')) {
        return true;
      }
    }
  }
  return false;
}

String extractApiError(Object err, {String fallback = 'Something went wrong.'}) {
  if (err is DioException) {
    final data = err.response?.data;
    if (data is Map && data['error'] != null) {
      return data['error'].toString();
    }
    if (err.type == DioExceptionType.connectionTimeout ||
        err.type == DioExceptionType.receiveTimeout ||
        err.type == DioExceptionType.sendTimeout) {
      return 'The server is slow or unreachable. Please try again.';
    }
    if (err.type == DioExceptionType.connectionError) {
      return 'No internet connection. Check your Wi-Fi or mobile data.';
    }
  }
  final s = err.toString().replaceFirst('Exception: ', '').replaceFirst('Bad state: ', '');
  return s.isNotEmpty ? s : fallback;
}

class ApiClient {
  ApiClient(this._tokenStorage, {Dio? dio})
      : dio = dio ??
            Dio(
              BaseOptions(
                baseUrl: AppConfig.apiBaseUrl,
                connectTimeout: const Duration(seconds: 15),
                receiveTimeout: const Duration(seconds: 20),
                sendTimeout: const Duration(seconds: 15),
                headers: const {
                  'Accept': 'application/json',
                  'Content-Type': 'application/json',
                  'X-Client-Type': AppConfig.mobileClientHeader,
                },
              ),
            ) {
    this.dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          options.headers['X-Client-Type'] = AppConfig.mobileClientHeader;
          final token = await _tokenStorage.readToken();
          if (token != null && token.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          handler.next(options);
        },
        onResponse: (response, handler) async {
          final renewed = response.headers.value('x-renewed-token');
          if (renewed != null && renewed.isNotEmpty) {
            await _tokenStorage.saveToken(renewed);
          }
          handler.next(response);
        },
      ),
    );
  }

  final TokenStorage _tokenStorage;
  final Dio dio;
}

final apiClientProvider = Provider<ApiClient>((ref) {
  return ApiClient(ref.watch(tokenStorageProvider));
});
