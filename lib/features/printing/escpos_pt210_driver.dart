import 'package:esc_pos_utils_plus/esc_pos_utils_plus.dart';
import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';

import '../auth/domain/vendor_session.dart';
import '../orders/domain/order_models.dart';
import 'receipt_template.dart';

class EscPosPt210Driver {
  const EscPosPt210Driver();

  static Future<List<int>> buildReceiptBytes(
    PosOrder order,
    VendorStore store,
    ReceiptTemplate template,
  ) async {
    final profile = await CapabilityProfile.load();
    final gen = Generator(PaperSize.mm58, profile);
    final receipt = buildAcknowledgementReceipt(
      order,
      store,
      template,
      asciiOnly: true,
    );

    final bytes = <int>[];
    bytes.addAll(gen.reset());

    for (final line in receipt.lines) {
      bytes.addAll(
        gen.text(
          line.text,
          styles: PosStyles(
            align: line.centered ? PosAlign.center : PosAlign.left,
            bold: line.bold,
            height: line.large ? PosTextSize.size2 : PosTextSize.size1,
            width: PosTextSize.size1,
          ),
        ),
      );
    }

    bytes.addAll(gen.feed(receipt.feedLines));
    return bytes;
  }

  Future<List<BluetoothInfo>> pairedDevices() {
    return PrintBluetoothThermal.pairedBluetooths;
  }

  Future<bool> printOrderReceipt(
    PosOrder order,
    VendorStore store,
    ReceiptTemplate template, {
    required String macAddress,
  }) async {
    if (macAddress.isEmpty) {
      throw StateError('Pumili muna ng PT-210 Bluetooth printer sa Settings.');
    }
    var connected = await PrintBluetoothThermal.connect(
      macPrinterAddress: macAddress,
    );
    if (!connected) {
      connected = await PrintBluetoothThermal.connectionStatus;
    }
    if (!connected) {
      throw StateError('Hindi maka-connect sa PT-210 ($macAddress).');
    }
    final bytes = await buildReceiptBytes(order, store, template);
    final ok = await PrintBluetoothThermal.writeBytes(bytes);
    if (!ok) {
      throw StateError('Nabigo ang pag-print sa PT-210.');
    }
    return true;
  }
}
