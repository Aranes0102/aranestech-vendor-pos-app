import '../../../core/utils/json_parsers.dart';

class PosOrderItem {
  const PosOrderItem({
    this.id = 0,
    this.productId,
    required this.productName,
    required this.unitPrice,
    required this.quantity,
    required this.lineTotal,
    this.itemNotes,
  });

  final int id;
  final int? productId;
  final String productName;
  final double unitPrice;
  final int quantity;
  final double lineTotal;
  final String? itemNotes;

  factory PosOrderItem.fromJson(Map<String, dynamic> json) {
    final qty = parseInt(json['quantity'], fallback: 1);
    final unit = parseDouble(json['unit_price']);
    return PosOrderItem(
      id: parseInt(json['id']),
      productId: json['product_id'] != null ? parseInt(json['product_id']) : null,
      productName: (json['product_name'] ?? 'Item').toString(),
      unitPrice: unit,
      quantity: qty,
      lineTotal: json['line_total'] != null
          ? parseDouble(json['line_total'])
          : (unit * qty),
      itemNotes: json['item_notes']?.toString(),
    );
  }
}

class PosOrder {
  const PosOrder({
    required this.id,
    required this.orderNumber,
    required this.customerName,
    this.customerPhone,
    required this.orderType,
    this.deliveryLocation = '',
    this.notes = '',
    required this.paymentMethod,
    required this.paymentStatus,
    required this.orderStatus,
    required this.subtotal,
    required this.deliveryFee,
    required this.discountAmount,
    required this.totalAmount,
    this.cashReceived,
    this.changeAmount,
    this.createdAt,
    this.items = const [],
    this.wifiVoucherCode,
    this.wifiVoucherMinutes,
    this.wifiVoucherExpiresAt,
  });

  final int id;
  final String orderNumber;
  final String customerName;
  final String? customerPhone;
  final String orderType; // 'pickup' | 'delivery'
  final String deliveryLocation;
  final String notes;
  final String paymentMethod;
  final String paymentStatus;
  final String orderStatus;
  final double subtotal;
  final double deliveryFee;
  final double discountAmount;
  final double totalAmount;
  final double? cashReceived;
  final double? changeAmount;
  final DateTime? createdAt;
  final List<PosOrderItem> items;
  final String? wifiVoucherCode;
  final int? wifiVoucherMinutes;
  final DateTime? wifiVoucherExpiresAt;

  bool get hasWifiVoucher => (wifiVoucherCode ?? '').trim().isNotEmpty;

  String get paymentLabel => switch (paymentMethod) {
        'cash' => 'CASH',
        'credit' => 'CREDIT',
        'gcash_qr' => 'GCASH QR',
        'maya_qr' => 'MAYA QR',
        'paymongo_gcash' => 'GCASH',
        'paymongo_maya' => 'MAYA',
        'paymongo_qrph' => 'QRPH',
        'aranestech_wallet' => 'AT WALLET',
        _ => paymentMethod.toUpperCase(),
      };

  String get orderTypeLabel =>
      orderType == 'delivery' ? 'Delivery' : 'Pickup';

  String get statusLabel => switch (orderStatus) {
        'pending' => 'Pending',
        'preparing' => 'Preparing',
        'ready' => 'Ready',
        'completed' => 'Completed',
        'cancelled' => 'Cancelled',
        _ => orderStatus,
      };

  bool get isActive =>
      orderStatus == 'pending' ||
      orderStatus == 'preparing' ||
      orderStatus == 'ready';

  bool get isUnpaidQrph =>
      paymentMethod == 'paymongo_qrph' &&
      paymentStatus != 'paid' &&
      orderStatus != 'cancelled';

  PosOrder copyWith({
    double? cashReceived,
    double? changeAmount,
    String? orderStatus,
    String? paymentStatus,
    List<PosOrderItem>? items,
    String? wifiVoucherCode,
    int? wifiVoucherMinutes,
    DateTime? wifiVoucherExpiresAt,
  }) {
    return PosOrder(
      id: id,
      orderNumber: orderNumber,
      customerName: customerName,
      customerPhone: customerPhone,
      orderType: orderType,
      deliveryLocation: deliveryLocation,
      notes: notes,
      paymentMethod: paymentMethod,
      paymentStatus: paymentStatus ?? this.paymentStatus,
      orderStatus: orderStatus ?? this.orderStatus,
      subtotal: subtotal,
      deliveryFee: deliveryFee,
      discountAmount: discountAmount,
      totalAmount: totalAmount,
      cashReceived: cashReceived ?? this.cashReceived,
      changeAmount: changeAmount ?? this.changeAmount,
      createdAt: createdAt,
      items: items ?? this.items,
      wifiVoucherCode: wifiVoucherCode ?? this.wifiVoucherCode,
      wifiVoucherMinutes: wifiVoucherMinutes ?? this.wifiVoucherMinutes,
      wifiVoucherExpiresAt: wifiVoucherExpiresAt ?? this.wifiVoucherExpiresAt,
    );
  }

