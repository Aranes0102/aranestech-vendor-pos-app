import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/socket_service.dart';
import '../../../core/storage/pos_prefs.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../printing/printer_service.dart';
import '../data/orders_repository.dart';
import '../domain/order_models.dart';

class OrdersState {
  const OrdersState({
    this.orders = const [],
    this.range = 'today',
    this.statusFilter = 'all',
    this.rangeLabel = 'Ngayon',
    this.activeCount = 0,
    this.loading = false,
    this.error,
    this.bannerMessage,
    this.bannerIsError = false,
  });

  final List<PosOrder> orders;
  final String range;
  final String statusFilter;
  final String rangeLabel;
  final int activeCount;
  final bool loading;
  final String? error;
  final String? bannerMessage;
  final bool bannerIsError;

  OrdersState copyWith({
    List<PosOrder>? orders,
    String? range,
    String? statusFilter,
    String? rangeLabel,
    int? activeCount,
    bool? loading,
    String? error,
    String? bannerMessage,
    bool? bannerIsError,
    bool clearError = false,
    bool clearBanner = false,
  }) {
    return OrdersState(
      orders: orders ?? this.orders,
      range: range ?? this.range,
      statusFilter: statusFilter ?? this.statusFilter,
      rangeLabel: rangeLabel ?? this.rangeLabel,
      activeCount: activeCount ?? this.activeCount,
      loading: loading ?? this.loading,
      error: clearError ? null : (error ?? this.error),
      bannerMessage:
          clearBanner ? null : (bannerMessage ?? this.bannerMessage),
      bannerIsError: bannerIsError ?? this.bannerIsError,
    );
  }
}

class OrdersController extends Notifier<OrdersState> {
  StreamSubscription<PosSocketEvent>? _socketSub;
  final Set<int> _autoPrintedOrderIds = {};
  bool _initialLoaded = false;

  @override
  OrdersState build() {
    _socketSub?.cancel();
    _socketSub = ref.read(socketServiceProvider).eventStream.listen(_onSocket);
    ref.onDispose(() => _socketSub?.cancel());

    if (!_initialLoaded) {
      _initialLoaded = true;
      Future.microtask(loadOrders);
    }
    return const OrdersState(loading: true);
  }

  Future<void> loadOrders({bool silent = false}) async {
    if (!silent) {
      state = state.copyWith(loading: true, clearError: true);
    }
    try {
      final res = await ref.read(ordersRepositoryProvider).fetchOrders(
            range: state.range,
            status: state.statusFilter == 'all' ? null : state.statusFilter,
          );
      state = state.copyWith(
        orders: res.orders,
        rangeLabel: res.rangeLabel,
        activeCount: res.activeCount,
        loading: false,
        clearError: true,
      );
    } catch (err) {
      state = state.copyWith(
        loading: false,
        error: extractApiError(err, fallback: 'Hindi ma-load ang mga order.'),
      );
    }
  }

  Future<void> setRange(String range) async {
    state = state.copyWith(range: range);
    await loadOrders();
  }

  Future<void> setStatusFilter(String status) async {
    state = state.copyWith(statusFilter: status);
    await loadOrders();
  }

  Future<String?> updateStatus(int orderId, String nextStatus) async {
    try {
      await ref
          .read(ordersRepositoryProvider)
          .updateOrderStatus(orderId, orderStatus: nextStatus);
      await loadOrders(silent: true);
      return null;
    } catch (err) {
      return extractApiError(err);
    }
  }

  void clearBanner() {
    state = state.copyWith(clearBanner: true);
  }

  Future<void> _onSocket(PosSocketEvent event) async {
    if (event.name == 'order:updated') {
      await loadOrders(silent: true);
      return;
    }
    if (event.name != 'order:new') return;

    await loadOrders(silent: true);
    final prefs = ref.read(posPrefsProvider).value ?? const PosPrefsData();
    PosOrder? newOrder;
    if (event.payload is Map) {
      try {
        newOrder = PosOrder.fromJson(
          Map<String, dynamic>.from(event.payload as Map),
        );
      } catch (_) {
        newOrder = null;
      }
    }

    if (prefs.soundAlertEnabled) {
      SystemSound.play(SystemSoundType.alert);
      HapticFeedback.heavyImpact();
    }

    final numLabel = newOrder?.orderNumber ?? 'Bagong Order';
    state = state.copyWith(
      bannerMessage: 'May bagong order: $numLabel!',
      bannerIsError: false,
    );

    if (prefs.autoPrintOnlineOrders &&
        newOrder != null &&
        newOrder.id > 0 &&
        !_autoPrintedOrderIds.contains(newOrder.id)) {
      _autoPrintedOrderIds.add(newOrder.id);
      final store = ref.read(authControllerProvider).session?.vendor;
      if (store != null && prefs.hasConfiguredPrinter) {
        try {
          await ref
              .read(printerServiceProvider)
              .printOrderReceipt(newOrder, store);
        } catch (err) {
          state = state.copyWith(
            bannerMessage: 'Auto-print error ($numLabel): ${extractApiError(err)}',
            bannerIsError: true,
          );
        }
      }
    }
  }
}

final ordersControllerProvider =
    NotifierProvider<OrdersController, OrdersState>(OrdersController.new);
