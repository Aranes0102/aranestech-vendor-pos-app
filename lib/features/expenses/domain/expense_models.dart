import '../../../core/utils/json_parsers.dart';

class ExpenseItem {
  const ExpenseItem({
    required this.id,
    required this.category,
    required this.description,
    required this.amount,
    required this.spentAt,
    this.recordedBy = '',
    this.notes = '',
  });

  final int id;
  final String category;
  final String description;
  final double amount;
  final String spentAt;
  final String recordedBy;
  final String notes;

  factory ExpenseItem.fromJson(Map<String, dynamic> json) {
    final rawDate = (json['spent_at'] ?? '').toString();
    return ExpenseItem(
      id: parseInt(json['id']),
      category: (json['category'] ?? 'iba').toString(),
      description: (json['description'] ?? '').toString(),
      amount: parseDouble(json['amount']),
      spentAt: rawDate.length >= 10 ? rawDate.substring(0, 10) : rawDate,
      recordedBy: (json['recorded_by'] ?? '').toString(),
      notes: (json['notes'] ?? '').toString(),
    );
  }
}

class ExpensesOverview {
  const ExpensesOverview({
    required this.expenses,
    required this.total,
    required this.byCategory,
    required this.categories,
    required this.range,
    required this.rangeLabel,
  });

  final List<ExpenseItem> expenses;
  final double total;
  final Map<String, double> byCategory;
  final Map<String, String> categories;
  final String range;
  final String rangeLabel;

  static const defaultCategories = {
    'paninda': 'Paninda / Stock',
    'kuryente': 'Kuryente',
    'tubig': 'Tubig',
    'upa': 'Upa / Renta',
    'sahod': 'Sahod / Allowance',
    'iba': 'Iba pa',
  };

  factory ExpensesOverview.fromJson(Map<String, dynamic> json) {
    final list = <ExpenseItem>[];
    if (json['expenses'] is List) {
      for (final e in json['expenses'] as List) {
        if (e is Map) {
          list.add(ExpenseItem.fromJson(Map<String, dynamic>.from(e)));
        }
      }
    }
    final byCat = <String, double>{};
    if (json['by_category'] is Map) {
      (json['by_category'] as Map).forEach((k, v) {
        byCat[k.toString()] = parseDouble(v);
      });
    }
    final cats = <String, String>{};
    if (json['categories'] is Map) {
      (json['categories'] as Map).forEach((k, v) {
        cats[k.toString()] = v.toString();
      });
    }
    return ExpensesOverview(
      expenses: list,
      total: parseDouble(json['total']),
      byCategory: byCat,
      categories: cats.isEmpty ? defaultCategories : cats,
      range: (json['range'] ?? 'month').toString(),
      rangeLabel: (json['range_label'] ?? 'Buwan').toString(),
    );
  }
}
