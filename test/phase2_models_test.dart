import 'package:aranestech_vendor_pos/features/expenses/domain/expense_models.dart';
import 'package:aranestech_vendor_pos/features/inventory/domain/inventory_models.dart';
import 'package:aranestech_vendor_pos/features/loyalty/domain/loyalty_models.dart';
import 'package:aranestech_vendor_pos/features/shifts/domain/shifts_models.dart';
import 'package:aranestech_vendor_pos/features/staff/domain/staff_models.dart';
import 'package:aranestech_vendor_pos/features/store_settings/domain/store_settings_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('parses InventoryOverview and InventoryMovement', () {
    final ov = InventoryOverview.fromJson({
      'can_manage': true,
      'supply_categories': ['General', 'Packaging'],
      'summary': {
        'low_stock_count': 2,
        'out_of_stock_count': 1,
        'alert_count': 3,
        'tracked_products': 5,
        'active_supplies': 2,
        'total_stock_value': '1450.50',
      },
      'products': [
        {
          'id': 1,
          'name': 'Iced Coffee',
          'category_name': 'Drinks',
          'unit_label': 'cup',
          'price': '45.00',
          'stock_quantity': '3',
          'low_stock_threshold': '10',
          'cost_price': '20.00',
          'track_stock': 1,
          'is_available': 1,
          'stock_status': 'low',
        },
      ],
      'supplies': [
        {
          'id': 9,
          'name': 'Plastic Cups',
          'category': 'Packaging',
          'unit_label': 'pack',
          'stock_quantity': '0',
          'low_stock_threshold': '5',
          'cost_price': '50.00',
          'stock_status': 'out',
        },
      ],
    });
    expect(ov.alertCount, 3);
    expect(ov.totalStockValue, 1450.5);
    expect(ov.products.single.stockStatus, 'low');
    expect(ov.supplies.single.stockStatus, 'out');

    final mov = InventoryMovement.fromJson({
      'id': 12,
      'item_type': 'product',
      'item_name': 'Iced Coffee',
      'unit_label': 'cup',
      'movement_type': 'restock',
      'quantity_delta': '20',
      'stock_before': '3',
      'stock_after': '23',
      'reason': 'Delivery',
      'actor_name': 'Owner',
    });
    expect(mov.quantityDelta, 20);
    expect(mov.stockAfter, 23);
  });

  test('parses ExpensesOverview', () {
    final exp = ExpensesOverview.fromJson({
      'total': '750.25',
      'range': 'month',
      'range_label': '30 Araw',
      'by_category': {'kuryente': '500.00', 'paninda': '250.25'},
      'expenses': [
        {
          'id': 1,
          'category': 'kuryente',
          'description': 'Casureco Bill',
          'amount': '500.00',
          'spent_at': '2026-12-26',
        },
      ],
    });
    expect(exp.total, 750.25);
    expect(exp.expenses.single.description, 'Casureco Bill');
  });

  test('parses ShiftTodayOverview and MyAttendanceState', () {
    final shift = ShiftTodayOverview.fromJson({
      'date': '2026-12-27',
      'now_time': '08:00',
      'due_phase': 'before',
      'attendance': {'id': 4},
      'summary': {'total_done': 1, 'total_items': 2},
      'checklists': {
        'before': [
          {
            'template_id': 10,
            'phase': 'before',
            'title': 'Buksan ang ilaw',
            'is_required': 1,
            'checked': 1,
          },
        ],
        'during': [],
        'closing': [
          {
            'template_id': 11,
            'phase': 'closing',
            'title': 'Bilangin ang kaha',
            'is_required': 1,
            'checked': 0,
          },
        ],
      },
    });
    expect(shift.onDuty, isTrue);
    expect(shift.totalDone, 1);
    expect(shift.checklists['before']!.single.checked, isTrue);

    final att = MyAttendanceState.fromJson({
      'today': '2026-12-27',
      'active_session': {
        'id': 4,
        'work_date': '2026-12-27',
        'time_in': '2026-12-27 00:00:00',
      },
      'records': [],
    });
    expect(att.isOnDuty, isTrue);
  });

  test('parses StaffMember, LoyaltyOverview, and StoreDetail', () {
    final staff = StaffMember.fromJson({
      'id': 8,
      'full_name': 'Nena Cruz',
      'email': 'nena@shop.com',
      'status': 'active',
      'pos_role': 'manager',
    });
    expect(staff.isActive, isTrue);
    expect(staff.posRole, 'manager');

    final loyalty = LoyaltyOverview.fromJson({
      'customers': [
        {'id': 2, 'customer_name': 'Ben', 'points_balance': '45'},
      ],
      'transactions': [
        {
          'id': 9,
          'customer_name': 'Ben',
          'type': 'earn',
          'points': 5,
          'description': 'Order ORD-9',
        },
      ],
    });
    expect(loyalty.customers.single.pointsBalance, 45);
    expect(loyalty.transactions.single.points, 5);

    final detail = StoreDetail.fromJson({
      'store_url': 'https://shop.aranestech.com/maria',
      'store': {
        'id': 1,
        'store_name': 'Maria Cafe',
        'store_slug': 'maria',
        'is_open': 1,
        'effective_is_open': 1,
        'allow_delivery': 1,
        'delivery_fee': '25.00',
        'free_wifi_minutes_per_order': '30',
      },
    });
    expect(detail.storeUrl, 'https://shop.aranestech.com/maria');
    expect(detail.deliveryFee, 25.0);
    expect(detail.freeWifiMinutesPerOrder, 30);
  });
}
