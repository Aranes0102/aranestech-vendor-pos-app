import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../domain/loyalty_models.dart';

class LoyaltyRepository {
  LoyaltyRepository(this._api);

  final ApiClient _api;

  Future<LoyaltyOverview> fetchOverview() async {
    final res = await _api.dio.get<Map<String, dynamic>>('/api/vendor/loyalty');
    return LoyaltyOverview.fromJson(res.data ?? const {});
  }

  Future<WifiTestResult> testWifiLink() async {
    final res = await _api.dio.post<Map<String, dynamic>>(
      '/api/vendor/wifi/test',
      data: const {},
    );
    return WifiTestResult.fromJson(res.data ?? const {});
  }
}

final loyaltyRepositoryProvider = Provider<LoyaltyRepository>((ref) {
  return LoyaltyRepository(ref.watch(apiClientProvider));
});

final loyaltyOverviewProvider = FutureProvider<LoyaltyOverview>((ref) {
  return ref.watch(loyaltyRepositoryProvider).fetchOverview();
});
