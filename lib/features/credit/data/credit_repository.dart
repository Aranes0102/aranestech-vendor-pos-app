import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../domain/credit_models.dart';

class CreditRepository {
  CreditRepository(this._api);

  final ApiClient _api;

  Future<CreditOverview> fetchOverview() async {
    final res = await _api.dio.get<Map<String, dynamic>>('/api/vendor/credit');
    return CreditOverview.fromJson(res.data ?? const {});
  }

  Future<CreditDetail> fetchAccountDetail(int id) async {
    final res = await _api.dio
        .get<Map<String, dynamic>>('/api/vendor/credit/accounts/$id');
    return CreditDetail.fromJson(res.data ?? const {});
  }

  Future<CreditAccount> createAccount({
    required String name,
    String? phone,
    double creditLimit = 0,
    double openingBalance = 0,
    String notes = '',
  }) async {
    final res = await _api.dio.post<Map<String, dynamic>>(
      '/api/vendor/credit/accounts',
      data: {
        'name': name.trim(),
        'phone': (phone ?? '').trim().isEmpty ? null : phone!.trim(),
        'credit_limit': creditLimit,
        'opening_balance': openingBalance,
        'notes': notes.trim(),
      },
    );
    final raw = (res.data ?? const {})['account'];
    return CreditAccount.fromJson(Map<String, dynamic>.from(raw as Map));
  }

  Future<String> recordPayment({
    required int accountId,
    required double amount,
    String method = 'cash',
    String remarks = '',
    bool full = false,
  }) async {
    final res = await _api.dio.post<Map<String, dynamic>>(
      '/api/vendor/credit/accounts/$accountId/payments',
      data: {
        'amount': amount,
        'method': method,
        'remarks': remarks.trim(),
        'full': full,
      },
    );
    return (res.data ?? const {})['message']?.toString() ?? 'Naitala ang bayad.';
  }
}

final creditRepositoryProvider = Provider<CreditRepository>((ref) {
  return CreditRepository(ref.watch(apiClientProvider));
});

final creditOverviewProvider = FutureProvider<CreditOverview>((ref) {
  return ref.watch(creditRepositoryProvider).fetchOverview();
});
