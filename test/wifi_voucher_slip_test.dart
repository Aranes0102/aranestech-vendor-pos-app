import 'package:aranestech_vendor_pos/features/auth/domain/vendor_session.dart';
import 'package:aranestech_vendor_pos/features/orders/domain/order_models.dart';
import 'package:aranestech_vendor_pos/features/printing/receipt_template.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const store = VendorStore(
    id: 1,
    storeName: 'Maria Cafe',
    storeSlug: 'maria-cafe',
  );

  test('buildWifiVoucherSlip outputs compact separate ASCII 58mm slip', () {
    final slip = buildWifiVoucherSlip(
      code: 'wf-482913',
      minutes: 60,
      orderNumber: 'ORD-1042',
      store: store,
      template: const ReceiptTemplate(),
      expiresAt: DateTime.utc(2027, 1, 5, 4, 0),
    );
    final text = slip.toPlainText();

    expect(text, contains('Maria Cafe'));
    expect(text, contains('WIFI VOUCHER SLIP'));
    expect(text, contains('Order ORD-1042'));
    expect(text, contains('WF-482913'));
    expect(text, contains('Time: 1 hr (60 mins)'));
    expect(text, contains('Exp: 2027-01-05 (Single-use)'));
    expect(text.contains('₱'), isFalse);
  });

  test('Acknowledgement Receipt remains separate and omits Wi-Fi voucher code', () {
    final order = PosOrder.fromJson({
      'id': 42,
      'order_number': 'ORD-42',
      'customer_name': 'Ana',
      'order_type': 'pickup',
      'payment_method': 'cash',
      'payment_status': 'paid',
      'order_status': 'completed',
      'subtotal': '100.00',
      'delivery_fee': '0.00',
      'discount_amount': '0.00',
      'total_amount': '100.00',
      'wifi_voucher_code': 'WF-999111',
      'wifi_voucher_minutes': '60',
      'wifi_voucher_expires_at': '2027-01-05T12:00:00Z',
      'items': [
        {
          'product_name': 'Latte',
          'unit_price': '100.00',
          'quantity': 1,
          'line_total': '100.00',
        },
      ],
    });

    expect(order.hasWifiVoucher, isTrue);
    expect(order.wifiVoucherCode, 'WF-999111');
    expect(order.wifiVoucherMinutes, 60);
    expect(order.wifiVoucherExpiresAt, isNotNull);

    final receiptText = buildAcknowledgementReceipt(
      order,
      store,
      const ReceiptTemplate(),
    ).toPlainText();
    expect(receiptText, contains('ACKNOWLEDGEMENT RECEIPT'));
    expect(receiptText.contains('WF-999111'), isFalse);
    expect(receiptText.contains('WIFI VOUCHER'), isFalse);
  });
}
