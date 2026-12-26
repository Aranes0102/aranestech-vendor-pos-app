import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../core/network/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/json_parsers.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../printing/printer_service.dart';
import '../data/orders_repository.dart';
import '../domain/order_models.dart';
import 'orders_controller.dart';

class LiveOrdersScreen extends ConsumerWidget {
  const LiveOrdersScreen({super.key});

  static const _ranges = [
    ('today', 'Ngayon'),
    ('yesterday', 'Kahapon'),
    ('week', 'Linggo'),
    ('month', 'Buwan'),
    ('all', 'Lahat'),
  ];

  static const _statuses = [
    ('all', 'Lahat'),
    ('pending', 'Pending'),
    ('preparing', 'Preparing'),
    ('ready', 'Ready'),
    ('completed', 'Tapos'),
    ('cancelled', 'Cancelled'),
  ];

  Color _statusColor(String status) => switch (status) {
        'pending' => AppTheme.amber,
        'preparing' => AppTheme.accent,
        'ready' => const Color(0xFF7C3AED),
        'completed' => AppTheme.primary,
        'cancelled' => AppTheme.danger,
        _ => const Color(0xFF64748B),
      };

  Future<void> _printOrder(
    BuildContext context,
    WidgetRef ref,
    PosOrder order,
  ) async {
    final store = ref.read(authControllerProvider).session?.vendor;
    if (store == null) return;
    try {
      await ref.read(printerServiceProvider).printOrderReceipt(order, store);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Napadala ang resibo ng ${order.orderNumber}!'),
            backgroundColor: AppTheme.primaryDark,
          ),
        );
      }
    } catch (err) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(extractApiError(err)),
            backgroundColor: AppTheme.danger,
          ),
        );
      }
    }
  }

  Future<void> _showQrph(
    BuildContext context,
    WidgetRef ref,
    PosOrder order,
  ) async {
    QrphData data;
    try {
      data = await ref.read(ordersRepositoryProvider).createQrph(order.id);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(extractApiError(e)),
            backgroundColor: AppTheme.danger,
          ),
        );
      }
      return;
    }
    if (!context.mounted) return;
    if (data.alreadyPaid) {
      await ref.read(ordersControllerProvider.notifier).loadOrders(silent: true);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Bayad na ang order na ito!')),
        );
      }
      return;
    }

    await showDialog<void>(
      context: context,
      builder: (ctx) => _QrphDialog(order: order, data: data),
    );
    await ref.read(ordersControllerProvider.notifier).loadOrders(silent: true);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(ordersControllerProvider);
    final ctrl = ref.read(ordersControllerProvider.notifier);

    return RefreshIndicator(
      onRefresh: () => ctrl.loadOrders(),
      child: Column(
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
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
              children: [
                for (final r in _ranges)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      label: Text(r.$2),
                      selected: state.range == r.$1,
                      onSelected: (_) => ctrl.setRange(r.$1),
                    ),
                  ),
              ],
            ),
          ),
          SizedBox(
            height: 42,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              children: [
                for (final s in _statuses)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: FilterChip(
                      label: Text(
                        s.$1 == 'all' && state.activeCount > 0
                            ? '${s.$2} (${state.activeCount} aktibo)'
                            : s.$2,
                        style: const TextStyle(fontSize: 12),
                      ),
                      selected: state.statusFilter == s.$1,
                      onSelected: (_) => ctrl.setStatusFilter(s.$1),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Expanded(
            child: state.loading && state.orders.isEmpty
                ? const Center(child: CircularProgressIndicator())
                : state.error != null && state.orders.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                state.error!,
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: 10),
                              OutlinedButton.icon(
                                onPressed: () => ctrl.loadOrders(),
                                icon: const Icon(Icons.refresh),
                                label: const Text('Subukan ulit'),
                              ),
                            ],
                          ),
                        ),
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
                                'Walang order sa "${state.rangeLabel}".',
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: Color(0xFF64748B),
                                  fontSize: 14,
                                ),
                              ),
                            ],
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.fromLTRB(12, 4, 12, 92),
                            itemCount: state.orders.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 10),
                            itemBuilder: (ctx, i) {
                              final o = state.orders[i];
                              final sc = _statusColor(o.orderStatus);
                              return Card(
                                child: Padding(
                                  padding: const EdgeInsets.all(14),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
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
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 9,
                                              vertical: 3,
                                            ),
                                            decoration: BoxDecoration(
                                              color: sc.withValues(alpha: 0.12),
                                              borderRadius:
                                                  BorderRadius.circular(20),
                                            ),
                                            child: Text(
                                              o.statusLabel.toUpperCase(),
                                              style: TextStyle(
                                                color: sc,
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
                                        crossAxisAlignment:
                                            WrapCrossAlignment.center,
                                        children: [
                                          Text(
                                            o.customerName.trim().isEmpty
                                                ? 'Walk-in'
                                                : o.customerName,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w600,
                                              fontSize: 13.5,
                                            ),
                                          ),
                                          Text(
                                            '• ${o.orderTypeLabel}',
                                            style: const TextStyle(
                                              fontSize: 12,
                                              color: Color(0xFF64748B),
                                            ),
                                          ),
                                          Text(
                                            '• ${formatTimePh(o.createdAt)}',
                                            style: const TextStyle(
                                              fontSize: 12,
                                              color: Color(0xFF64748B),
                                            ),
                                          ),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 6,
                                              vertical: 2,
                                            ),
                                            decoration: BoxDecoration(
                                              color: const Color(0xFFF1F5F9),
                                              borderRadius:
                                                  BorderRadius.circular(6),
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
                                        ],
                                      ),
                                      const Divider(height: 16),
                                      for (final item in o.items)
                                        Padding(
                                          padding: const EdgeInsets.only(
                                            bottom: 3,
                                          ),
                                          child: Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.spaceBetween,
                                            children: [
                                              Expanded(
                                                child: Text(
                                                  '${item.quantity}x ${item.productName}',
                                                  style: const TextStyle(
                                                    fontSize: 13.5,
                                                  ),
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
                                          style: const TextStyle(
                                            fontSize: 12,
                                            fontStyle: FontStyle.italic,
                                            color: Color(0xFF64748B),
                                          ),
                                        ),
                                      ],
                                      const SizedBox(height: 8),
                                      Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        children: [
                                          const Text(
                                            'TOTAL',
                                            style: TextStyle(
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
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
                                          if (o.orderStatus == 'pending')
                                            _ActionBtn(
                                              label: 'Tanggapin',
                                              icon: Icons.check,
                                              color: AppTheme.accent,
                                              onTap: () => ctrl.updateStatus(
                                                o.id,
                                                'preparing',
                                              ),
                                            ),
                                          if (o.orderStatus == 'preparing')
                                            _ActionBtn(
                                              label: 'Ready Na',
                                              icon: Icons.restaurant,
                                              color: const Color(0xFF7C3AED),
                                              onTap: () => ctrl.updateStatus(
                                                o.id,
                                                'ready',
                                              ),
                                            ),
                                          if (o.orderStatus == 'ready' ||
                                              o.orderStatus == 'preparing' ||
                                              o.orderStatus == 'pending')
                                            _ActionBtn(
                                              label: 'Tapos',
                                              icon: Icons.done_all,
                                              color: AppTheme.primary,
                                              onTap: () => ctrl.updateStatus(
                                                o.id,
                                                'completed',
                                              ),
                                            ),
                                          if (o.isUnpaidQrph)
                                            _ActionBtn(
                                              label: 'QRPH',
                                              icon: Icons.qr_code_2,
                                              color: const Color(0xFF0284C7),
                                              onTap: () =>
                                                  _showQrph(context, ref, o),
                                            ),
                                          OutlinedButton.icon(
                                            onPressed: () =>
                                                _printOrder(context, ref, o),
                                            icon: const Icon(
                                              Icons.print,
                                              size: 16,
                                            ),
                                            label: const Text('Print Resibo'),
                                          ),
                                          if (o.isActive)
                                            TextButton(
                                              onPressed: () async {
                                                final ok =
                                                    await showDialog<bool>(
                                                  context: context,
                                                  builder: (dCtx) =>
                                                      AlertDialog(
                                                    title: const Text(
                                                      'I-cancel ang Order?',
                                                    ),
                                                    content: Text(
                                                      'Sigurado ka bang ikakansela ang ${o.orderNumber}?',
                                                    ),
                                                    actions: [
                                                      TextButton(
                                                        onPressed: () =>
                                                            Navigator.pop(
                                                          dCtx,
                                                          false,
                                                        ),
                                                        child:
                                                            const Text('Hindi'),
                                                      ),
                                                      FilledButton(
                                                        onPressed: () =>
                                                            Navigator.pop(
                                                          dCtx,
                                                          true,
                                                        ),
                                                        style: FilledButton
                                                            .styleFrom(
                                                          backgroundColor:
                                                              AppTheme.danger,
                                                        ),
                                                        child: const Text(
                                                          'Cancel Order',
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                );
                                                if (ok == true) {
                                                  final err = await ctrl
                                                      .updateStatus(
                                                    o.id,
                                                    'cancelled',
                                                  );
                                                  if (err != null &&
                                                      context.mounted) {
                                                    ScaffoldMessenger.of(
                                                      context,
                                                    ).showSnackBar(
                                                      SnackBar(
                                                        content: Text(err),
                                                        backgroundColor:
                                                            AppTheme.danger,
                                                      ),
                                                    );
                                                  }
                                                }
                                              },
                                              child: const Text(
                                                'Cancel',
                                                style: TextStyle(
                                                  color: AppTheme.danger,
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
          ),
        ],
      ),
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
  final VoidCallback onTap;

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
                  'BAYAD NA!',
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
              child: QrImageView(
                data: payload,
                backgroundColor: Colors.white,
              ),
            )
          else
            const Text('Walang QR payload na naibalik ng server.'),
          const SizedBox(height: 8),
          if (!_paid)
            Text(
              widget.data.mode == 'sandbox'
                  ? 'Sandbox Mode: naghihintay ng bayad...'
                  : 'Ipa-scan sa suki gamit ang GCash / Maya / Bank app.',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(_paid ? 'Isara' : 'I-close'),
        ),
      ],
    );
  }
}
