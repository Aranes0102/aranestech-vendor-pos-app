import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/network/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/json_parsers.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../printing/printer_service.dart';
import '../data/orders_repository.dart';
import '../domain/order_models.dart';
import 'orders_controller.dart';

Future<PosOrder?> showWifiVoucherDialog(
  BuildContext context,
  WidgetRef ref,
  PosOrder order,
) {
  return showDialog<PosOrder>(
    context: context,
    builder: (ctx) => _WifiVoucherDialog(order: order),
  );
}

class _WifiVoucherDialog extends ConsumerStatefulWidget {
  const _WifiVoucherDialog({required this.order});

  final PosOrder order;

  @override
  ConsumerState<_WifiVoucherDialog> createState() => _WifiVoucherDialogState();
}

class _WifiVoucherDialogState extends ConsumerState<_WifiVoucherDialog> {
  final _minCtrl = TextEditingController(text: '60');
  bool _busy = false;
  bool _printing = false;
  String? _error;

  late String? _code = widget.order.wifiVoucherCode;
  late int? _minutes = widget.order.wifiVoucherMinutes;
  late DateTime? _expiresAt = widget.order.wifiVoucherExpiresAt;
  late PosOrder _latestOrder = widget.order;

  @override
  void dispose() {
    _minCtrl.dispose();
    super.dispose();
  }

  bool get _hasVoucher => (_code ?? '').trim().isNotEmpty;

  Future<void> _printSlip() async {
    final store = ref.read(authControllerProvider).session?.vendor;
    if (store == null || !_hasVoucher) return;
    setState(() {
      _printing = true;
      _error = null;
    });
    try {
      await ref.read(printerServiceProvider).printWifiVoucherSlip(
            code: _code!,
            minutes: _minutes ?? 60,
            orderNumber: _latestOrder.orderNumber,
            store: store,
            expiresAt: _expiresAt,
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Wi-Fi voucher slip sent to printer!'),
            backgroundColor: AppTheme.primaryDark,
          ),
        );
      }
    } catch (e) {
      if (mounted) setState(() => _error = extractApiError(e));
    } finally {
      if (mounted) setState(() => _printing = false);
    }
  }

  Future<void> _generate({required bool autoPrint}) async {
    final mins = parseInt(_minCtrl.text, fallback: 0);
    if (mins < 1 || mins > 180) {
      setState(() => _error = 'Enter minutes between 1 and 180.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final res = await ref
          .read(ordersRepositoryProvider)
          .generateWifiVoucher(_latestOrder.id, minutes: mins);
      _code = res.code;
      _minutes = res.minutes;
      _expiresAt = res.expiresAt;
      if (res.order != null) {
        _latestOrder = res.order!;
      } else {
        _latestOrder = _latestOrder.copyWith(
          wifiVoucherCode: res.code,
          wifiVoucherMinutes: res.minutes,
          wifiVoucherExpiresAt: res.expiresAt,
        );
      }
      ref.invalidate(ordersControllerProvider);
      if (mounted) setState(() => _busy = false);
      if (autoPrint && mounted) {
        await _printSlip();
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = extractApiError(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Row(
        children: [
          const Icon(Icons.wifi, color: AppTheme.primary),
          const SizedBox(width: 8),
          Expanded(child: Text('Wi-Fi Voucher · ${_latestOrder.orderNumber}')),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_hasVoucher) ...[
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFECFDF5),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: AppTheme.primary.withValues(alpha: 0.35),
                  ),
                ),
                child: Column(
                  children: [
                    const Text(
                      'SINGLE-USE WIFI CODE',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF475569),
                      ),
                    ),
                    const SizedBox(height: 4),
                    SelectableText(
                      _code!,
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 26,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.5,
                        color: AppTheme.primaryDark,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${_minutes ?? 60} mins'
                      '${_expiresAt != null ? ' · Exp: ${formatDateTimePh(_expiresAt)}' : ''}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFF334155),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                'Printed separately from the Acknowledgement Receipt. Redeem on the Wi-Fi portal or Suki Dashboard to add time directly.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: _code!));
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Wi-Fi voucher code copied!')),
                  );
                },
                icon: const Icon(Icons.copy, size: 16),
                label: const Text('Copy Code'),
              ),
            ] else ...[
              const Text(
                'Generate 1 single-use Wi-Fi time voucher for this order. It prints on a separate slip (max 180 mins).',
                style: TextStyle(fontSize: 12.5, color: Color(0xFF475569)),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                children: [
                  for (final m in const [30, 60, 120])
                    ChoiceChip(
                      label: Text('$m min'),
                      selected: _minCtrl.text.trim() == '$m',
                      onSelected: (_) => setState(() => _minCtrl.text = '$m'),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _minCtrl,
                keyboardType: TextInputType.number,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  labelText: 'Custom Minutes (1–180)',
                ),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(
                _error!,
                style: const TextStyle(
                  color: AppTheme.danger,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, _latestOrder),
          child: const Text('Close'),
        ),
        if (_hasVoucher)
          FilledButton.icon(
            onPressed: _printing ? null : _printSlip,
            icon: const Icon(Icons.print, size: 17),
            label: Text(_printing ? 'Printing...' : 'Reprint Wi-Fi Slip'),
          )
        else ...[
          OutlinedButton(
            onPressed: _busy ? null : () => _generate(autoPrint: false),
            child: const Text('Generate Only'),
          ),
          FilledButton.icon(
            onPressed: _busy ? null : () => _generate(autoPrint: true),
            icon: const Icon(Icons.print, size: 17),
            label: Text(_busy ? 'Generating...' : 'Generate & Print'),
          ),
        ],
      ],
    );
  }
}
