import 'package:aranestech_vendor_pos/features/orders/data/orders_repository.dart';
import 'package:aranestech_vendor_pos/features/orders/domain/order_models.dart';
import 'package:aranestech_vendor_pos/features/orders/presentation/live_orders_screen.dart';
import 'package:aranestech_vendor_pos/features/orders/presentation/orders_controller.dart';
import 'package:aranestech_vendor_pos/features/products/data/products_repository.dart';
import 'package:aranestech_vendor_pos/features/products/domain/product_models.dart';
import 'package:aranestech_vendor_pos/features/products/presentation/product_image.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _png =
    'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==';

class FakeRepo implements OrdersRepository {
  FakeRepo(this.status);

  final Map<int, String> status;
  final requests = <String>[];
  bool failUpdate = false;

  PosOrder _order(int id) => PosOrder.fromJson({
    'id': id,
    'order_number': 'ORD-$id',
    'customer_name': id.isEven ? 'Maria Clara de los Santos' : '',
    'order_type': 'pickup',
    'payment_method': 'cash',
    'payment_status': id.isEven ? 'paid' : 'pending',
    'order_status': status[id],
    'total_amount': '1250.00',
    'created_at': '2026-12-20 03:15:00',
    'items': [
      for (var i = 1; i <= id; i++)
        {
          'product_id': i,
          'product_name': 'Item $i',
          'quantity': i,
          'unit_price': '10.00',
        },
    ],
  });

  @override
  Future<OrdersListResponse> fetchOrders({
    String range = 'today',
    String? status,
  }) async {
    requests.add('$range/$status');
    final ids = this.status.keys.where((k) => this.status[k] == status);
    return OrdersListResponse(
      orders: ids.map(_order).toList().reversed.toList(),
      range: range,
      activeCount: 4,
    );
  }

  @override
  Future<void> updateOrderStatus(
    int orderId, {
    String? orderStatus,
    String? paymentStatus,
  }) async {
    if (failUpdate) throw StateError('No signal');
    status[orderId] = orderStatus!;
  }

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class TestOrders extends OrdersController {
  @override
  OrdersState build() {
    Future.microtask(loadOrders);
    return const OrdersState(loading: true);
  }
}

Future<void> pumpBoard(
  WidgetTester t,
  FakeRepo repo, {
  double width = 360,
}) async {
  t.view.physicalSize = Size(width, 760);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    ProviderScope(
      overrides: [
        ordersRepositoryProvider.overrideWithValue(repo),
        productsListProvider.overrideWith(
          (ref) async => [
            PosProduct.fromJson({'id': 1, 'name': 'Item 1', 'image_url': _png}),
          ],
        ),
        ordersControllerProvider.overrideWith(TestOrders.new),
      ],
      child: const MaterialApp(home: Scaffold(body: LiveOrdersScreen())),
    ),
  );
  await t.pumpAndSettle();
}

void main() {
  FakeRepo board() => FakeRepo({
    1: 'pending',
    2: 'pending',
    3: 'preparing',
    4: 'ready',
    5: 'completed',
  });

  testWidgets('three rows, oldest order first, all dates', (t) async {
    final repo = board();
    await pumpBoard(t, repo);
    double y(String s) => t.getTopLeft(find.text(s)).dy;
    expect(y('Pending (2)'), lessThan(y('Preparing (1)')));
    expect(y('Preparing (1)'), lessThan(y('Ready (1)')));
    expect(y('ORD-1'), inExclusiveRange(y('Pending (2)'), y('Preparing (1)')));
    expect(
      t.getTopLeft(find.text('ORD-1')).dx,
      lessThan(t.getTopLeft(find.text('ORD-2')).dx),
    );
    expect(find.text('ORD-5'), findsNothing);
    expect(repo.requests, ['all/pending', 'all/preparing', 'all/ready']);
  });

  testWidgets('an order moves row by row until completed', (t) async {
    final repo = FakeRepo({1: 'pending'});
    await pumpBoard(t, repo);
    for (final (button, status) in [
      ('Accept', 'preparing'),
      ('Mark Ready', 'ready'),
      ('Complete', 'completed'),
    ]) {
      await t.tap(find.text(button));
      await t.pumpAndSettle();
      expect(repo.status[1], status);
    }
    expect(find.text('ORD-1'), findsNothing);
    expect(find.text('No ready orders'), findsOneWidget);
  });

  testWidgets('a failed update keeps the order and shows the error', (t) async {
    final repo = FakeRepo({1: 'pending'})..failUpdate = true;
    await pumpBoard(t, repo);
    await t.tap(find.text('Accept'));
    await t.pumpAndSettle();
    expect(find.text('No signal'), findsOneWidget);
    expect(find.text('Pending (1)'), findsOneWidget);
  });

  testWidgets('tapping a card opens details; cancel asks first', (t) async {
    final repo = FakeRepo({3: 'preparing'});
    await pumpBoard(t, repo);
    expect(find.text('+2 more items'), findsOneWidget);
    await t.tap(find.text('ORD-3'));
    await t.pumpAndSettle();
    expect(find.text('3x Item 3'), findsOneWidget);
    await t.tap(find.text('Cancel'));
    await t.pumpAndSettle();
    expect(repo.status[3], 'preparing');
    await t.tap(find.widgetWithText(FilledButton, 'Cancel Order'));
    await t.pumpAndSettle();
    expect(repo.status[3], 'cancelled');
    expect(find.text('3x Item 3'), findsNothing);
  });

  testWidgets('items show the product photo, or an icon without one', (
    t,
  ) async {
    await pumpBoard(t, FakeRepo({2: 'pending'}));
    final urls = t
        .widgetList<ProductImage>(find.byType(ProductImage))
        .map((w) => w.url);
    expect(urls, [_png, '']);
    await t.tap(find.text('ORD-2'));
    await t.pumpAndSettle();
    expect(find.byType(ProductImage), findsNWidgets(4));
  });

  testWidgets('history uses the date filter', (t) async {
    final repo = board();
    await pumpBoard(t, repo);
    await t.tap(find.text('Completed'));
    await t.pumpAndSettle();
    expect(repo.requests.last, 'today/completed');
    expect(find.text('ORD-5'), findsOneWidget);
    await t.tap(find.text('Week'));
    await t.pumpAndSettle();
    expect(repo.requests.last, 'week/completed');
  });

  testWidgets('no overflow on a small phone with large text', (t) async {
    t.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    await pumpBoard(t, board(), width: 320);
    expect(t.takeException(), isNull);
  });
}
