import '../../core/utils/json_parsers.dart';
import '../auth/domain/vendor_session.dart';
import '../orders/domain/order_models.dart';

class ReceiptTemplate {
  const ReceiptTemplate({
    this.headerTitle = defaultHeaderTitle,
    this.storeNameOverride = '',
    this.storeSubtitle = '',
    this.footerText = defaultFooterText,
    this.feedLines = defaultFeedLines,
  });

  static const String defaultHeaderTitle = 'ACKNOWLEDGEMENT RECEIPT';
  static const String defaultFooterText =
      'Salamat sa pagbili!\n(Not an Official Receipt)';
  static const int defaultFeedLines = 4;
  static const int minFeedLines = 2;
  static const int maxFeedLines = 8;

  final String headerTitle;
  final String storeNameOverride;
  final String storeSubtitle;
  final String footerText;
  final int feedLines;

  int get safeFeedLines => feedLines.clamp(minFeedLines, maxFeedLines);

  int get funPrintFeedDots => (safeFeedLines * 28).clamp(56, 224);

  String get safeHeaderTitle {
    final t = headerTitle.trim();
    return t.isEmpty ? defaultHeaderTitle : t;
  }

  String resolveStoreName(VendorStore store) {
    final custom = storeNameOverride.trim();
    if (custom.isNotEmpty) return custom;
    final storeName = store.storeName.trim();
    return storeName.isEmpty ? 'AranesTech Store' : storeName;
  }

  ReceiptTemplate copyWith({
    String? headerTitle,
    String? storeNameOverride,
    String? storeSubtitle,
    String? footerText,
    int? feedLines,
  }) {
    return ReceiptTemplate(
      headerTitle: headerTitle ?? this.headerTitle,
      storeNameOverride: storeNameOverride ?? this.storeNameOverride,
      storeSubtitle: storeSubtitle ?? this.storeSubtitle,
      footerText: footerText ?? this.footerText,
      feedLines: (feedLines ?? this.feedLines).clamp(minFeedLines, maxFeedLines),
    );
  }

  factory ReceiptTemplate.fromJson(Map<String, dynamic> json) {
    return ReceiptTemplate(
      headerTitle: (json['headerTitle'] ?? defaultHeaderTitle).toString(),
      storeNameOverride: (json['storeNameOverride'] ?? '').toString(),
      storeSubtitle: (json['storeSubtitle'] ?? '').toString(),
      footerText: (json['footerText'] ?? defaultFooterText).toString(),
      feedLines: parseInt(json['feedLines'], fallback: defaultFeedLines)
          .clamp(minFeedLines, maxFeedLines),
    );
  }

  Map<String, dynamic> toJson() => {
        'headerTitle': headerTitle,
        'storeNameOverride': storeNameOverride,
        'storeSubtitle': storeSubtitle,
        'footerText': footerText,
        'feedLines': safeFeedLines,
      };
}

class ReceiptLine {
  const ReceiptLine(
    this.text, {
    this.bold = false,
    this.centered = false,
    this.large = false,
  });

  final String text;
  final bool bold;
  final bool centered;
  final bool large;
}

class ReceiptRenderData {
  const ReceiptRenderData({
    required this.storeName,
    required this.headerTitle,
    required this.lines,
    required this.feedLines,
  });

  final String storeName;
  final String headerTitle;
  final List<ReceiptLine> lines;
  final int feedLines;

  String toPlainText() => lines.map((l) => l.text).join('\n');
}

const int _cols58mm = 32;
const String _divider58mm = '--------------------------------';

String _formatRow(String left, String right, {int width = _cols58mm}) {
  final r = right.trim();
  final maxLeft = (width - r.length - 1).clamp(6, width);
  if (left.length <= maxLeft) {
    final spaces = width - left.length - r.length;
    return '$left${' ' * (spaces > 0 ? spaces : 1)}$r';
  }
  return '${left.substring(0, maxLeft - 1)}. $r';
}

