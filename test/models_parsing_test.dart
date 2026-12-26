import 'package:aranestech_vendor_pos/features/credit/domain/credit_models.dart';
import 'package:aranestech_vendor_pos/features/orders/domain/order_models.dart';
import 'package:aranestech_vendor_pos/features/products/domain/product_models.dart';
import 'package:aranestech_vendor_pos/features/sales_wallet/domain/sales_wallet_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('parses MySQL string decimals across domain models', () {
    final order = PosOrder.fromJson({
      'id': 42,
      'order_number': 'ORD-42',
      'customer_name': 'Ana',
      'order_type': 'pickup',
      'payment_method': 'cash',
      'payment_status': 'paid',
      'order_status': 'completed',
      'subtotal': '155.00',
      'delivery_fee': '0.00',
      'discount_amount': '0.00',
      'total_amount': '155.00',
      'cash_received': '200.00',
      'change_amount': '45.00',
      'created_at': '2026-12-27 03:15:00',
      'items': [
        {
          'id': 1,
          'product_id': 7,
          'product_name': 'Iced Coffee',
          'unit_price': '45.00',
          'quantity': 2,
          'line_total': '90.00',
        },
      ],
    });
    expect(order.totalAmount, 155.0);
    expect(order.cashReceived, 200.0);
    expect(order.changeAmount, 45.0);
    expect(order.items.first.unitPrice, 45.0);
    expect(order.createdAt, isNotNull);

    final product = PosProduct.fromJson({
      'id': 7,
      'category_id': 2,
      'name': 'Iced Coffee',
      'price': '45.50',
      'stock_quantity': '25',
      'track_stock': 1,
      'is_available': 1,
    });
    expect(product.price, 45.5);
    expect(product.stockQuantity, 25);
    expect(product.isAvailable, isTrue);

    final credit = CreditAccount.fromJson({
      'id': 3,
      'name': 'Ben',
      'balance': '320.75',
      'credit_limit': '1000.00',
      'is_active': 1,
    });
    expect(credit.balance, 320.75);
    expect(credit.creditLimit, 1000.0);

    final analytics = VendorAnalytics.fromJson({
      'summary': {
        'total_revenue': '12500.50',
        'today_revenue': '450.00',
        'today_orders': '6',
        'total_orders': 120,
        'completed_orders': 115,
        'active_orders': 2,
        'cancelled_orders': 3,
        'total_expenses': '1000.00',
        'today_expenses': '50.00',
        'net_income': '11500.50',
        'today_net': '400.00',
      },
      'payment_breakdown': {
        'cash': {'count': 80, 'revenue': '9000.00'},
      },
      'daily_report': [
        {
          'date': '2026-12-26',
          'orders_count': 4,
          'gross_sales': '350.00',
          'expenses': '0.00',
          'net': '350.00',
        },
      ],
    });
    expect(analytics.totalRevenue, 12500.5);
    expect(analytics.todayNet, 400.0);
    expect(analytics.dailyReport.single.grossSales, 350.0);

    final wallet = VendorWallet.fromJson({
      'wallet': {
        'available_gcash_balance': '500.00',
        'incoming_gcash_balance': '120.00',
        'pending_cashout': '0.00',
        'total_cashed_out': '300.00',
        'cashout_minimum': '100.00',
        'cashout_processing_fee': '15.00',
        'withdrawable_fee_percent': 3,
        'cash_counter_inflow': '2400.00',
        'utang_unpaid_total': '320.75',
      },
      'cashout_requests': [],
      'cash_flow': [],
    });
    expect(wallet.availableBalance, 500.0);
    expect(wallet.cashoutProcessingFee, 15.0);
    expect(wallet.utangUnpaidTotal, 320.75);
  });
}
