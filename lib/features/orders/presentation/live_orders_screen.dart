import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../core/network/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/json_parsers.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../printing/printer_service.dart';
import '../../products/presentation/product_image.dart';
import '../data/orders_repository.dart';
import '../domain/order_models.dart';
import 'orders_controller.dart';
import 'wifi_voucher_dialog.dart';

const _muted = Color(0xFF64748B);

Color _statusColor(String status) => switch (status) {
  'pending' => AppTheme.amber,
  'preparing' => AppTheme.accent,
  'ready' => const Color(0xFF7C3AED),
  'completed' => AppTheme.primary,
  'cancelled' => AppTheme.danger,
  _ => _muted,
};

/// The next step for an order: button label, icon and resulting status.
(String, IconData, String)? _nextStep(String status) => switch (status) {
  'pending' => ('Accept', Icons.check, 'preparing'),
  'preparing' => ('Mark Ready', Icons.restaurant, 'ready'),
  'ready' => ('Complete', Icons.done_all, 'completed'),
  _ => null,
};

String _customer(PosOrder o) =>
    o.customerName.trim().isEmpty ? 'Walk-in' : o.customerName.trim();

/// Time only for today's orders; the date is shown for older ones.
String _when(DateTime? createdAt) {
  final today = formatDateTimePh(DateTime.now().toUtc()).split('  ').first;
  final full = formatDateTimePh(createdAt);
  return full.startsWith(today) ? formatTimePh(createdAt) : full;
}

void _toast(BuildContext context, String msg, {bool error = false}) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(msg),
      backgroundColor: error ? AppTheme.danger : AppTheme.primaryDark,
    ),
  );
}

Future<void> _setStatus(
  BuildContext context,
  WidgetRef ref,
  PosOrder order,
  String status,
) async {
  final err = await ref
      .read(ordersControllerProvider.notifier)
      .updateStatus(order.id, status);
  if (err != null && context.mounted) _toast(context, err, error: true);
}

class LiveOrdersScreen extends ConsumerWidget {
  const LiveOrdersScreen({super.key});

  static const _ranges = [
    ('today', 'Today'),
    ('yesterday', 'Yesterday'),
    ('week', 'Week'),
    ('month', 'Month'),
    ('all', 'All'),
  ];

  static const _rows = [
    ('pending', 'Pending'),
    ('preparing', 'Preparing'),
    ('ready', 'Ready'),
  ];

  void _openDetails(BuildContext context, PosOrder order) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (sheetCtx) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(18, 0, 18, 22),
        // The snackbars and dialogs belong to the screen, not to the sheet.
        child: _OrderDetails(
          order: order,
          screenContext: context,
          onDone: () => Navigator.pop(sheetCtx),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(ordersControllerProvider);
    final ctrl = ref.read(ordersControllerProvider.notifier);
    final live = state.view == OrdersView.live;

    return RefreshIndicator(
      onRefresh: () => ctrl.loadOrders(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (state.bannerMessage != null)
            MaterialBanner(
              backgroundColor: state.bannerIsError
                  ? const Color(0xFFFEF2F2)
                  : const Color(0xFFECFDF5),
              content: Text(
                state.bannerMessage!,
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: state.bannerIsError
                      ? AppTheme.danger
                      : AppTheme.primaryDark,
                ),
              ),
              actions: [
                TextButton(
                  onPressed: ctrl.clearBanner,
                  child: const Text('OK'),
                ),
              ],
            ),
          _ChipRow(
            children: [
              for (final v in OrdersView.values)
                ChoiceChip(
                  label: Text(switch (v) {
                    OrdersView.live =>
                      state.activeCount > 0
                          ? 'Live (${state.activeCount})'
                          : 'Live',
                    OrdersView.completed => 'Completed',
                    OrdersView.cancelled => 'Cancelled',
                  }),
                  selected: state.view == v,
                  onSelected: (_) => ctrl.setView(v),
                ),
            ],
          ),
          if (!live)
            _ChipRow(
              children: [
                for (final r in _ranges)
                  FilterChip(
                    label: Text(r.$2, style: const TextStyle(fontSize: 12)),
                    selected: state.range == r.$1,
                    onSelected: (_) => ctrl.setRange(r.$1),
                  ),
              ],
            ),
          Expanded(
            child: state.loading && state.orders.isEmpty
                ? const Center(child: CircularProgressIndicator())
                : state.error != null && state.orders.isEmpty
                ? _LoadError(message: state.error!, onRetry: ctrl.loadOrders)
                : live
                ? ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.only(top: 6, bottom: 92),
                    children: [
                      for (final (status, label) in _rows)
                        _StatusRow(
                          status: status,
                          label: label,
                          orders: state.withStatus(status),
                          onOpen: (o) => _openDetails(context, o),
                        ),
                    ],
                  )
                : state.orders.isEmpty
                ? ListView(
                    children: [
                      const SizedBox(height: 90),
                      const Icon(
                        Icons.receipt_long_outlined,
                        size: 48,
                        color: Color(0xFF94A3B8),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'No ${state.view.name} orders for this period.',
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: _muted, fontSize: 14),
                      ),
                    ],
                  )
                : ListView.separated(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(12, 4, 12, 92),
                    itemCount: state.orders.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (_, i) => Card(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: _OrderDetails(
                          order: state.orders[i],
                          screenContext: context,
                        ),
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _ChipRow extends StatelessWidget {
  const _ChipRow({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    padding: const EdgeInsets.symmetric(horizontal: 12),
    child: Row(spacing: 6, children: children),
  );
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(message, textAlign: TextAlign.center),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh),
            label: const Text('Try Again'),
          ),
        ],
      ),
    ),
  );
}

