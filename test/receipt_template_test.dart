import 'package:aranestech_vendor_pos/features/auth/domain/vendor_session.dart';
import 'package:aranestech_vendor_pos/features/orders/domain/order_models.dart';
import 'package:aranestech_vendor_pos/features/printing/receipt_template.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const sampleStore = VendorStore(
    id: 1,
    storeName: 'Tindahan ni Maria',
    storeSlug: 'maria-store',
  );

  test('defaults to ACKNOWLEDGEMENT RECEIPT and non-OR footer', () {
    const tpl = ReceiptTemplate();
    final order = buildSampleReceiptOrder();
    final rendered = buildAcknowledgementReceipt(
      order,
      sampleStore,
      tpl,
      asciiOnly: true,
    );
    final text = rendered.toPlainText();

    expect(text, contains('Tindahan ni Maria'));
    expect(text, contains('ACKNOWLEDGEMENT RECEIPT'));
    expect(text, contains('Not an Official Receipt'));
    expect(text, contains('2x Iced Coffee'));
    expect(text, contains('P90.00'));
    expect(text, contains('TOTAL'));
    expect(text, contains('P155.00'));
    expect(text, contains('Bayad: CASH'));
    expect(text, contains('P200.00'));
    expect(text, contains('Sukli:'));
    expect(text, contains('P45.00'));
    expect(text.contains('₱'), isFalse);
  });

  test('handles utang payment line cleanly', () {
    const order = PosOrder(
      id: 9,
      orderNumber: 'ORD-9',
      customerName: 'Pedro',
      orderType: 'pickup',
      paymentMethod: 'credit',
      paymentStatus: 'pending',
      orderStatus: 'completed',
      subtotal: 75,
      deliveryFee: 0,
      discountAmount: 0,
      totalAmount: 75,
      items: [
        PosOrderItem(
          productName: 'Pancit Canton',
          unitPrice: 25,
          quantity: 3,
          lineTotal: 75,
        ),
      ],
    );
    final text = buildAcknowledgementReceipt(
      order,
      sampleStore,
      const ReceiptTemplate(),
    ).toPlainText();
    expect(text, contains('Bayad: UTANG'));
    expect(text, contains('UNPAID'));
  });

  test('clamps feedLines between 2 and 8', () {
    expect(const ReceiptTemplate(feedLines: 0).safeFeedLines, 2);
    expect(const ReceiptTemplate(feedLines: 20).safeFeedLines, 8);
    expect(const ReceiptTemplate(feedLines: 5).safeFeedLines, 5);
    expect(
      ReceiptTemplate.fromJson({'feedLines': 1}).safeFeedLines,
      2,
    );
    expect(
      ReceiptTemplate.fromJson({'feedLines': 99}).safeFeedLines,
      8,
    );
  });
}
