import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';
import 'package:universal_ble/universal_ble.dart';

import '../../core/storage/pos_prefs.dart';
import '../../core/theme/app_theme.dart';
import '../auth/presentation/auth_controller.dart';
import 'printer_service.dart';
import 'receipt_template.dart';

class PrinterSettingsScreen extends ConsumerStatefulWidget {
  const PrinterSettingsScreen({super.key});

  @override
  ConsumerState<PrinterSettingsScreen> createState() =>
      _PrinterSettingsScreenState();
}

class _PrinterSettingsScreenState extends ConsumerState<PrinterSettingsScreen> {
  final _headerCtrl = TextEditingController();
  final _storeNameCtrl = TextEditingController();
  final _subtitleCtrl = TextEditingController();
  final _footerCtrl = TextEditingController();

  bool _initializedFields = false;
  bool _scanningPt210 = false;
  bool _scanningBle = false;
  bool _printingTest = false;
  List<BluetoothInfo> _pairedPt210 = const [];
  final Map<String, BleDevice> _bleDevices = {};
  StreamSubscription<BleDevice>? _bleSub;

  @override
  void dispose() {
    _bleSub?.cancel();
    UniversalBle.stopScan().catchError((_) {});
    _headerCtrl.dispose();
    _storeNameCtrl.dispose();
    _subtitleCtrl.dispose();
    _footerCtrl.dispose();
    super.dispose();
  }

  void _syncFields(ReceiptTemplate t) {
    if (_initializedFields) return;
    _initializedFields = true;
    _headerCtrl.text = t.headerTitle;
    _storeNameCtrl.text = t.storeNameOverride;
    _subtitleCtrl.text = t.storeSubtitle;
    _footerCtrl.text = t.footerText;
  }

