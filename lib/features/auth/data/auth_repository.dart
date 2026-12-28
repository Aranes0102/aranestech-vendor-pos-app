import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../domain/vendor_session.dart';

class LoginResult {
  const LoginResult({required this.token, required this.session});

  final String token;
  final VendorSession session;
}

class AuthRepository {
  AuthRepository(this._api);

  final ApiClient _api;

  Future<LoginResult> login({
    required String email,
    required String password,
  }) async {
    final res = await _api.dio.post<Map<String, dynamic>>(
      '/api/auth/login',
      data: {
        'email': email.trim(),
        'password': password,
        'remember_device': true,
      },
    );
    final body = res.data ?? const {};
    final token = (body['token'] ?? '').toString();
    final userJson = body['user'];
    final vendorJson = body['vendor'];
    if (token.isEmpty || userJson is! Map) {
      throw StateError('Invalid response from the server.');
    }
    final user = PosUser.fromJson(Map<String, dynamic>.from(userJson));
    if (user.role != 'vendor' || vendorJson is! Map) {
      throw StateError(
        'The AranesTech POS app is for store vendor and staff accounts only.',
      );
    }
    final vendor = VendorStore.fromJson(Map<String, dynamic>.from(vendorJson));
    return LoginResult(
      token: token,
      session: VendorSession(user: user, vendor: vendor),
    );
  }

  Future<VendorSession> fetchMe() async {
    final res = await _api.dio.get<Map<String, dynamic>>('/api/auth/me');
    final body = res.data ?? const {};
    final userJson = body['user'];
    final vendorJson = body['vendor'];
    if (userJson is! Map || vendorJson is! Map) {
      throw StateError('No store is linked to this account.');
    }
    final user = PosUser.fromJson(Map<String, dynamic>.from(userJson));
    if (user.role != 'vendor' || user.status != 'active') {
      throw StateError('This account is not active.');
    }
    return VendorSession(
      user: user,
      vendor: VendorStore.fromJson(Map<String, dynamic>.from(vendorJson)),
    );
  }

  Future<void> logout() async {
    try {
      await _api.dio.post('/api/auth/logout', data: {'skip_time_out': true});
    } catch (_) {
      // Ignore network errors when clearing local session.
    }
  }
}

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository(ref.watch(apiClientProvider));
});
