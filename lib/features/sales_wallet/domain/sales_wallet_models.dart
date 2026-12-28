import '../../../core/utils/json_parsers.dart';

class PaymentBreakdownEntry {
  const PaymentBreakdownEntry({
    required this.key,
    required this.label,
    required this.count,
    required this.revenue,
  });

  final String key;
  final String label;
  final int count;
  final double revenue;
}

class DailySalesPoint {
  const DailySalesPoint({
    required this.date,
    required this.grossSales,
    required this.expenses,
    required this.net,
    required this.ordersCount,
  });

  final String date;
  final double grossSales;
  final double expenses;
  final double net;
  final int ordersCount;

  String get shortLabel {
    if (date.length >= 10) return date.substring(5, 10);
    return date;
  }

  factory DailySalesPoint.fromJson(Map<String, dynamic> json) {
    return DailySalesPoint(
      date: (json['date'] ?? '').toString(),
      grossSales: parseDouble(json['gross_sales']),
      expenses: parseDouble(json['expenses']),
      net: parseDouble(json['net']),
      ordersCount: parseInt(json['orders_count']),
    );
  }
}

class TopProductEntry {
  const TopProductEntry({
    required this.name,
    required this.quantitySold,
    required this.revenue,
  });

  final String name;
  final int quantitySold;
  final double revenue;

  factory TopProductEntry.fromJson(Map<String, dynamic> json) {
    return TopProductEntry(
      name: (json['product_name'] ?? json['name'] ?? 'Item').toString(),
      quantitySold: parseInt(json['quantity_sold'] ?? json['qty']),
      revenue: parseDouble(json['revenue'] ?? json['total_revenue']),
    );
  }
}

class VendorAnalytics {
  const VendorAnalytics({
    required this.totalRevenue,
    required this.todayRevenue,
    required this.todayOrders,
    required this.totalOrders,
    required this.completedOrders,
    required this.activeOrders,
    required this.cancelledOrders,
    required this.totalExpenses,
    required this.todayExpenses,
    required this.netIncome,
    required this.todayNet,
    required this.paymentBreakdown,
    required this.topProducts,
    required this.dailyReport,
  });

  final double totalRevenue;
  final double todayRevenue;
  final int todayOrders;
  final int totalOrders;
  final int completedOrders;
  final int activeOrders;
  final int cancelledOrders;
  final double totalExpenses;
  final double todayExpenses;
  final double netIncome;
  final double todayNet;
  final List<PaymentBreakdownEntry> paymentBreakdown;
  final List<TopProductEntry> topProducts;
  final List<DailySalesPoint> dailyReport;

  static const _labels = {
    'cash': 'Cash',
    'credit': 'Credit',
    'gcash_qr': 'GCash QR',
    'maya_qr': 'Maya QR',
    'paymongo_gcash': 'PayMongo GCash',
    'paymongo_maya': 'PayMongo Maya',
    'paymongo_qrph': 'QRPH',
    'aranestech_wallet': 'AranesTech Wallet',
  };

  factory VendorAnalytics.fromJson(Map<String, dynamic> json) {
    final s = json['summary'] is Map
        ? Map<String, dynamic>.from(json['summary'] as Map)
        : const <String, dynamic>{};

    final breakdown = <PaymentBreakdownEntry>[];
    if (json['payment_breakdown'] is Map) {
      final rawMap = Map<String, dynamic>.from(json['payment_breakdown'] as Map);
      for (final entry in rawMap.entries) {
        if (entry.value is Map) {
          final m = Map<String, dynamic>.from(entry.value as Map);
          breakdown.add(
            PaymentBreakdownEntry(
              key: entry.key,
              label: _labels[entry.key] ?? entry.key,
              count: parseInt(m['count']),
              revenue: parseDouble(m['revenue']),
            ),
          );
        }
      }
    }

    final top = <TopProductEntry>[];
    if (json['top_products'] is List) {
      for (final e in json['top_products'] as List) {
        if (e is Map) top.add(TopProductEntry.fromJson(Map<String, dynamic>.from(e)));
      }
    }

    final daily = <DailySalesPoint>[];
    if (json['daily_report'] is List) {
      for (final e in json['daily_report'] as List) {
        if (e is Map) daily.add(DailySalesPoint.fromJson(Map<String, dynamic>.from(e)));
      }
    }
    daily.sort((a, b) => a.date.compareTo(b.date));

    return VendorAnalytics(
      totalRevenue: parseDouble(s['total_revenue']),
      todayRevenue: parseDouble(s['today_revenue']),
      todayOrders: parseInt(s['today_orders']),
      totalOrders: parseInt(s['total_orders']),
      completedOrders: parseInt(s['completed_orders']),
      activeOrders: parseInt(s['active_orders']),
      cancelledOrders: parseInt(s['cancelled_orders']),
      totalExpenses: parseDouble(s['total_expenses']),
      todayExpenses: parseDouble(s['today_expenses']),
      netIncome: parseDouble(s['net_income']),
      todayNet: parseDouble(s['today_net']),
      paymentBreakdown: breakdown,
      topProducts: top,
      dailyReport: daily,
    );
  }
}

