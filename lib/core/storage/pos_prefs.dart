import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../features/printing/receipt_template.dart';

enum PosPrinterMode {
  none,
  pt210,
  funprint;

  static PosPrinterMode fromName(String? name) {
    return switch (name) {
      'pt210' => PosPrinterMode.pt210,
      'funprint' => PosPrinterMode.funprint,
      _ => PosPrinterMode.none,
    };
  }
}

enum FunPrintProtocolVariant {
  gb01Mx06,
  mxw01;

  static FunPrintProtocolVariant fromName(String? name) {
    return switch (name) {
      'mxw01' => FunPrintProtocolVariant.mxw01,
      _ => FunPrintProtocolVariant.gb01Mx06,
    };
  }
}

class PosPrefsData {
  const PosPrefsData({
    this.printerMode = PosPrinterMode.none,
    this.pt210Mac = '',
    this.pt210Name = '',
    this.funPrintDeviceId = '',
    this.funPrintName = '',
    this.funPrintVariant = FunPrintProtocolVariant.gb01Mx06,
    this.autoPrintOnlineOrders = false,
    this.autoPrintCounterSale = false,
    this.soundAlertEnabled = true,
    this.receiptTemplate = const ReceiptTemplate(),
  });

  final PosPrinterMode printerMode;
  final String pt210Mac;
  final String pt210Name;
  final String funPrintDeviceId;
  final String funPrintName;
  final FunPrintProtocolVariant funPrintVariant;
  final bool autoPrintOnlineOrders;
  final bool autoPrintCounterSale;
  final bool soundAlertEnabled;
  final ReceiptTemplate receiptTemplate;

  bool get hasConfiguredPrinter => switch (printerMode) {
        PosPrinterMode.pt210 => pt210Mac.isNotEmpty,
        PosPrinterMode.funprint => funPrintDeviceId.isNotEmpty,
        PosPrinterMode.none => false,
      };

  PosPrefsData copyWith({
    PosPrinterMode? printerMode,
    String? pt210Mac,
    String? pt210Name,
    String? funPrintDeviceId,
    String? funPrintName,
    FunPrintProtocolVariant? funPrintVariant,
    bool? autoPrintOnlineOrders,
    bool? autoPrintCounterSale,
    bool? soundAlertEnabled,
    ReceiptTemplate? receiptTemplate,
  }) {
    return PosPrefsData(
      printerMode: printerMode ?? this.printerMode,
      pt210Mac: pt210Mac ?? this.pt210Mac,
      pt210Name: pt210Name ?? this.pt210Name,
      funPrintDeviceId: funPrintDeviceId ?? this.funPrintDeviceId,
      funPrintName: funPrintName ?? this.funPrintName,
      funPrintVariant: funPrintVariant ?? this.funPrintVariant,
      autoPrintOnlineOrders:
          autoPrintOnlineOrders ?? this.autoPrintOnlineOrders,
      autoPrintCounterSale: autoPrintCounterSale ?? this.autoPrintCounterSale,
      soundAlertEnabled: soundAlertEnabled ?? this.soundAlertEnabled,
      receiptTemplate: receiptTemplate ?? this.receiptTemplate,
    );
  }
}

class PosPrefsStore {
  static const _kPrinterMode = 'pos_printer_mode';
  static const _kPt210Mac = 'pos_pt210_mac';
  static const _kPt210Name = 'pos_pt210_name';
  static const _kFunPrintId = 'pos_funprint_id';
  static const _kFunPrintName = 'pos_funprint_name';
  static const _kFunPrintVariant = 'pos_funprint_variant';
  static const _kAutoPrintOnline = 'pos_auto_print_online';
  static const _kAutoPrintCounter = 'pos_auto_print_counter';
  static const _kSoundAlert = 'pos_sound_alert';
  static const _kReceiptTemplate = 'pos_receipt_template_v1';

  Future<PosPrefsData> load() async {
    final prefs = await SharedPreferences.getInstance();
    ReceiptTemplate template = const ReceiptTemplate();
    final rawTpl = prefs.getString(_kReceiptTemplate);
    if (rawTpl != null && rawTpl.isNotEmpty) {
      try {
        final decoded = jsonDecode(rawTpl);
        if (decoded is Map) {
          template = ReceiptTemplate.fromJson(Map<String, dynamic>.from(decoded));
        }
      } catch (_) {
        template = const ReceiptTemplate();
      }
    }
    return PosPrefsData(
      printerMode: PosPrinterMode.fromName(prefs.getString(_kPrinterMode)),
      pt210Mac: prefs.getString(_kPt210Mac) ?? '',
      pt210Name: prefs.getString(_kPt210Name) ?? '',
      funPrintDeviceId: prefs.getString(_kFunPrintId) ?? '',
      funPrintName: prefs.getString(_kFunPrintName) ?? '',
      funPrintVariant:
          FunPrintProtocolVariant.fromName(prefs.getString(_kFunPrintVariant)),
      autoPrintOnlineOrders: prefs.getBool(_kAutoPrintOnline) ?? false,
      autoPrintCounterSale: prefs.getBool(_kAutoPrintCounter) ?? false,
      soundAlertEnabled: prefs.getBool(_kSoundAlert) ?? true,
      receiptTemplate: template,
    );
  }

  Future<void> save(PosPrefsData data) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kPrinterMode, data.printerMode.name);
    await prefs.setString(_kPt210Mac, data.pt210Mac);
    await prefs.setString(_kPt210Name, data.pt210Name);
    await prefs.setString(_kFunPrintId, data.funPrintDeviceId);
    await prefs.setString(_kFunPrintName, data.funPrintName);
    await prefs.setString(_kFunPrintVariant, data.funPrintVariant.name);
    await prefs.setBool(_kAutoPrintOnline, data.autoPrintOnlineOrders);
    await prefs.setBool(_kAutoPrintCounter, data.autoPrintCounterSale);
    await prefs.setBool(_kSoundAlert, data.soundAlertEnabled);
    await prefs.setString(
      _kReceiptTemplate,
      jsonEncode(data.receiptTemplate.toJson()),
    );
  }
}

final posPrefsStoreProvider = Provider<PosPrefsStore>((ref) => PosPrefsStore());

class PosPrefsNotifier extends AsyncNotifier<PosPrefsData> {
  @override
  Future<PosPrefsData> build() => ref.read(posPrefsStoreProvider).load();

  Future<void> updatePrefs(PosPrefsData next) async {
    state = AsyncData(next);
    await ref.read(posPrefsStoreProvider).save(next);
  }

  Future<void> patch(PosPrefsData Function(PosPrefsData current) fn) async {
    final current = state.value ?? const PosPrefsData();
    await updatePrefs(fn(current));
  }
}

final posPrefsProvider =
    AsyncNotifierProvider<PosPrefsNotifier, PosPrefsData>(PosPrefsNotifier.new);
