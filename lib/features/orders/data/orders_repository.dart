import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/utils/json_parsers.dart';
import '../domain/order_models.dart';

class OrdersRepository {
  OrdersRepository(this._api);

  final ApiClient _api;

  Future<OrdersListResponse> fetchOrders({
    String range = 'today',
    String? status,
  }) async {
    final params = <String, dynamic>{'range': range};
    if (status != null && status.isNotEmpty && status != 'all') {
      params['status'] = status;
    }
    final res = await _api.dio.get<Map<String, dynamic>>(
      '/api/vendor/orders',
      queryParameters: params,
    );
    return OrdersListResponse.fromJson(res.data ?? const {});
  }

  Future<CounterOrderResult> createCounterOrder({
    required List<Map<String, dynamic>> items,
    String customerName = '',
    String orderType = 'pickup',
    String notes = '',
    required String paymentMethod,
    double? cashReceived,
    int? creditAccountId,
    String creditName = '',
    String? creditPhone,
    bool paymentConfirmed = false,
    bool markCompleted = true,
  }) async {
    final res = await _api.dio.post<Map<String, dynamic>>(
      '/api/vendor/orders',
      data: {
        'customer_name': customerName.trim(),
        'order_type': orderType,
        'notes': notes.trim(),
        'payment_method': paymentMethod,
        'items': items,
        'cash_received': cashReceived,
        'credit_account_id': creditAccountId,
        'credit_name': creditName.trim(),
        'credit_phone': (creditPhone ?? '').trim().isEmpty
            ? null
            : creditPhone!.trim(),
        'payment_confirmed': paymentConfirmed,
        'mark_completed': markCompleted,
      },
    );
    final body = res.data ?? const {};
    final orderRaw = body['order'];
    final order = PosOrder.fromJson(
      Map<String, dynamic>.from(orderRaw as Map),
    );
    final cashRec = body['cash_received'] != null
        ? parseDouble(body['cash_received'])
        : cashReceived;
    final change = parseDouble(body['change_amount']);
    return CounterOrderResult(
      message: 'Order added.',
      order: order.copyWith(
        cashReceived: cashRec,
        changeAmount: change,
      ),
      cashReceived: cashRec,
      changeAmount: change,
      creditBalance: body['credit_balance'] != null
          ? parseDouble(body['credit_balance'])
          : null,
      completed: parseBool(body['completed']),
    );
  }

  Future<void> updateOrderStatus(
    int orderId, {
    required String orderStatus,
    String? paymentStatus,
  }) async {
    await _api.dio.patch(
      '/api/vendor/orders/$orderId/status',
      data: {
        'order_status': orderStatus,
        'payment_status': ?paymentStatus,
      },
    );
  }

  Future<QrphData> createQrph(int orderId) async {
    final res = await _api.dio.post<Map<String, dynamic>>(
      '/api/vendor/orders/$orderId/qrph',
    );
    return QrphData.fromJson(res.data ?? const {});
  }

  Future<bool> checkQrphPaid(int orderId) async {
    final res = await _api.dio.get<Map<String, dynamic>>(
      '/api/vendor/orders/$orderId/qrph',
    );
    return parseBool((res.data ?? const {})['bayad_na']);
  }

  Future<OrderWifiVoucherResult> generateWifiVoucher(
    int orderId, {
    int? minutes,
  }) async {
    final res = await _api.dio.post<Map<String, dynamic>>(
      '/api/vendor/orders/$orderId/wifi-voucher',
      data: {'minutes': ?minutes},
    );
    return OrderWifiVoucherResult.fromJson(res.data ?? const {});
  }
}

final ordersRepositoryProvider = Provider<OrdersRepository>((ref) {
  return OrdersRepository(ref.watch(apiClientProvider));
});
