import '../../../core/utils/json_parsers.dart';

class LoyaltyCustomer {
  const LoyaltyCustomer({
    required this.id,
    required this.customerName,
    this.phone = '',
    this.macAddress = '',
    required this.pointsBalance,
  });

  final int id;
  final String customerName;
  final String phone;
  final String macAddress;
  final int pointsBalance;

  factory LoyaltyCustomer.fromJson(Map<String, dynamic> json) {
    return LoyaltyCustomer(
      id: parseInt(json['id']),
      customerName:
          (json['customer_name'] ?? json['name'] ?? 'Customer').toString(),
      phone: (json['phone'] ?? '').toString(),
      macAddress: (json['mac_address'] ?? '').toString(),
      pointsBalance: parseInt(json['points_balance']),
    );
  }
}

class LoyaltyTransaction {
  const LoyaltyTransaction({
    required this.id,
    required this.customerName,
    this.phone = '',
    required this.type,
    required this.points,
    this.description = '',
    this.createdAt,
  });

  final int id;
  final String customerName;
  final String phone;
  final String type;
  final int points;
  final String description;
  final DateTime? createdAt;

  factory LoyaltyTransaction.fromJson(Map<String, dynamic> json) {
    return LoyaltyTransaction(
      id: parseInt(json['id']),
      customerName: (json['customer_name'] ?? 'Customer').toString(),
      phone: (json['phone'] ?? '').toString(),
      type: (json['type'] ?? '').toString(),
      points: parseInt(json['points'] ?? json['points_change']),
      description: (json['description'] ?? json['remarks'] ?? '').toString(),
      createdAt: parseDateTime(json['created_at']),
    );
  }
}

class LoyaltyOverview {
  const LoyaltyOverview({
    required this.customers,
    required this.transactions,
  });

  final List<LoyaltyCustomer> customers;
  final List<LoyaltyTransaction> transactions;

  factory LoyaltyOverview.fromJson(Map<String, dynamic> json) {
    final cs = <LoyaltyCustomer>[];
    if (json['customers'] is List) {
      for (final e in json['customers'] as List) {
        if (e is Map) {
          cs.add(LoyaltyCustomer.fromJson(Map<String, dynamic>.from(e)));
        }
      }
    }
    final ts = <LoyaltyTransaction>[];
    if (json['transactions'] is List) {
      for (final e in json['transactions'] as List) {
        if (e is Map) {
          ts.add(LoyaltyTransaction.fromJson(Map<String, dynamic>.from(e)));
        }
      }
    }
    return LoyaltyOverview(customers: cs, transactions: ts);
  }
}

class WifiTestResult {
  const WifiTestResult({required this.ok, required this.message});

  final bool ok;
  final String message;

  factory WifiTestResult.fromJson(Map<String, dynamic> json) {
    return WifiTestResult(
      ok: parseBool(json['ok']),
      message: (json['message'] ?? json['error'] ?? '').toString(),
    );
  }
}
