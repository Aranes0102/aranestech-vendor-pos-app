import '../../../core/utils/json_parsers.dart';

class CreditAccount {
  const CreditAccount({
    required this.id,
    required this.name,
    this.phone = '',
    required this.balance,
    this.creditLimit = 0,
    this.isActive = true,
    this.notes = '',
  });

  final int id;
  final String name;
  final String phone;
  final double balance;
  final double creditLimit;
  final bool isActive;
  final String notes;

  factory CreditAccount.fromJson(Map<String, dynamic> json) {
    return CreditAccount(
      id: parseInt(json['id']),
      name: (json['name'] ?? '').toString(),
      phone: (json['phone'] ?? '').toString(),
      balance: parseDouble(json['balance']),
      creditLimit: parseDouble(json['credit_limit']),
      isActive: parseBool(json['is_active'], fallback: true),
      notes: (json['notes'] ?? '').toString(),
    );
  }
}

class CreditEntry {
  const CreditEntry({
    required this.id,
    required this.type,
    required this.amount,
    required this.balanceAfter,
    this.method = '',
    this.remarks = '',
    this.accountName = '',
    this.createdAt,
  });

  final int id;
  final String type;
  final double amount;
  final double balanceAfter;
  final String method;
  final String remarks;
  final String accountName;
  final DateTime? createdAt;

  bool get isPayment => type == 'payment';

  factory CreditEntry.fromJson(Map<String, dynamic> json) {
    return CreditEntry(
      id: parseInt(json['id']),
      type: (json['type'] ?? '').toString(),
      amount: parseDouble(json['amount']),
      balanceAfter: parseDouble(json['balance_after']),
      method: (json['method'] ?? '').toString(),
      remarks: (json['remarks'] ?? '').toString(),
      accountName: (json['account_name'] ?? '').toString(),
      createdAt: parseDateTime(json['created_at']),
    );
  }
}

class CreditOverview {
  const CreditOverview({
    required this.accounts,
    required this.recentEntries,
    required this.totalUtang,
    required this.accountsWithBalance,
    required this.totalAccounts,
  });

  final List<CreditAccount> accounts;
  final List<CreditEntry> recentEntries;
  final double totalUtang;
  final int accountsWithBalance;
  final int totalAccounts;

  factory CreditOverview.fromJson(Map<String, dynamic> json) {
    final accs = <CreditAccount>[];
    if (json['accounts'] is List) {
      for (final a in json['accounts'] as List) {
        if (a is Map) accs.add(CreditAccount.fromJson(Map<String, dynamic>.from(a)));
      }
    }
    final entries = <CreditEntry>[];
    if (json['recent_entries'] is List) {
      for (final e in json['recent_entries'] as List) {
        if (e is Map) entries.add(CreditEntry.fromJson(Map<String, dynamic>.from(e)));
      }
    }
    final summary = json['summary'] is Map
        ? Map<String, dynamic>.from(json['summary'] as Map)
        : const <String, dynamic>{};
    return CreditOverview(
      accounts: accs,
      recentEntries: entries,
      totalUtang: parseDouble(summary['total_utang']),
      accountsWithBalance: parseInt(summary['accounts_with_balance']),
      totalAccounts: parseInt(summary['total_accounts'], fallback: accs.length),
    );
  }
}

class CreditDetail {
  const CreditDetail({
    required this.account,
    required this.entries,
  });

  final CreditAccount account;
  final List<CreditEntry> entries;

  factory CreditDetail.fromJson(Map<String, dynamic> json) {
    final entries = <CreditEntry>[];
    if (json['entries'] is List) {
      for (final e in json['entries'] as List) {
        if (e is Map) entries.add(CreditEntry.fromJson(Map<String, dynamic>.from(e)));
      }
    }
    return CreditDetail(
      account: CreditAccount.fromJson(Map<String, dynamic>.from(json['account'] as Map)),
      entries: entries,
    );
  }
}