  void _showMsg(String msg, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: isError ? AppTheme.danger : AppTheme.primaryDark,
      ),
    );
  }

  Future<void> _scanPt210() async {
    setState(() => _scanningPt210 = true);
    try {
      final list = await ref.read(printerServiceProvider).scanPt210Paired();
      setState(() => _pairedPt210 = list);
      if (list.isEmpty) {
        _showMsg(
          'Walang paired Bluetooth printer. I-pair muna ang PT-210 sa Phone Settings.',
        );
      }
    } catch (err) {
      _showMsg(err.toString(), isError: true);
    } finally {
      if (mounted) setState(() => _scanningPt210 = false);
    }
  }

  Future<void> _scanFunPrint() async {
    final ok =
        await ref.read(printerServiceProvider).ensureBluetoothPermissions();
    if (!ok) {
      _showMsg('Kailangan ng Bluetooth permission.', isError: true);
      return;
    }
    setState(() {
      _scanningBle = true;
      _bleDevices.clear();
    });
    await _bleSub?.cancel();
    _bleSub = UniversalBle.scanStream.listen((device) {
      if (mounted && (device.name ?? '').isNotEmpty) {
        setState(() => _bleDevices[device.deviceId] = device);
      }
    });
    try {
      await UniversalBle.startScan();
      await Future<void>.delayed(const Duration(seconds: 7));
    } catch (err) {
      _showMsg('BLE scan error: $err', isError: true);
    } finally {
      await UniversalBle.stopScan().catchError((_) {});
      if (mounted) setState(() => _scanningBle = false);
    }
  }

  Future<void> _saveTemplate() async {
    final current =
        ref.read(posPrefsProvider).value ?? const PosPrefsData();
    final updatedTpl = current.receiptTemplate.copyWith(
      headerTitle: _headerCtrl.text.trim().isEmpty
          ? ReceiptTemplate.defaultHeaderTitle
          : _headerCtrl.text.trim(),
      storeNameOverride: _storeNameCtrl.text.trim(),
      storeSubtitle: _subtitleCtrl.text.trim(),
      footerText: _footerCtrl.text.trim(),
    );
    await ref
        .read(posPrefsProvider.notifier)
        .updatePrefs(current.copyWith(receiptTemplate: updatedTpl));
    _showMsg('Na-save ang Acknowledgement Receipt template.');
  }

  Future<void> _testPrint() async {
    final store = ref.read(authControllerProvider).session?.vendor;
    if (store == null) return;
    setState(() => _printingTest = true);
    try {
      await _saveTemplate();
      await ref.read(printerServiceProvider).printTestReceipt(store);
      _showMsg('Napadala ang Test Acknowledgement Receipt!');
    } catch (err) {
      _showMsg(err.toString(), isError: true);
    } finally {
      if (mounted) setState(() => _printingTest = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final prefsAsync = ref.watch(posPrefsProvider);
    final session = ref.watch(authControllerProvider).session;

    return Scaffold(
      appBar: AppBar(title: const Text('Printers & POS Settings')),
      body: prefsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error: $e')),
        data: (prefs) {
          _syncFields(prefs.receiptTemplate);
          final previewData = session == null
              ? null
              : buildAcknowledgementReceipt(
                  buildSampleReceiptOrder(),
                  session.vendor,
                  prefs.receiptTemplate.copyWith(
                    headerTitle: _headerCtrl.text.trim().isEmpty
                        ? ReceiptTemplate.defaultHeaderTitle
                        : _headerCtrl.text.trim(),
                    storeNameOverride: _storeNameCtrl.text.trim(),
                    storeSubtitle: _subtitleCtrl.text.trim(),
                    footerText: _footerCtrl.text.trim(),
                  ),
                  asciiOnly: true,
                );

          return SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (session != null) ...[
                  Card(
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: AppTheme.primary.withValues(alpha: 0.14),
                        child: const Icon(Icons.person, color: AppTheme.primary),
                      ),
                      title: Text(
                        session.user.fullName.isEmpty
                            ? session.user.email
                            : session.user.fullName,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        '${session.vendor.storeName} • ${session.user.roleLabel}',
                      ),
                      trailing: TextButton(
                        onPressed: () async {
                          final ok = await showDialog<bool>(
                            context: context,
                            builder: (ctx) => AlertDialog(
                              title: const Text('Mag-Sign Out?'),
                              content: const Text(
                                'Kailangan mong mag-login ulit sa susunod na gamit.',
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.pop(ctx, false),
                                  child: const Text('Hindi'),
                                ),
                                FilledButton(
                                  onPressed: () => Navigator.pop(ctx, true),
                                  child: const Text('Sign Out'),
                                ),
                              ],
                            ),
                          );
                          if (ok == true) {
                            await ref
                                .read(authControllerProvider.notifier)
                                .signOut();
                          }
                        },
                        child: const Text(
                          'Sign Out',
                          style: TextStyle(color: AppTheme.danger),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],

                // Automation toggles
                const Text(
                  'Automation & Alerts',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                Card(
                  child: Column(
                    children: [
                      SwitchListTile(
                        title: const Text('Auto-Print Online Orders'),
                        subtitle: const Text(
                          'Kusang mag-print ng resibo pag may bagong online order.',
                        ),
                        value: prefs.autoPrintOnlineOrders,
                        onChanged: (v) => ref
                            .read(posPrefsProvider.notifier)
                            .patch((c) => c.copyWith(autoPrintOnlineOrders: v)),
                      ),
                      const Divider(height: 1),
                      SwitchListTile(
                        title: const Text('Auto-Print Counter Sale'),
                        subtitle: const Text(
                          'Kusang mag-print pagkatapos ng Bagong Order sa counter.',
                        ),
                        value: prefs.autoPrintCounterSale,
                        onChanged: (v) => ref
                            .read(posPrefsProvider.notifier)
                            .patch((c) => c.copyWith(autoPrintCounterSale: v)),
                      ),
                      const Divider(height: 1),
                      SwitchListTile(
                        title: const Text('Order Sound & Vibration Alert'),
                        subtitle: const Text(
                          'Tumunog at mag-vibrate pag may dumating na bagong order.',
                        ),
                        value: prefs.soundAlertEnabled,
                        onChanged: (v) => ref
                            .read(posPrefsProvider.notifier)
                            .patch((c) => c.copyWith(soundAlertEnabled: v)),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),

                // Thermal Printer selection
                const Text(
                  'Thermal Printer (58mm)',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SegmentedButton<PosPrinterMode>(
                          segments: const [
                            ButtonSegment(
                              value: PosPrinterMode.none,
                              label: Text('None'),
                            ),
                            ButtonSegment(
                              value: PosPrinterMode.pt210,
                              label: Text('PT-210'),
                            ),
                            ButtonSegment(
                              value: PosPrinterMode.funprint,
                              label: Text('Fun Print'),
                            ),
                          ],
                          selected: {prefs.printerMode},
                          onSelectionChanged: (s) {
                            ref
                                .read(posPrefsProvider.notifier)
                                .patch((c) => c.copyWith(printerMode: s.first));
                          },
                        ),
                        const SizedBox(height: 12),
                        if (prefs.printerMode == PosPrinterMode.pt210) ...[
                          Text(
                            prefs.pt210Mac.isEmpty
                                ? 'Walang napiling PT-210.'
                                : 'Saved: ${prefs.pt210Name} (${prefs.pt210Mac})',
                            style: const TextStyle(fontSize: 13),
                          ),
                          const SizedBox(height: 8),
                          OutlinedButton.icon(
                            onPressed: _scanningPt210 ? null : _scanPt210,
                            icon: const Icon(Icons.bluetooth_searching),
                            label: Text(
                              _scanningPt210
                                  ? 'Nag-sscan...'
                                  : 'Hanapin ang Paired PT-210',
                            ),
                          ),
                          for (final d in _pairedPt210)
                            ListTile(
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              leading: const Icon(Icons.print),
                              title: Text(d.name),
                              subtitle: Text(d.macAdress),
                              trailing: prefs.pt210Mac == d.macAdress
                                  ? const Icon(
                                      Icons.check_circle,
                                      color: AppTheme.primary,
                                    )
                                  : null,
                              onTap: () {
                                ref.read(posPrefsProvider.notifier).patch(
                                      (c) => c.copyWith(
                                        printerMode: PosPrinterMode.pt210,
                                        pt210Mac: d.macAdress,
                                        pt210Name: d.name,
                                      ),
                                    );
                                _showMsg('Napili: ${d.name}');
                              },
                            ),
                        ] else if (prefs.printerMode ==
                            PosPrinterMode.funprint) ...[
                          Text(
                            prefs.funPrintDeviceId.isEmpty
                                ? 'Walang napiling Fun Print BLE.'
                                : 'Saved: ${prefs.funPrintName}',
                            style: const TextStyle(fontSize: 13),
                          ),
                          const SizedBox(height: 8),
                          DropdownButtonFormField<FunPrintProtocolVariant>(
                            initialValue: prefs.funPrintVariant,
                            decoration: const InputDecoration(
                              labelText: 'Fun Print Protocol',
                            ),
                            items: const [
                              DropdownMenuItem(
                                value: FunPrintProtocolVariant.gb01Mx06,
                                child: Text('GB01 / MX06 (Default)'),
                              ),
                              DropdownMenuItem(
                                value: FunPrintProtocolVariant.mxw01,
                                child: Text('MXW01 (Newer models)'),
                              ),
                            ],
                            onChanged: (v) {
                              if (v != null) {
                                ref.read(posPrefsProvider.notifier).patch(
                                      (c) => c.copyWith(funPrintVariant: v),
                                    );
                              }
                            },
                          ),
                          const SizedBox(height: 8),
                          OutlinedButton.icon(
                            onPressed: _scanningBle ? null : _scanFunPrint,
                            icon: const Icon(Icons.bluetooth_searching),
                            label: Text(
                              _scanningBle
                                  ? 'Nag-sscan ng BLE...'
                                  : 'Scan Fun Print BLE',
                            ),
                          ),
                          for (final d in _bleDevices.values)
                            ListTile(
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              leading: const Icon(Icons.print_outlined),
                              title: Text(d.name ?? 'BLE Device'),
                              subtitle: Text(d.deviceId),
                              trailing: prefs.funPrintDeviceId == d.deviceId
                                  ? const Icon(
                                      Icons.check_circle,
                                      color: AppTheme.primary,
                                    )
                                  : null,
                              onTap: () {
                                ref.read(posPrefsProvider.notifier).patch(
                                      (c) => c.copyWith(
                                        printerMode: PosPrinterMode.funprint,
                                        funPrintDeviceId: d.deviceId,
                                        funPrintName: d.name ?? 'Fun Print',
                                      ),
                                    );
                                _showMsg('Napili: ${d.name ?? d.deviceId}');
                              },
                            ),
                        ] else
                          const Text(
                            'Piliin ang PT-210 o Fun Print para makapag-print ng Acknowledgement Receipt.',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: Color(0xFF64748B),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 18),

                // Receipt Template Editor
                const Text(
                  'Acknowledgement Receipt Template',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        TextField(
                          controller: _headerCtrl,
                          onChanged: (_) => setState(() {}),
                          decoration: const InputDecoration(
                            labelText: 'Receipt Header Title',
                            hintText: 'ACKNOWLEDGEMENT RECEIPT',
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: _storeNameCtrl,
                          onChanged: (_) => setState(() {}),
                          decoration: InputDecoration(
                            labelText: 'Store Name (optional override)',
                            hintText: session?.vendor.storeName ?? 'Store Name',
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: _subtitleCtrl,
                          onChanged: (_) => setState(() {}),
                          decoration: const InputDecoration(
                            labelText: 'Address / Contact # (optional)',
                            hintText: 'Iriga City • 0917-xxx-xxxx',
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: _footerCtrl,
                          onChanged: (_) => setState(() {}),
                          maxLines: 3,
                          decoration: const InputDecoration(
                            labelText: 'Footer Message',
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Bottom Paper Feed',
                              style: TextStyle(fontWeight: FontWeight.w600),
                            ),
                            Text(
                              '${prefs.receiptTemplate.safeFeedLines} lines',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                color: AppTheme.primary,
                              ),
                            ),
                          ],
                        ),
                        Slider(
                          min: ReceiptTemplate.minFeedLines.toDouble(),
                          max: ReceiptTemplate.maxFeedLines.toDouble(),
                          divisions: ReceiptTemplate.maxFeedLines -
                              ReceiptTemplate.minFeedLines,
                          value: prefs.receiptTemplate.safeFeedLines.toDouble(),
                          onChanged: (v) {
                            ref.read(posPrefsProvider.notifier).patch(
                                  (c) => c.copyWith(
                                    receiptTemplate: c.receiptTemplate
                                        .copyWith(feedLines: v.round()),
                                  ),
                                );
                          },
                        ),
                        const SizedBox(height: 8),
                        if (previewData != null) ...[
                          const Text(
                            'Live Preview (58mm)',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF475569),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFFFDF7),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: const Color(0xFFCBD5E1),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                for (final line in previewData.lines)
                                  Text(
                                    line.text,
                                    textAlign: line.centered
                                        ? TextAlign.center
                                        : TextAlign.left,
                                    style: TextStyle(
                                      fontFamily: 'monospace',
                                      fontSize: line.large ? 14 : 11,
                                      fontWeight: line.bold
                                          ? FontWeight.w800
                                          : FontWeight.w500,
                                      color: Colors.black87,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                        ],
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: _saveTemplate,
                                icon: const Icon(Icons.save_outlined),
                                label: const Text('Save Template'),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: FilledButton.icon(
                                onPressed: _printingTest ? null : _testPrint,
                                icon: const Icon(Icons.print),
                                label: Text(
                                  _printingTest ? 'Printing...' : 'Test Print',
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 24),
              ],
            ),
          );
        },
      ),
    );
  }
}
