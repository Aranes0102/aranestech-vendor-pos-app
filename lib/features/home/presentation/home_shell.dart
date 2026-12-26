import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/network/socket_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../credit/presentation/credit_screen.dart';
import '../../orders/presentation/live_orders_screen.dart';
import '../../orders/presentation/orders_controller.dart';
import '../../products/presentation/products_screen.dart';
import '../../sales_wallet/presentation/sales_wallet_screen.dart';

class HomeShell extends ConsumerStatefulWidget {
  const HomeShell({super.key});

  @override
  ConsumerState<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends ConsumerState<HomeShell> {
  int _tabIndex = 0;

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(authControllerProvider).session;
    final socketConnected =
        ref.watch(socketConnectedProvider).value ?? false;
    final activeOrdersCount =
        ref.watch(ordersControllerProvider.select((s) => s.activeCount));

    final isStaff = session != null && !session.canViewSalesAndWallet;

    final pages = isStaff
        ? const <Widget>[
            LiveOrdersScreen(),
            CreditScreen(),
          ]
        : const <Widget>[
            LiveOrdersScreen(),
            SalesWalletScreen(),
            CreditScreen(),
            ProductsScreen(),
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
          ];

    final safeIdx = _tabIndex.clamp(0, pages.length - 1);

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              session?.vendor.storeName ?? 'AranesTech POS',
              style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800),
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
