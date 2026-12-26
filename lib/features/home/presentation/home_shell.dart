import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/socket_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../credit/presentation/credit_screen.dart';
import '../../inventory/data/inventory_repository.dart';
import '../../inventory/presentation/inventory_screen.dart';
import '../../orders/presentation/live_orders_screen.dart';
import '../../orders/presentation/orders_controller.dart';
import '../../products/presentation/products_screen.dart';
import '../../sales_wallet/presentation/sales_wallet_screen.dart';
import '../../shifts/data/shifts_repository.dart';
import '../../shifts/presentation/shifts_screen.dart';
import 'more_hub_screen.dart';

class HomeShell extends ConsumerStatefulWidget {
  const HomeShell({super.key});

  @override
  ConsumerState<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends ConsumerState<HomeShell> {
  int _tabIndex = 0;

  Future<void> _onDutyTap(bool isOnDuty) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isOnDuty ? 'Mag-Time Out?' : 'Mag-Time In?'),
        content: Text(
          isOnDuty
              ? 'Isasara nito ang kasalukuyan mong shift.'
              : 'Itatala ang simula ng iyong duty ngayon.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(
              backgroundColor: isOnDuty ? AppTheme.danger : AppTheme.primary,
            ),
            child: Text(isOnDuty ? 'Time Out' : 'Time In'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      final repo = ref.read(shiftsRepositoryProvider);
      final msg = isOnDuty ? await repo.timeOut() : await repo.timeIn();
      ref.invalidate(myAttendanceProvider);
      ref.invalidate(myShiftTodayProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(msg),
            backgroundColor: AppTheme.primaryDark,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(extractApiError(e)),
            backgroundColor: AppTheme.danger,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(authControllerProvider).session;
    final socketConnected =
        ref.watch(socketConnectedProvider).value ?? false;
    final activeOrdersCount =
        ref.watch(ordersControllerProvider.select((s) => s.activeCount));
    final invAlertCount =
        ref.watch(inventoryOverviewProvider).value?.alertCount ?? 0;
    final isOnDuty = ref.watch(myAttendanceProvider).value?.isOnDuty ?? false;

    final isStaff = session != null && !session.canViewSalesAndWallet;

    final pages = isStaff
        ? const <Widget>[
            LiveOrdersScreen(),
            CreditScreen(),
            InventoryScreen(embedded: true),
            ShiftsScreen(embedded: true),
          ]
        : const <Widget>[
            LiveOrdersScreen(),
            SalesWalletScreen(),
            CreditScreen(),
            ProductsScreen(),
            MoreHubScreen(),
          ];

    final destinations = isStaff
        ? <NavigationDestination>[
            NavigationDestination(
              icon: Badge(
                isLabelVisible: activeOrdersCount > 0,
                label: Text('$activeOrdersCount'),
                child: const Icon(Icons.receipt_long_outlined),
              ),
              selectedIcon: Badge(
                isLabelVisible: activeOrdersCount > 0,
                label: Text('$activeOrdersCount'),
                child: const Icon(Icons.receipt_long),
              ),
              label: 'Orders',
            ),
            const NavigationDestination(
              icon: Icon(Icons.menu_book_outlined),
              selectedIcon: Icon(Icons.menu_book),
              label: 'Utang',
            ),
            NavigationDestination(
              icon: Badge(
                isLabelVisible: invAlertCount > 0,
                label: Text('$invAlertCount'),
                child: const Icon(Icons.warehouse_outlined),
              ),
              selectedIcon: Badge(
                isLabelVisible: invAlertCount > 0,
                label: Text('$invAlertCount'),
                child: const Icon(Icons.warehouse),
              ),
              label: 'Inventory',
            ),
            const NavigationDestination(
              icon: Icon(Icons.fact_check_outlined),
              selectedIcon: Icon(Icons.fact_check),
              label: 'Shifts',
            ),
          ]
        : <NavigationDestination>[
            NavigationDestination(
              icon: Badge(
                isLabelVisible: activeOrdersCount > 0,
                label: Text('$activeOrdersCount'),
                child: const Icon(Icons.receipt_long_outlined),
              ),
              selectedIcon: Badge(
                isLabelVisible: activeOrdersCount > 0,
                label: Text('$activeOrdersCount'),
                child: const Icon(Icons.receipt_long),
              ),
              label: 'Orders',
            ),
            const NavigationDestination(
              icon: Icon(Icons.bar_chart_outlined),
              selectedIcon: Icon(Icons.bar_chart),
              label: 'Sales',
            ),
            const NavigationDestination(
              icon: Icon(Icons.menu_book_outlined),
              selectedIcon: Icon(Icons.menu_book),
              label: 'Utang',
            ),
            const NavigationDestination(
              icon: Icon(Icons.inventory_2_outlined),
              selectedIcon: Icon(Icons.inventory_2),
              label: 'Products',
            ),
            NavigationDestination(
              icon: Badge(
                isLabelVisible: invAlertCount > 0,
                label: Text('$invAlertCount'),
                child: const Icon(Icons.grid_view_outlined),
              ),
              selectedIcon: Badge(
                isLabelVisible: invAlertCount > 0,
                label: Text('$invAlertCount'),
                child: const Icon(Icons.grid_view_rounded),
              ),
              label: 'More',
            ),
          ];

    final safeIdx = _tabIndex.clamp(0, pages.length - 1);

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              session?.vendor.storeName ?? 'AranesTech POS',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              overflow: TextOverflow.ellipsis,
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: socketConnected ? AppTheme.primary : AppTheme.amber,
                  ),
                ),
                const SizedBox(width: 5),
                Text(
                  '${socketConnected ? 'Live' : 'Reconnecting'} • ${session?.user.roleLabel ?? 'Vendor'}',
                  style: const TextStyle(
                    fontSize: 11,
                    color: Color(0xFF64748B),
                  ),
                ),
              ],
            ),
          ],
        ),
        actions: [
          TextButton.icon(
            onPressed: () => _onDutyTap(isOnDuty),
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              backgroundColor: isOnDuty
                  ? AppTheme.primary.withValues(alpha: 0.12)
                  : const Color(0xFFF1F5F9),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
            ),
            icon: Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isOnDuty ? AppTheme.primary : const Color(0xFF94A3B8),
              ),
            ),
            label: Text(
              isOnDuty ? 'On Duty' : 'Off Duty',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: isOnDuty ? AppTheme.primaryDark : const Color(0xFF475569),
              ),
            ),
          ),
          IconButton(
            onPressed: () => context.push('/printers'),
            tooltip: 'Printers & Settings',
            icon: const Icon(Icons.print_outlined),
          ),
        ],
      ),
      body: IndexedStack(index: safeIdx, children: pages),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/counter-sale'),
        icon: const Icon(Icons.add_shopping_cart),
        label: const Text(
          'Bagong Order',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: safeIdx,
        onDestinationSelected: (i) => setState(() => _tabIndex = i),
        destinations: destinations,
      ),
    );
  }
}
