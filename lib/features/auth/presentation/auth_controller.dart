import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/socket_service.dart';
import '../../../core/storage/token_storage.dart';
import '../data/auth_repository.dart';
import '../domain/vendor_session.dart';

enum AuthStatus { restoring, unauthenticated, authenticated }

class AuthState {
  const AuthState({
    required this.status,
    this.session,
    this.error,
    this.busy = false,
  });

  final AuthStatus status;
  final VendorSession? session;
  final String? error;
  final bool busy;

  const AuthState.restoring() : this(status: AuthStatus.restoring);

  AuthState copyWith({
    AuthStatus? status,
    VendorSession? session,
    String? error,
    bool? busy,
    bool clearError = false,
    bool clearSession = false,
  }) {
    return AuthState(
      status: status ?? this.status,
      session: clearSession ? null : (session ?? this.session),
      error: clearError ? null : (error ?? this.error),
      busy: busy ?? this.busy,
    );
  }
}

class AuthController extends Notifier<AuthState> {
  bool _restoreStarted = false;

  @override
  AuthState build() {
    if (!_restoreStarted) {
      _restoreStarted = true;
      Future.microtask(restoreSession);
    }
    return const AuthState.restoring();
  }

  Future<void> restoreSession() async {
    final tokenStorage = ref.read(tokenStorageProvider);
    final cache = ref.read(sessionCacheProvider);
    final repo = ref.read(authRepositoryProvider);

    final token = await tokenStorage.readToken();
    if (token == null || token.isEmpty) {
      state = const AuthState(status: AuthStatus.unauthenticated);
      return;
    }

    final cached = await cache.read();
    if (cached != null) {
      state = AuthState(status: AuthStatus.authenticated, session: cached);
      ref.read(socketServiceProvider).connectForVendor(cached.vendor.id);
    }

    try {
      final fresh = await repo.fetchMe();
      await cache.save(fresh);
      state = AuthState(status: AuthStatus.authenticated, session: fresh);
      ref.read(socketServiceProvider).connectForVendor(fresh.vendor.id);
    } on DioException catch (err) {
      if (isAuthExpiredError(err)) {
        await _clearLocal();
        state = const AuthState(
          status: AuthStatus.unauthenticated,
          error: 'Your session has expired. Please log in again.',
        );
      } else if (cached == null) {
        state = AuthState(
          status: AuthStatus.unauthenticated,
          error: extractApiError(err),
        );
      }
      // If cached exists and error is transient/offline, stay logged in!
    } catch (err) {
      final msg = err.toString();
      if (msg.contains('This account is not active') || msg.contains('No store is linked')) {
        await _clearLocal();
        state = AuthState(
          status: AuthStatus.unauthenticated,
          error: extractApiError(err),
        );
      } else if (cached == null) {
        state = AuthState(
          status: AuthStatus.unauthenticated,
          error: extractApiError(err),
        );
      }
    }
  }

  Future<bool> signIn(String email, String password) async {
    state = state.copyWith(busy: true, clearError: true);
    try {
      final res = await ref.read(authRepositoryProvider).login(
            email: email,
            password: password,
          );
      await ref.read(tokenStorageProvider).saveToken(res.token);
      await ref.read(sessionCacheProvider).save(res.session);
      state = AuthState(status: AuthStatus.authenticated, session: res.session);
      ref.read(socketServiceProvider).connectForVendor(res.session.vendor.id);
      return true;
    } catch (err) {
      state = AuthState(
        status: AuthStatus.unauthenticated,
        error: extractApiError(err, fallback: 'Unable to log in.'),
      );
      return false;
    }
  }

  Future<void> signOut() async {
    state = state.copyWith(busy: true);
    await ref.read(authRepositoryProvider).logout();
    await _clearLocal();
    state = const AuthState(status: AuthStatus.unauthenticated);
  }

  Future<void> _clearLocal() async {
    ref.read(socketServiceProvider).disconnect();
    await ref.read(tokenStorageProvider).clearToken();
    await ref.read(sessionCacheProvider).clear();
  }
}

final authControllerProvider =
    NotifierProvider<AuthController, AuthState>(AuthController.new);