  factory PosOrder.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'];
    final items = <PosOrderItem>[];
    if (rawItems is List) {
      for (final e in rawItems) {
        if (e is Map) {
          items.add(PosOrderItem.fromJson(Map<String, dynamic>.from(e)));
        }
      }
    }
    return PosOrder(
      id: parseInt(json['id']),
      orderNumber: (json['order_number'] ?? '#${json['id'] ?? ''}').toString(),
      customerName: (json['customer_name'] ?? '').toString(),
      customerPhone: json['customer_phone']?.toString(),
      orderType: (json['order_type'] ?? 'pickup').toString(),
      deliveryLocation: (json['delivery_location'] ?? '').toString(),
      notes: (json['notes'] ?? '').toString(),
      paymentMethod: (json['payment_method'] ?? 'cash').toString(),
      paymentStatus: (json['payment_status'] ?? 'pending').toString(),
      orderStatus: (json['order_status'] ?? 'pending').toString(),
      subtotal: parseDouble(json['subtotal']),
      deliveryFee: parseDouble(json['delivery_fee']),
      discountAmount: parseDouble(json['discount_amount']),
      totalAmount: parseDouble(json['total_amount']),
      cashReceived:
          json['cash_received'] != null ? parseDouble(json['cash_received']) : null,
      changeAmount:
          json['change_amount'] != null ? parseDouble(json['change_amount']) : null,
      createdAt: parseDateTime(json['created_at']),
      items: items,
      wifiVoucherCode: json['wifi_voucher_code']?.toString(),
      wifiVoucherMinutes: json['wifi_voucher_minutes'] != null
          ? parseInt(json['wifi_voucher_minutes'])
          : null,
      wifiVoucherExpiresAt: parseDateTime(json['wifi_voucher_expires_at']),
    );
  }
}

class OrderWifiVoucherResult {
  const OrderWifiVoucherResult({
    required this.code,
    required this.minutes,
    this.expiresAt,
    this.routerName,
    this.alreadyExists = false,
    this.order,
  });

  final String code;
  final int minutes;
  final DateTime? expiresAt;
  final String? routerName;
  final bool alreadyExists;
  final PosOrder? order;

  factory OrderWifiVoucherResult.fromJson(Map<String, dynamic> json) {
    final v = json['voucher'] is Map
        ? Map<String, dynamic>.from(json['voucher'] as Map)
        : const <String, dynamic>{};
    final o = json['order'] is Map
        ? PosOrder.fromJson(Map<String, dynamic>.from(json['order'] as Map))
        : null;
    return OrderWifiVoucherResult(
      code: (v['code'] ?? '').toString(),
      minutes: parseInt(v['minutes']),
      expiresAt: parseDateTime(v['expires_at']),
      routerName: v['router_name']?.toString(),
      alreadyExists: parseBool(json['already_exists']),
      order: o,
    );
  }
}

class OrdersListResponse {
  const OrdersListResponse({
    required this.orders,
    required this.range,
    required this.activeCount,
    this.capped = false,
  });

  final List<PosOrder> orders;
  final String range;
  final int activeCount;
  final bool capped;

  factory OrdersListResponse.fromJson(Map<String, dynamic> json) {
    final list = <PosOrder>[];
    final raw = json['orders'];
    if (raw is List) {
      for (final item in raw) {
        if (item is Map) {
          list.add(PosOrder.fromJson(Map<String, dynamic>.from(item)));
        }
      }
    }
    return OrdersListResponse(
      orders: list,
      range: (json['range'] ?? 'today').toString(),
      activeCount: parseInt(json['active_count']),
      capped: parseBool(json['capped']),
    );
  }
}

class CounterOrderResult {
  const CounterOrderResult({
    required this.message,
    required this.order,
    this.cashReceived,
    this.changeAmount = 0,
    this.creditBalance,
    this.completed = false,
  });

  final String message;
  final PosOrder order;
  final double? cashReceived;
  final double changeAmount;
  final double? creditBalance;
  final bool completed;
}

class QrphData {
  const QrphData({
    required this.mode,
    required this.amount,
    this.qrRaw = '',
    this.payUrl = '',
    this.qrImageUrl = '',
    this.status = 'awaiting_payment',
    this.alreadyPaid = false,
    this.message = '',
  });

  final String mode;
  final double amount;
  final String qrRaw;
  final String payUrl;
  final String qrImageUrl;
  final String status;
  final bool alreadyPaid;
  final String message;

  String get qrPayload => qrRaw.isNotEmpty ? qrRaw : payUrl;

  factory QrphData.fromJson(Map<String, dynamic> json) {
    return QrphData(
      mode: (json['mode'] ?? 'sandbox').toString(),
      amount: parseDouble(json['amount']),
      qrRaw: (json['qr_raw'] ?? '').toString(),
      payUrl: (json['pay_url'] ?? '').toString(),
      qrImageUrl: (json['qr_image_url'] ?? '').toString(),
      status: (json['status'] ?? 'awaiting_payment').toString(),
      alreadyPaid: parseBool(json['already_paid']),
      message: (json['message'] ?? '').toString(),
    );
  }
}
