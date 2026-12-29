import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';

import '../../core/storage/pos_prefs.dart';
import '../auth/domain/vendor_session.dart';
import '../orders/domain/order_models.dart';
import 'escpos_pt210_driver.dart';
import 'funprint_ble_driver.dart';
import 'receipt_template.dart';

class PrinterService {
  PrinterService(this._ref);

  final Ref _ref;
  final EscPosPt210Driver _pt210 = const EscPosPt210Driver();
  final FunPrintBleDriver _funPrint = const FunPrintBleDriver();

  Future<bool> ensureBluetoothPermissions() async {
    final statuses = await [
      Permission.bluetoothConnect,
      Permission.bluetoothScan,
    ].request();
    final connectOk = statuses[Permission.bluetoothConnect]?.isGranted ?? false;
    final scanOk = statuses[Permission.bluetoothScan]?.isGranted ?? false;
    if (connectOk && scanOk) return true;
    // Older Android (<= 11) might not require BLUETOOTH_CONNECT/SCAN
    final loc = await Permission.locationWhenInUse.request();
    return loc.isGranted || connectOk;
  }

  Future<List<BluetoothInfo>> scanPt210Paired() async {
    final ok = await ensureBluetoothPermissions();
    if (!ok) {
      throw StateError('Bluetooth permission is required to scan for the PT-210.');
    }
    return _pt210.pairedDevices();
  }

  Future<void> printOrderReceipt(PosOrder order, VendorStore store) async {
    final prefs = await _ref.read(posPrefsProvider.future);
    if (!prefs.hasConfiguredPrinter) {
      throw StateError('Set up a thermal printer in Printer Settings first.');
    }
    final ok = await ensureBluetoothPermissions();
    if (!ok) {
      throw StateError('Bluetooth permission is required to print.');
    }

    switch (prefs.printerMode) {
      case PosPrinterMode.pt210:
        await _pt210.printOrderReceipt(
          order,
          store,
          prefs.receiptTemplate,
          macAddress: prefs.pt210Mac,
        );
      case PosPrinterMode.funprint:
        await _funPrint.printOrderReceipt(
          order,
          store,
          prefs.receiptTemplate,
          deviceId: prefs.funPrintDeviceId,
          variant: prefs.funPrintVariant,
        );
      case PosPrinterMode.none:
        throw StateError('No printer selected.');
    }
  }

  Future<void> printTestReceipt(VendorStore store) {
    return printOrderReceipt(buildSampleReceiptOrder(), store);
  }

  Future<void> printWifiVoucherSlip({
    required String code,
    required int minutes,
    required String orderNumber,
    required VendorStore store,
    DateTime? expiresAt,
  }) async {
    final prefs = await _ref.read(posPrefsProvider.future);
    if (!prefs.hasConfiguredPrinter) {
      throw StateError('Set up a thermal printer in Printer Settings first.');
    }
    final ok = await ensureBluetoothPermissions();
    if (!ok) {
      throw StateError('Bluetooth permission is required to print.');
    }

    switch (prefs.printerMode) {
      case PosPrinterMode.pt210:
        await _pt210.printWifiVoucherSlip(
          code: code,
          minutes: minutes,
          orderNumber: orderNumber,
          store: store,
          template: prefs.receiptTemplate,
          macAddress: prefs.pt210Mac,
          expiresAt: expiresAt,
        );
      case PosPrinterMode.funprint:
        await _funPrint.printWifiVoucherSlip(
          code: code,
          minutes: minutes,
          orderNumber: orderNumber,
          store: store,
          template: prefs.receiptTemplate,
          deviceId: prefs.funPrintDeviceId,
          variant: prefs.funPrintVariant,
          expiresAt: expiresAt,
        );
      case PosPrinterMode.none:
        throw StateError('No printer selected.');
    }
  }
}

final printerServiceProvider = Provider<PrinterService>((ref) {
  return PrinterService(ref);
});
