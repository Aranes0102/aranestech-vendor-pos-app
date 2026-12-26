import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/presentation/auth_controller.dart';
import '../../features/auth/presentation/login_screen.dart';
import '../../features/auth/presentation/splash_screen.dart';
import '../../features/expenses/presentation/expenses_screen.dart';
import '../../features/home/presentation/home_shell.dart';
import '../../features/inventory/presentation/inventory_screen.dart';
import '../../features/loyalty/presentation/loyalty_screen.dart';
import '../../features/orders/presentation/counter_sale_screen.dart';
import '../../features/printing/printer_settings_screen.dart';
import '../../features/shifts/presentation/shifts_screen.dart';
import '../../features/staff/presentation/staff_screen.dart';
import '../../features/store_settings/presentation/store_settings_screen.dart';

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
      GoRoute(
        path: '/inventory',
        builder: (context, state) => const InventoryScreen(),
      ),
      GoRoute(
        path: '/expenses',
        builder: (context, state) => const ExpensesScreen(),
      ),
      GoRoute(
        path: '/shifts',
        builder: (context, state) => const ShiftsScreen(),
      ),
      GoRoute(
        path: '/staff',
        builder: (context, state) => const StaffScreen(),
      ),
      GoRoute(
        path: '/loyalty',
        builder: (context, state) => const LoyaltyScreen(),
      ),
      GoRoute(
        path: '/store-settings',
        builder: (context, state) => const StoreSettingsScreen(),
      ),
    ],
  );
});
