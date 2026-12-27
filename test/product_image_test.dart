import 'package:aranestech_vendor_pos/features/orders/presentation/counter_sale_screen.dart';
import 'package:aranestech_vendor_pos/features/products/data/products_repository.dart';
import 'package:aranestech_vendor_pos/features/products/domain/product_models.dart';
import 'package:aranestech_vendor_pos/features/products/presentation/product_image.dart';
import 'package:aranestech_vendor_pos/features/products/presentation/products_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _png =
    'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==';

PosProduct _p(int id, String name, String? img) => PosProduct.fromJson({
  'id': id,
  'name': name,
  'price': '15.00',
  'image_url': img,
});

ImageProvider _provider(WidgetTester t) =>
    (t.widget<Image>(find.byType(Image)).image as ResizeImage).imageProvider;

Future<void> _show(WidgetTester t, String url) => t.pumpWidget(
  MaterialApp(
    home: SizedBox(width: 100, height: 100, child: ProductImage(url)),
  ),
);

void main() {
  test('binabasa at iniingatan ang image_url', () {
    expect(_p(1, 'Kape', _png).copyWith(price: 20).imageUrl, _png);
    expect(_p(1, 'Kape', null).imageUrl, '');
  });

  testWidgets('base64 na litrato', (t) async {
    await _show(t, _png);
    expect(_provider(t), isA<MemoryImage>());
  });

  testWidgets('landas sa server', (t) async {
    await _show(t, '/img/halimbawa/tubig.webp');
    expect(
      (_provider(t) as NetworkImage).url,
      'https://shop.aranestech.com/img/halimbawa/tubig.webp',
    );
  });

  testWidgets('wala o sirang litrato: icon, walang crash', (t) async {
    for (final url in ['', 'data:image/webp;base64,@@@', 'file:///x.png']) {
      await _show(t, url);
      expect(
        find.byIcon(Icons.inventory_2_outlined),
        findsOneWidget,
        reason: url,
      );
    }
  });

  for (final width in [320.0, 412.0]) {
    testWidgets('may litrato at walang overflow sa lapad na $width', (t) async {
      t.view.physicalSize = Size(width, 800);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final items = [
        _p(1, 'Pancit Bihon na may Lumpia at Extra Toppings', _png),
        _p(2, 'Tubig', null),
      ];
      for (final screen in [
        const CounterSaleScreen(),
        const Scaffold(body: ProductsScreen()),
      ]) {
        await t.pumpWidget(
          ProviderScope(
            key: UniqueKey(),
            overrides: [
              productsListProvider.overrideWith((ref) async => items),
              categoriesListProvider.overrideWith(
                (ref) async => <PosCategory>[],
              ),
            ],
            child: MaterialApp(
              builder: (c, child) => MediaQuery(
                data: MediaQuery.of(c)
                    .copyWith(textScaler: const TextScaler.linear(1.3)),
                child: child!,
              ),
              home: screen,
            ),
          ),
        );
        await t.pumpAndSettle();
        expect(find.byType(ProductImage), findsNWidgets(2));
        expect(t.takeException(), isNull);
      }
    });
  }
}