List<String> _wrapText(String text, int width) {
  final out = <String>[];
  for (final rawLine in text.split('\n')) {
    final line = rawLine.trim();
    if (line.isEmpty) continue;
    if (line.length <= width) {
      out.add(line);
      continue;
    }
    var remaining = line;
    while (remaining.length > width) {
      var split = remaining.lastIndexOf(' ', width);
      if (split <= 0) split = width;
      out.add(remaining.substring(0, split).trim());
      remaining = remaining.substring(split).trim();
    }
    if (remaining.isNotEmpty) out.add(remaining);
  }
  return out;
}

String _sanitizeAscii(String input) {
  return input
      .replaceAll('₱', 'P')
      .replaceAll('•', '-')
      .replaceAll('·', '-')
      .replaceAll('–', '-')
      .replaceAll('—', '-');
}

ReceiptRenderData buildAcknowledgementReceipt(
  PosOrder order,
  VendorStore store,
  ReceiptTemplate template, {
  bool asciiOnly = true,
}) {
  String clean(String s) => asciiOnly ? _sanitizeAscii(s) : s;

  final storeName = clean(template.resolveStoreName(store));
  final headerTitle = clean(template.safeHeaderTitle);
  final customerDisplay = order.customerName.trim().isEmpty
      ? 'Walk-in'
      : order.customerName.trim();

  final lines = <ReceiptLine>[
    ReceiptLine(storeName, bold: true, centered: true, large: true),
    ReceiptLine(headerTitle, bold: true, centered: true),
  ];

  final subtitle = template.storeSubtitle.trim();
  if (subtitle.isNotEmpty) {
    for (final sLine in _wrapText(clean(subtitle), _cols58mm)) {
      lines.add(ReceiptLine(sLine, centered: true));
    }
  }

  lines.add(
    ReceiptLine(
      clean('Order ${order.orderNumber} - ${order.orderTypeLabel}'),
      centered: true,
    ),
  );
  lines.add(ReceiptLine(clean(formatDateTimePh(order.createdAt)), centered: true));
  lines.add(ReceiptLine(clean('Suki: $customerDisplay'), centered: true));
  if (order.orderType == 'delivery' && order.deliveryLocation.trim().isNotEmpty) {
    for (final loc in _wrapText(clean('Loc: ${order.deliveryLocation}'), _cols58mm)) {
      lines.add(ReceiptLine(loc, centered: true));
    }
  }

  lines.add(const ReceiptLine(_divider58mm));

  for (final item in order.items) {
    final priceStr = formatPeso(item.lineTotal, ascii: asciiOnly);
    final label = clean('${item.quantity}x ${item.productName}');
    lines.add(ReceiptLine(_formatRow(label, priceStr)));
    if (item.itemNotes != null && item.itemNotes!.trim().isNotEmpty) {
      for (final n in _wrapText(clean('  * ${item.itemNotes!.trim()}'), _cols58mm)) {
        lines.add(ReceiptLine(n));
      }
    }
  }

  if (order.deliveryFee > 0) {
    lines.add(
      ReceiptLine(
        _formatRow('Delivery Fee', formatPeso(order.deliveryFee, ascii: asciiOnly)),
      ),
    );
  }
  if (order.discountAmount > 0) {
    lines.add(
      ReceiptLine(
        _formatRow('Discount', '-${formatPeso(order.discountAmount, ascii: asciiOnly)}'),
      ),
    );
  }

  lines.add(const ReceiptLine(_divider58mm));

  lines.add(
    ReceiptLine(
      _formatRow('TOTAL', formatPeso(order.totalAmount, ascii: asciiOnly)),
      bold: true,
    ),
  );

  if (order.paymentMethod == 'cash' && order.cashReceived != null) {
    lines.add(
      ReceiptLine(
        _formatRow(
          'Bayad: CASH',
          formatPeso(order.cashReceived!, ascii: asciiOnly),
        ),
      ),
    );
    final sukli = order.changeAmount ??
        (order.cashReceived! - order.totalAmount).clamp(0, double.infinity);
    lines.add(
      ReceiptLine(
        _formatRow('Sukli:', formatPeso(sukli, ascii: asciiOnly)),
        bold: true,
      ),
    );
  } else if (order.paymentMethod == 'credit') {
    final statusNote = order.paymentStatus == 'paid' ? 'PAID' : 'UNPAID';
    lines.add(ReceiptLine(_formatRow('Bayad: UTANG', statusNote)));
  } else {
    final statusNote = order.paymentStatus == 'paid' ? 'PAID' : 'PENDING';
    lines.add(
      ReceiptLine(
        _formatRow('Bayad: ${clean(order.paymentLabel)}', statusNote),
      ),
    );
  }

  if (order.notes.trim().isNotEmpty) {
    lines.add(const ReceiptLine(_divider58mm));
    for (final n in _wrapText(clean('Note: ${order.notes.trim()}'), _cols58mm)) {
      lines.add(ReceiptLine(n));
    }
  }

  lines.add(const ReceiptLine(_divider58mm));

  final footer = template.footerText.trim();
  if (footer.isNotEmpty) {
    for (final fLine in _wrapText(clean(footer), _cols58mm)) {
      lines.add(ReceiptLine(fLine, centered: true));
    }
  }

  return ReceiptRenderData(
    storeName: storeName,
    headerTitle: headerTitle,
    lines: lines,
    feedLines: template.safeFeedLines,
  );
}

