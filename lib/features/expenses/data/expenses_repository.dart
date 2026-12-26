import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../domain/expense_models.dart';

class ExpensesRepository {
  ExpensesRepository(this._api);

  final ApiClient _api;

  Future<ExpensesOverview> fetchExpenses({String range = 'month'}) async {
    final res = await _api.dio.get<Map<String, dynamic>>(
      '/api/vendor/expenses',
      queryParameters: {'range': range},
    );
    return ExpensesOverview.fromJson(res.data ?? const {});
  }

  Future<void> createExpense({
    required String category,
    required String description,
    required double amount,
    required String spentAt,
    String notes = '',
  }) async {
    await _api.dio.post(
      '/api/vendor/expenses',
      data: {
        'category': category,
        'description': description.trim(),
        'amount': amount,
        'spent_at': spentAt,
        'notes': notes.trim(),
      },
    );
  }

  Future<void> updateExpense({
    required int id,
    required String category,
    required String description,
    required double amount,
    required String spentAt,
    String notes = '',
  }) async {
    await _api.dio.patch(
      '/api/vendor/expenses/$id',
      data: {
        'category': category,
        'description': description.trim(),
        'amount': amount,
        'spent_at': spentAt,
        'notes': notes.trim(),
      },
    );
  }

  Future<void> deleteExpense(int id) async {
    await _api.dio.delete('/api/vendor/expenses/$id');
  }
}

final expensesRepositoryProvider = Provider<ExpensesRepository>((ref) {
  return ExpensesRepository(ref.watch(apiClientProvider));
});

class ExpensesRangeNotifier extends Notifier<String> {
  @override
  String build() => 'month';
  void setRange(String next) => state = next;
}

final expensesRangeProvider =
    NotifierProvider<ExpensesRangeNotifier, String>(ExpensesRangeNotifier.new);

final expensesProvider = FutureProvider<ExpensesOverview>((ref) {
  final range = ref.watch(expensesRangeProvider);
  return ref.watch(expensesRepositoryProvider).fetchExpenses(range: range);
});