class CashoutRequestItem {
  const CashoutRequestItem({
    required this.id,
    required this.referenceNumber,
    required this.amount,
    required this.processingFee,
    required this.netAmount,
    required this.status,
    required this.gcashNumber,
    required this.accountName,
    this.createdAt,
  });

  final int id;
  final String referenceNumber;
  final double amount;
  final double processingFee;
  final double netAmount;
  final String status;
  final String gcashNumber;
  final String accountName;
  final DateTime? createdAt;

  factory CashoutRequestItem.fromJson(Map<String, dynamic> json) {
    final amt = parseDouble(json['amount']);
    final fee = parseDouble(json['processing_fee'], fallback: 15);
    return CashoutRequestItem(
      id: parseInt(json['id']),
      referenceNumber: (json['reference_number'] ?? '#${json['id'] ?? ''}').toString(),
      amount: amt,
      processingFee: fee,
      netAmount: json['net_amount'] != null
          ? parseDouble(json['net_amount'])
          : (amt - fee).clamp(0, double.infinity),
      status: (json['status'] ?? 'pending').toString(),
      gcashNumber: (json['gcash_number'] ?? '').toString(),
      accountName: (json['account_name'] ?? '').toString(),
      createdAt: parseDateTime(json['created_at']),
    );
  }
}

class CashFlowItem {
  const CashFlowItem({
    required this.label,
    required this.amount,
    required this.type,
    required this.direction,
    this.createdAt,
  });

  final String label;
  final double amount;
  final String type;
  final String direction; // 'in' | 'out'
  final DateTime? createdAt;

  bool get isInflow => direction != 'out';

  factory CashFlowItem.fromJson(Map<String, dynamic> json) {
    final rawDir = (json['direction'] ?? json['flow_type'] ?? 'in').toString().toLowerCase();
    return CashFlowItem(
      label: (json['label'] ??
              json['description'] ??
              json['reference'] ??
              json['order_number'] ??
              'Transaction')
          .toString(),
      amount: parseDouble(json['net_amount'] ?? json['amount']),
      type: (json['type'] ?? json['payment_method'] ?? '').toString(),
      direction: rawDir.contains('out') || rawDir == 'debit' ? 'out' : 'in',
      createdAt: parseDateTime(json['created_at']),
    );
  }
}

class VendorWallet {
  const VendorWallet({
    required this.availableBalance,
    required this.incomingBalance,
    required this.pendingCashout,
    required this.totalCashedOut,
    required this.cashoutMinimum,
    required this.cashoutProcessingFee,
    required this.withdrawableFeePercent,
    required this.cashCounterInflow,
    required this.utangUnpaidTotal,
    required this.nextSettlementSchedule,
    required this.cashoutRequests,
    required this.cashFlow,
  });

  final double availableBalance;
  final double incomingBalance;
  final double pendingCashout;
  final double totalCashedOut;
  final double cashoutMinimum;
  final double cashoutProcessingFee;
  final double withdrawableFeePercent;
  final double cashCounterInflow;
  final double utangUnpaidTotal;
  final String nextSettlementSchedule;
  final List<CashoutRequestItem> cashoutRequests;
  final List<CashFlowItem> cashFlow;

  factory VendorWallet.fromJson(Map<String, dynamic> json) {
    final w = json['wallet'] is Map
        ? Map<String, dynamic>.from(json['wallet'] as Map)
        : const <String, dynamic>{};

    final reqs = <CashoutRequestItem>[];
    if (json['cashout_requests'] is List) {
      for (final e in json['cashout_requests'] as List) {
        if (e is Map) reqs.add(CashoutRequestItem.fromJson(Map<String, dynamic>.from(e)));
      }
    }

    final flow = <CashFlowItem>[];
    if (json['cash_flow'] is List) {
      for (final e in json['cash_flow'] as List) {
        if (e is Map) flow.add(CashFlowItem.fromJson(Map<String, dynamic>.from(e)));
      }
    }

    return VendorWallet(
      availableBalance: parseDouble(w['available_gcash_balance']),
      incomingBalance: parseDouble(w['incoming_gcash_balance']),
      pendingCashout: parseDouble(w['pending_cashout']),
      totalCashedOut: parseDouble(w['total_cashed_out']),
      cashoutMinimum: parseDouble(w['cashout_minimum'], fallback: 100),
      cashoutProcessingFee: parseDouble(w['cashout_processing_fee'], fallback: 15),
      withdrawableFeePercent: parseDouble(w['withdrawable_fee_percent'], fallback: 3),
      cashCounterInflow: parseDouble(w['cash_counter_inflow']),
      utangUnpaidTotal: parseDouble(w['utang_unpaid_total']),
      nextSettlementSchedule: (w['next_settlement_schedule'] ?? '').toString(),
      cashoutRequests: reqs,
      cashFlow: flow,
    );
  }
}
