import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/network/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/json_parsers.dart';
import '../../auth/presentation/auth_controller.dart';
import '../data/store_settings_repository.dart';
import '../domain/store_settings_models.dart';

class StoreSettingsScreen extends ConsumerStatefulWidget {
  const StoreSettingsScreen({super.key});

  @override
  ConsumerState<StoreSettingsScreen> createState() =>
      _StoreSettingsScreenState();
}

class _StoreSettingsScreenState extends ConsumerState<StoreSettingsScreen> {
  bool _hydrated = false;
  bool _saving = false;

  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _deliveryFeeCtrl = TextEditingController();
  final _minDeliveryCtrl = TextEditingController();
  final _freeWifiCtrl = TextEditingController();
  final _ptsRateCtrl = TextEditingController();
  final _cashoutNameCtrl = TextEditingController();
  final _cashoutNumCtrl = TextEditingController();
  final _cashoutEmailCtrl = TextEditingController();

  bool _isOpen = true;
  bool _allowPickup = true;
  bool _allowDelivery = false;
  bool _acceptsCash = true;
  bool _acceptsOnline = true;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _addressCtrl.dispose();
    _deliveryFeeCtrl.dispose();
    _minDeliveryCtrl.dispose();
    _freeWifiCtrl.dispose();
    _ptsRateCtrl.dispose();
    _cashoutNameCtrl.dispose();
    _cashoutNumCtrl.dispose();
    _cashoutEmailCtrl.dispose();
    super.dispose();
  }

  void _hydrate(StoreDetail d) {
    if (_hydrated) return;
    _hydrated = true;
    _nameCtrl.text = d.storeName;
    _phoneCtrl.text = d.contactPhone;
    _addressCtrl.text = d.address;
    _deliveryFeeCtrl.text = d.deliveryFee.toStringAsFixed(2);
    _minDeliveryCtrl.text = d.minDeliveryAmount.toStringAsFixed(2);
    _freeWifiCtrl.text = d.freeWifiMinutesPerOrder.toString();
    _ptsRateCtrl.text = d.pointsToWifiRate.toString();
    _cashoutNameCtrl.text = d.cashoutAccountName;
    _cashoutNumCtrl.text = d.cashoutGcashNumber;
    _cashoutEmailCtrl.text = d.cashoutEmail;
    _isOpen = d.isOpen;
    _allowPickup = d.allowPickup;
    _allowDelivery = d.allowDelivery;
    _acceptsCash = d.acceptsCash;
    _acceptsOnline = d.acceptsOnlinePayment;
  }

  void _toast(String msg, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: error ? AppTheme.danger : AppTheme.primaryDark,
      ),
    );
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await ref.read(storeSettingsRepositoryProvider).updateStore({
        'store_name': _nameCtrl.text.trim(),
        'contact_phone': _phoneCtrl.text.trim(),
        'address': _addressCtrl.text.trim(),
        'is_open': _isOpen ? 1 : 0,
        'allow_pickup': _allowPickup ? 1 : 0,
        'allow_delivery': _allowDelivery ? 1 : 0,
        'delivery_fee': parseDouble(_deliveryFeeCtrl.text),
        'min_delivery_amount': parseDouble(_minDeliveryCtrl.text),
        'accepts_cash': _acceptsCash ? 1 : 0,
        'accepts_online_payment': _acceptsOnline ? 1 : 0,
        'free_wifi_minutes_per_order': parseInt(_freeWifiCtrl.text),
        'points_to_wifi_rate': parseDouble(_ptsRateCtrl.text),
        'cashout_account_name': _cashoutNameCtrl.text.trim(),
        'cashout_gcash_number': _cashoutNumCtrl.text.trim(),
        'cashout_email': _cashoutEmailCtrl.text.trim(),
      });
      ref.invalidate(storeDetailProvider);
      await ref.read(authControllerProvider.notifier).restoreSession();
      _toast('Na-save ang Store Settings!');
    } catch (e) {
      _toast(extractApiError(e), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _showFullScreenQr(StoreDetail d) {
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog.fullscreen(
        backgroundColor: Colors.white,
        child: SafeArea(
          child: Column(
            children: [
              Align(
                alignment: Alignment.centerRight,
                child: IconButton(
                  onPressed: () => Navigator.pop(ctx),
                  icon: const Icon(Icons.close, size: 28),
                ),
              ),
              Expanded(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          d.storeName,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.slateDark,
                          ),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'I-scan para mag-order online!',
                          style: TextStyle(
                            fontSize: 15,
                            color: Color(0xFF475569),
                          ),
                        ),
                        const SizedBox(height: 22),
                        QrImageView(
                          data: d.storeUrl,
                          size: 260,
                          backgroundColor: Colors.white,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          d.storeUrl,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.primaryDark,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(storeDetailProvider);
    final isOwnerAdmin =
        ref.watch(authControllerProvider).session?.user.posRole == 'admin';

    return Scaffold(
      appBar: AppBar(title: const Text('Store & QR Tarpaulin')),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text(extractApiError(e))),
        data: (d) {
          _hydrate(d);
          return SingleChildScrollView(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // QR Code Tarpaulin Card
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        Text(
                          d.storeName,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: (d.effectiveIsOpen
                                    ? AppTheme.primary
                                    : AppTheme.danger)
                                .withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            d.effectiveIsOpen ? 'BUKAS NGAYON' : 'SARADO',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: d.effectiveIsOpen
                                  ? AppTheme.primary
                                  : AppTheme.danger,
                            ),
                          ),
                        ),
                        if (d.storeUrl.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          GestureDetector(
                            onTap: () => _showFullScreenQr(d),
                            child: QrImageView(
                              data: d.storeUrl,
                              size: 180,
                              backgroundColor: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            d.storeUrl,
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.primaryDark,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            alignment: WrapAlignment.center,
                            children: [
                              OutlinedButton.icon(
                                onPressed: () => _showFullScreenQr(d),
                                icon: const Icon(Icons.fullscreen, size: 18),
                                label: const Text('Full QR'),
                              ),
                              OutlinedButton.icon(
                                onPressed: () {
                                  Clipboard.setData(
                                    ClipboardData(text: d.storeUrl),
                                  );
                                  _toast('Nakopya ang store link!');
                                },
                                icon: const Icon(Icons.copy, size: 17),
                                label: const Text('Copy Link'),
                              ),
                              FilledButton.icon(
                                onPressed: () => launchUrl(
                                  Uri.parse(d.storeUrl),
                                  mode: LaunchMode.externalApplication,
                                ),
                                style: FilledButton.styleFrom(
                                  minimumSize: const Size(0, 42),
                                ),
                                icon: const Icon(Icons.open_in_new, size: 17),
                                label: const Text('Open Store'),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                if (!isOwnerAdmin)
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(14),
                      child: Text(
                        'Sa may-ari (Admin) lang ang pag-edit ng Store Settings.',
                        style: TextStyle(color: Color(0xFF64748B)),
                      ),
                    ),
                  )
                else ...[
                  const Text(
                    'Store Settings',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 8),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: const Text('Bukas ang Tindahan'),
                            subtitle: const Text(
                              'I-OFF kung sarado muna ang online orders.',
                            ),
                            value: _isOpen,
                            onChanged: (v) => setState(() => _isOpen = v),
                          ),
                          const Divider(height: 1),
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: const Text('Allow Pickup'),
                            value: _allowPickup,
                            onChanged: (v) => setState(() => _allowPickup = v),
                          ),
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: const Text('Allow Delivery'),
                            value: _allowDelivery,
                            onChanged: (v) => setState(() => _allowDelivery = v),
                          ),
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: const Text('Accepts Cash'),
                            value: _acceptsCash,
                            onChanged: (v) => setState(() => _acceptsCash = v),
                          ),
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: const Text('Accepts Online Payment'),
                            value: _acceptsOnline,
                            onChanged: (v) => setState(() => _acceptsOnline = v),
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            controller: _nameCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Store Name',
                            ),
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            controller: _phoneCtrl,
                            keyboardType: TextInputType.phone,
                            decoration: const InputDecoration(
                              labelText: 'Contact Phone',
                            ),
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            controller: _addressCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Address',
                            ),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _deliveryFeeCtrl,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                                  decoration: const InputDecoration(
                                    labelText: 'Delivery Fee (₱)',
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: TextField(
                                  controller: _minDeliveryCtrl,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                                  decoration: const InputDecoration(
                                    labelText: 'Min Delivery (₱)',
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _freeWifiCtrl,
                                  keyboardType: TextInputType.number,
                                  decoration: const InputDecoration(
                                    labelText: 'Free Wi-Fi (min/order)',
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: TextField(
                                  controller: _ptsRateCtrl,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                                  decoration: const InputDecoration(
                                    labelText: 'Points→Wi-Fi Rate',
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          const Text(
                            'Default GCash Cash Out Account',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 8),
                          TextField(
                            controller: _cashoutNameCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Account Name',
                            ),
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            controller: _cashoutNumCtrl,
                            keyboardType: TextInputType.phone,
                            decoration: const InputDecoration(
                              labelText: 'GCash Number',
                            ),
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            controller: _cashoutEmailCtrl,
                            keyboardType: TextInputType.emailAddress,
                            decoration: const InputDecoration(
                              labelText: 'Cash Out Email',
                            ),
                          ),
                          const SizedBox(height: 16),
                          FilledButton(
                            onPressed: _saving ? null : _save,
                            child: Text(
                              _saving ? 'Sine-save...' : 'Save Store Settings',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 24),
              ],
            ),
          );
        },
      ),
    );
  }
}
