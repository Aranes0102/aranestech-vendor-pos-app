import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/presentation/auth_controller.dart';
import '../../features/auth/presentation/login_screen.dart';
import '../../features/auth/presentation/splash_screen.dart';
import '../../features/home/presentation/home_shell.dart';
import '../../features/orders/presentation/counter_sale_screen.dart';
import '../../features/printing/printer_settings_screen.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  final authState = ref.watch(authControllerProvider);

  return GoRouter(
    initialLocation: '/splash',
    redirect: (context, state) {
      final loc = state.matchedLocation;
      if (authState.status == AuthStatus.restoring) {
        return loc == '/splash' ? null : '/splash';
      }
      if (authState.status == AuthStatus.unauthenticated) {
        return loc == '/login' ? null : '/login';
      }
      if (loc == '/splash' || loc == '/login') {
        return '/home';
      }
      return null;
    },
    routes: [
      GoRoute(
        path: '/splash',
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: '/login',
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: '/home',
        builder: (context, state) => const HomeShell(),
      ),
      GoRoute(
        path: '/printers',
        builder: (context, state) => const PrinterSettingsScreen(),
      ),
      GoRoute(
        path: '/counter-sale',
        builder: (context, state) => const CounterSaleScreen(),
      ),
    ],
  );
});
