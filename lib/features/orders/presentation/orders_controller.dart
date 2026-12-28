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

/// Live = the three working rows; the others are history lists by date.
enum OrdersView { live, completed, cancelled }

class OrdersState {
  const OrdersState({
    this.orders = const [],
    this.range = 'today',
    this.view = OrdersView.live,
    this.activeCount = 0,
    this.loading = false,
    this.error,
    this.bannerMessage,
    this.bannerIsError = false,
  });

  final List<PosOrder> orders;
  final String range;
  final OrdersView view;
  final int activeCount;
  final bool loading;
  final String? error;
  final String? bannerMessage;
  final bool bannerIsError;

  /// Oldest first, so the next order to work on is at the front of its row.
  List<PosOrder> withStatus(String status) =>
      orders.where((o) => o.orderStatus == status).toList()
        ..sort((a, b) => a.id.compareTo(b.id));

  OrdersState copyWith({
    List<PosOrder>? orders,
    String? range,
    OrdersView? view,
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
      view: view ?? this.view,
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
  int _loadSeq = 0;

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
    // A slower, older request must not overwrite a newer one.
    final seq = ++_loadSeq;
    final repo = ref.read(ordersRepositoryProvider);
    try {
      // Active orders are loaded for all dates, so one left over from
      // yesterday does not disappear from the board at midnight.
      final results = await Future.wait(
        state.view == OrdersView.live
            ? [
                for (final s in const ['pending', 'preparing', 'ready'])
                  repo.fetchOrders(range: 'all', status: s),
              ]
            : [repo.fetchOrders(range: state.range, status: state.view.name)],
      );
      if (seq != _loadSeq) return;
      state = state.copyWith(
        // Keyed by id: an order can change status between the three requests.
        orders: {
          for (final r in results)
            for (final o in r.orders) o.id: o,
        }.values.toList(),
        activeCount: results.last.activeCount,
        loading: false,
        clearError: true,
      );
    } catch (err) {
      if (seq != _loadSeq) return;
      state = state.copyWith(
        loading: false,
        error: extractApiError(err, fallback: 'Unable to load orders.'),
      );
    }
  }

  Future<void> setRange(String range) async {
    state = state.copyWith(range: range);
    await loadOrders();
  }

  Future<void> setView(OrdersView view) async {
    if (view == state.view) return;
    state = state.copyWith(view: view, orders: const []);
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

    final numLabel = newOrder?.orderNumber ?? 'New Order';
    state = state.copyWith(
      bannerMessage: 'New order: $numLabel!',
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
