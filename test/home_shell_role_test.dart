import 'package:aranestech_vendor_pos/core/network/socket_service.dart';
import 'package:aranestech_vendor_pos/features/auth/domain/vendor_session.dart';
import 'package:aranestech_vendor_pos/features/auth/presentation/auth_controller.dart';
import 'package:aranestech_vendor_pos/features/credit/data/credit_repository.dart';
import 'package:aranestech_vendor_pos/features/credit/domain/credit_models.dart';
import 'package:aranestech_vendor_pos/features/home/presentation/home_shell.dart';
import 'package:aranestech_vendor_pos/features/inventory/data/inventory_repository.dart';
import 'package:aranestech_vendor_pos/features/inventory/domain/inventory_models.dart';
import 'package:aranestech_vendor_pos/features/orders/domain/order_models.dart';
import 'package:aranestech_vendor_pos/features/orders/presentation/orders_controller.dart';
import 'package:aranestech_vendor_pos/features/products/data/products_repository.dart';
import 'package:aranestech_vendor_pos/features/sales_wallet/data/sales_wallet_repository.dart';
import 'package:aranestech_vendor_pos/features/sales_wallet/domain/sales_wallet_models.dart';
import 'package:aranestech_vendor_pos/features/shifts/data/shifts_repository.dart';
import 'package:aranestech_vendor_pos/features/shifts/domain/shifts_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _FakeAuth extends AuthController {
  _FakeAuth(this._session);
  final VendorSession _session;

  @override
  AuthState build() =>
      AuthState(status: AuthStatus.authenticated, session: _session);
}

class _FakeOrders extends OrdersController {
  @override
  OrdersState build() => const OrdersState(orders: <PosOrder>[], loading: false);

  @override
  Future<void> loadOrders({bool silent = false}) async {}
}

void main() {
  const store = VendorStore(id: 1, storeName: 'Test Shop', storeSlug: 'test');

  Widget buildApp(String posRole) {
    final session = VendorSession(
      user: PosUser(
        id: 1,
        role: 'vendor',
        fullName: 'User',
        email: 'u@test.com',
        status: 'active',
        posRole: posRole,
        isOwner: posRole == 'admin',
      ),
      vendor: store,
    );
    return ProviderScope(
      overrides: [
        authControllerProvider.overrideWith(() => _FakeAuth(session)),
        ordersControllerProvider.overrideWith(_FakeOrders.new),
        socketConnectedProvider.overrideWith((ref) => Stream.value(true)),
        creditOverviewProvider.overrideWith(
          (ref) async => const CreditOverview(
            accounts: [],
            recentEntries: [],
            totalUtang: 0,
            accountsWithBalance: 0,
            totalAccounts: 0,
          ),
        ),
        categoriesListProvider.overrideWith((ref) async => const []),
        productsListProvider.overrideWith((ref) async => const []),
        inventoryOverviewProvider.overrideWith(
          (ref) async => const InventoryOverview(
            canManage: true,
            lowStockCount: 1,
            outOfStockCount: 0,
            alertCount: 1,
            trackedProducts: 2,
            activeSupplies: 0,
            products: [],
            supplies: [],
          ),
        ),
        myAttendanceProvider.overrideWith(
          (ref) async => const MyAttendanceState(today: '2026-12-27'),
        ),
        myShiftTodayProvider.overrideWith(
          (ref) async => const ShiftTodayOverview(
            date: '2026-12-27',
            nowTime: '08:00',
            checklists: {'before': [], 'during': [], 'closing': []},
            totalDone: 0,
            totalItems: 0,
            onDuty: false,
          ),
        ),
        vendorAnalyticsProvider.overrideWith(
          (ref) async => const VendorAnalytics(
            totalRevenue: 0,
            todayRevenue: 0,
            todayOrders: 0,
            totalOrders: 0,
            completedOrders: 0,
            activeOrders: 0,
            cancelledOrders: 0,
            totalExpenses: 0,
            todayExpenses: 0,
            netIncome: 0,
            todayNet: 0,
            paymentBreakdown: [],
            topProducts: [],
            dailyReport: [],
          ),
        ),
        vendorWalletProvider.overrideWith(
          (ref) async => const VendorWallet(
            availableBalance: 0,
            incomingBalance: 0,
            pendingCashout: 0,
            totalCashedOut: 0,
            cashoutMinimum: 100,
            cashoutProcessingFee: 15,
            withdrawableFeePercent: 3,
            cashCounterInflow: 0,
            utangUnpaidTotal: 0,
            nextSettlementSchedule: '',
            cashoutRequests: [],
            cashFlow: [],
          ),
        ),
      ],
      child: const MaterialApp(home: HomeShell()),
    );
  }

  testWidgets('Owner sees 5 navigation tabs including More', (tester) async {
    await tester.pumpWidget(buildApp('admin'));
    await tester.pumpAndSettle();

    expect(find.text('Orders'), findsOneWidget);
    expect(find.text('Sales'), findsOneWidget);
    expect(find.text('Credit'), findsOneWidget);
    expect(find.text('Products'), findsOneWidget);
    expect(find.text('More'), findsOneWidget);
    expect(find.text('Off Duty'), findsOneWidget);
  });

  testWidgets('Staff sees Orders, Utang, Inventory, and Shifts only', (tester) async {
    await tester.pumpWidget(buildApp('staff'));
    await tester.pumpAndSettle();

    expect(find.text('Orders'), findsOneWidget);
    expect(find.text('Credit'), findsOneWidget);
    expect(find.text('Inventory'), findsOneWidget);
    expect(find.text('Shifts'), findsOneWidget);
    expect(find.text('Sales'), findsNothing);
    expect(find.text('Products'), findsNothing);
    expect(find.text('More'), findsNothing);
  });
}