ReceiptRenderData buildWifiVoucherSlip({
  required String code,
  required int minutes,
  required String orderNumber,
  required VendorStore store,
  required ReceiptTemplate template,
  DateTime? expiresAt,
  bool asciiOnly = true,
}) {
  String clean(String s) => asciiOnly ? _sanitizeAscii(s) : s;
  final storeName = clean(template.resolveStoreName(store));
  final safeCode = clean(code.trim().toUpperCase());
  final timeLabel = minutes >= 60 && minutes % 60 == 0
      ? '${minutes ~/ 60} ${minutes == 60 ? 'hr' : 'hrs'} ($minutes mins)'
      : '$minutes mins';

  final lines = <ReceiptLine>[
    ReceiptLine(storeName, bold: true, centered: true),
    const ReceiptLine('WIFI VOUCHER SLIP', bold: true, centered: true),
    ReceiptLine(clean('Order $orderNumber'), centered: true),
    const ReceiptLine(_divider58mm),
    ReceiptLine(safeCode, bold: true, centered: true, large: true),
    ReceiptLine(clean('Time: $timeLabel'), bold: true, centered: true),
    const ReceiptLine(_divider58mm),
    const ReceiptLine('Connect to Store Wi-Fi, then', centered: true),
    const ReceiptLine('redeem on WiFi Portal or Suki', centered: true),
  ];

  if (expiresAt != null) {
    final ph = expiresAt.toUtc().add(const Duration(hours: 8));
    final mm = ph.month.toString().padLeft(2, '0');
    final dd = ph.day.toString().padLeft(2, '0');
    lines.add(
      ReceiptLine(
        'Exp: ${ph.year}-$mm-$dd (Single-use)',
        centered: true,
      ),
    );
  } else {
    lines.add(const ReceiptLine('Single-use only', centered: true));
  }

  return ReceiptRenderData(
    storeName: storeName,
    headerTitle: 'WIFI VOUCHER SLIP',
    lines: lines,
    feedLines: template.safeFeedLines,
  );
}

PosOrder buildSampleReceiptOrder() {
  return PosOrder(
    id: 0,
    orderNumber: 'ORD-DEMO',
    customerName: 'Juan Dela Cruz',
    orderType: 'pickup',
    paymentMethod: 'cash',
    paymentStatus: 'paid',
    orderStatus: 'completed',
    subtotal: 155,
    deliveryFee: 0,
    discountAmount: 0,
    totalAmount: 155,
    cashReceived: 200,
    changeAmount: 45,
    createdAt: DateTime.now(),
    items: const [
      PosOrderItem(
        productName: 'Iced Coffee',
        unitPrice: 45,
        quantity: 2,
        lineTotal: 90,
      ),
      PosOrderItem(
        productName: 'Siomai Rice',
        unitPrice: 65,
        quantity: 1,
        lineTotal: 65,
      ),
    ],
  );
}
