import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../domain/sales_wallet_models.dart';

class SalesWalletRepository {
  SalesWalletRepository(this._api);

  final ApiClient _api;

  Future<VendorAnalytics> fetchAnalytics() async {
    final res =
        await _api.dio.get<Map<String, dynamic>>('/api/vendor/analytics');
    return VendorAnalytics.fromJson(res.data ?? const {});
  }

  Future<VendorWallet> fetchWallet() async {
    final res = await _api.dio.get<Map<String, dynamic>>('/api/vendor/wallet');
    return VendorWallet.fromJson(res.data ?? const {});
  }

  Future<String> requestCashout({
    required double amount,
    required String accountName,
    required String gcashNumber,
    String email = '',
    String notes = '',
  }) async {
    final res = await _api.dio.post<Map<String, dynamic>>(
      '/api/vendor/wallet/cashout',
      data: {
        'amount': amount,
        'account_name': accountName.trim(),
        'gcash_number': gcashNumber.trim(),
        'email': email.trim(),
        'notes': notes.trim(),
      },
    );
    return (res.data ?? const {})['message']?.toString() ??
        'Naipadala ang Cash Out request!';
  }
}

final salesWalletRepositoryProvider = Provider<SalesWalletRepository>((ref) {
  return SalesWalletRepository(ref.watch(apiClientProvider));
});

final vendorAnalyticsProvider = FutureProvider<VendorAnalytics>((ref) {
  return ref.watch(salesWalletRepositoryProvider).fetchAnalytics();
});

final vendorWalletProvider = FutureProvider<VendorWallet>((ref) {
  return ref.watch(salesWalletRepositoryProvider).fetchWallet();
});