/// One row of the board: a heading with a count, then cards that scroll
/// sideways.
class _StatusRow extends StatelessWidget {
  const _StatusRow({
    required this.status,
    required this.label,
    required this.orders,
    required this.onOpen,
  });

  final String status;
  final String label;
  final List<PosOrder> orders;
  final ValueChanged<PosOrder> onOpen;

  @override
  Widget build(BuildContext context) {
    final color = _statusColor(status);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 6),
            child: Row(
              children: [
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '$label (${orders.length})',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (orders.isEmpty)
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 12),
              padding: const EdgeInsets.symmetric(vertical: 22),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(
                'No ${label.toLowerCase()} orders',
                style: const TextStyle(color: _muted, fontSize: 13),
              ),
            )
          else
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 10,
                children: [
                  for (final o in orders)
                    _BoardCard(
                      key: ValueKey(o.id),
                      order: o,
                      onOpen: () => onOpen(o),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _BoardCard extends ConsumerStatefulWidget {
  const _BoardCard({super.key, required this.order, required this.onOpen});

  final PosOrder order;
  final VoidCallback onOpen;

  @override
  ConsumerState<_BoardCard> createState() => _BoardCardState();
}

class _BoardCardState extends ConsumerState<_BoardCard> {
  bool _busy = false;

  Future<void> _advance(String status) async {
    setState(() => _busy = true);
    await _setStatus(context, ref, widget.order, status);
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final o = widget.order;
    final color = _statusColor(o.orderStatus);
    final next = _nextStep(o.orderStatus);
    final paid = o.paymentStatus == 'paid';
    const small = TextStyle(fontSize: 12, color: _muted);

    return SizedBox(
      width: 236,
      child: Card(
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: color.withValues(alpha: 0.45)),
        ),
        child: InkWell(
          onTap: widget.onOpen,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  o.orderNumber,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  '${_customer(o)} • ${o.orderTypeLabel} • ${_when(o.createdAt)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: small,
                ),
                const SizedBox(height: 6),
                // Two item lines at most, so the three rows fit on a phone.
                for (final item in o.items.take(o.items.length > 2 ? 1 : 2))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Row(
                      children: [
                        ProductThumb(item.productId, size: 34),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '${item.quantity}x ${item.productName}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 13),
                          ),
                        ),
                      ],
                    ),
                  ),
                if (o.items.length > 2)
                  Text('+${o.items.length - 1} more items', style: small),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        formatPeso(o.totalAmount),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.primaryDark,
                        ),
                      ),
                    ),
                    Text(
                      paid ? 'PAID' : 'UNPAID',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: paid ? AppTheme.primary : AppTheme.danger,
                      ),
                    ),
                  ],
                ),
                if (next != null) ...[
                  const SizedBox(height: 8),
                  _ActionBtn(
                    label: next.$1,
                    icon: next.$2,
                    color: _statusColor(next.$3),
                    onTap: _busy ? null : () => _advance(next.$3),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Everything about one order, with all its actions.
class _OrderDetails extends ConsumerWidget {
  const _OrderDetails({
    required this.order,
    required this.screenContext,
    this.onDone,
  });

  final PosOrder order;
  final BuildContext screenContext;

  /// Closes the sheet, when shown in one.
  final VoidCallback? onDone;

  Future<void> _print(WidgetRef ref) async {
    final store = ref.read(authControllerProvider).session?.vendor;
    if (store == null) return;
    final printer = ref.read(printerServiceProvider);
    onDone?.call();
    try {
      await printer.printOrderReceipt(order, store);
      if (screenContext.mounted) {
        _toast(screenContext, 'Receipt for ${order.orderNumber} sent!');
      }
    } catch (err) {
      if (screenContext.mounted) {
        _toast(screenContext, extractApiError(err), error: true);
      }
    }
  }

  Future<void> _showQrph(WidgetRef ref) async {
    final repo = ref.read(ordersRepositoryProvider);
    final ctrl = ref.read(ordersControllerProvider.notifier);
    onDone?.call();
    final QrphData data;
    try {
      data = await repo.createQrph(order.id);
    } catch (e) {
      if (screenContext.mounted) {
        _toast(screenContext, extractApiError(e), error: true);
      }
      return;
    }
    if (!screenContext.mounted) return;
    if (data.alreadyPaid) {
      _toast(screenContext, 'This order is already paid!');
    } else {
      await showDialog<void>(
        context: screenContext,
        builder: (_) => _QrphDialog(order: order, data: data),
      );
    }
    await ctrl.loadOrders(silent: true);
  }

  Future<void> _change(WidgetRef ref, String status) async {
    final ctrl = ref.read(ordersControllerProvider.notifier);
    onDone?.call();
    final err = await ctrl.updateStatus(order.id, status);
    if (err != null && screenContext.mounted) {
      _toast(screenContext, err, error: true);
    }
  }

  Future<void> _cancel(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dCtx) => AlertDialog(
        title: const Text('Cancel Order?'),
        content: Text('Are you sure you want to cancel ${order.orderNumber}?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dCtx, false),
            child: const Text('No'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dCtx, true),
            style: FilledButton.styleFrom(backgroundColor: AppTheme.danger),
            child: const Text('Cancel Order'),
          ),
        ],
      ),
    );
    if (ok == true && context.mounted) await _change(ref, 'cancelled');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final o = order;
    final color = _statusColor(o.orderStatus);
    final next = _nextStep(o.orderStatus);
    const small = TextStyle(fontSize: 12, color: _muted);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                o.orderNumber,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                o.statusLabel.toUpperCase(),
                style: TextStyle(
                  color: color,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              _customer(o),
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 13.5,
              ),
            ),
            Text('• ${o.orderTypeLabel}', style: small),
            Text('• ${_when(o.createdAt)}', style: small),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                '${o.paymentLabel} · ${o.paymentStatus.toUpperCase()}',
                style: const TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF334155),
                ),
              ),
            ),
            if (o.hasWifiVoucher)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: const Color(0xFFECFDF5),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: AppTheme.primary.withValues(alpha: 0.35),
                  ),
                ),
                child: Text(
                  'Wi-Fi: ${o.wifiVoucherCode} (${o.wifiVoucherMinutes ?? 0}m)',
                  style: const TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.primaryDark,
                  ),
                ),
              ),
          ],
        ),
        const Divider(height: 16),
        for (final item in o.items)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              children: [
                ProductThumb(item.productId, size: 44),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    '${item.quantity}x ${item.productName}',
                    style: const TextStyle(fontSize: 13.5),
                  ),
                ),
                Text(
                  formatPeso(item.lineTotal),
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        if (o.notes.trim().isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            'Note: ${o.notes}',
            style: small.copyWith(fontStyle: FontStyle.italic),
          ),
        ],
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text('TOTAL', style: TextStyle(fontWeight: FontWeight.w800)),
            Text(
              formatPeso(o.totalAmount),
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: AppTheme.primaryDark,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (next != null)
              _ActionBtn(
                label: next.$1,
                icon: next.$2,
                color: _statusColor(next.$3),
                onTap: () => _change(ref, next.$3),
              ),
            // Shortcut for orders handed over right away.
            if (o.isActive && o.orderStatus != 'ready')
              _ActionBtn(
                label: 'Complete',
                icon: Icons.done_all,
                color: AppTheme.primary,
                onTap: () => _change(ref, 'completed'),
              ),
            if (o.isUnpaidQrph)
              _ActionBtn(
                label: 'QRPH',
                icon: Icons.qr_code_2,
                color: const Color(0xFF0284C7),
                onTap: () => _showQrph(ref),
              ),
            OutlinedButton.icon(
              onPressed: () => _print(ref),
              icon: const Icon(Icons.print, size: 16),
              label: const Text('Print Receipt'),
            ),
            if (o.orderStatus != 'cancelled')
              OutlinedButton.icon(
                onPressed: () async {
                  await showWifiVoucherDialog(context, ref, o);
                  if (context.mounted) Navigator.pop(context);
                },
                icon: const Icon(Icons.wifi, size: 16),
                label: Text(o.hasWifiVoucher ? 'Reprint Wi-Fi' : 'Wi-Fi Voucher'),
              ),
            if (o.isActive)
              TextButton(
                onPressed: () => _cancel(context, ref),
                child: const Text(
                  'Cancel',
                  style: TextStyle(color: AppTheme.danger),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _ActionBtn extends StatelessWidget {
  const _ActionBtn({
    required this.label,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return FilledButton.icon(
      onPressed: onTap,
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, 42),
        backgroundColor: color,
        padding: const EdgeInsets.symmetric(horizontal: 14),
      ),
      icon: Icon(icon, size: 16),
      label: Text(label, style: const TextStyle(fontSize: 13)),
    );
  }
}

class _QrphDialog extends ConsumerStatefulWidget {
  const _QrphDialog({required this.order, required this.data});

  final PosOrder order;
  final QrphData data;

  @override
  ConsumerState<_QrphDialog> createState() => _QrphDialogState();
}

class _QrphDialogState extends ConsumerState<_QrphDialog> {
  Timer? _timer;
  bool _paid = false;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 3), (_) => _poll());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _poll() async {
    try {
      final paid = await ref
          .read(ordersRepositoryProvider)
          .checkQrphPaid(widget.order.id);
      if (paid && mounted) {
        _timer?.cancel();
        setState(() => _paid = true);
      }
    } catch (_) {
      // Retry on next tick.
    }
  }

  @override
  Widget build(BuildContext context) {
    final payload = widget.data.qrPayload;
    return AlertDialog(
      title: Text('QRPH • ${widget.order.orderNumber}'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            formatPeso(widget.data.amount),
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: AppTheme.primaryDark,
            ),
          ),
          const SizedBox(height: 12),
          if (_paid)
            const Column(
              children: [
                Icon(Icons.check_circle, size: 64, color: AppTheme.primary),
                SizedBox(height: 8),
                Text(
                  'PAID!',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.primary,
                  ),
                ),
              ],
            )
          else if (payload.isNotEmpty)
            SizedBox(
              width: 210,
              height: 210,
              child: QrImageView(data: payload, backgroundColor: Colors.white),
            )
          else
            const Text('The server did not return a QR code.'),
          const SizedBox(height: 8),
          if (!_paid)
            Text(
              widget.data.mode == 'sandbox'
                  ? 'Sandbox Mode: waiting for payment...'
                  : 'Ask the customer to scan with GCash / Maya / bank app.',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text('Close'),
        ),
      ],
    );
  }
}
