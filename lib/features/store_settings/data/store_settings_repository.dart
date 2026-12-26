import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../domain/store_settings_models.dart';

class StoreSettingsRepository {
  StoreSettingsRepository(this._api);

  final ApiClient _api;

  Future<StoreDetail> fetchStore() async {
    final res = await _api.dio.get<Map<String, dynamic>>('/api/vendor/store');
    return StoreDetail.fromJson(res.data ?? const {});
  }

  Future<void> updateStore(Map<String, dynamic> payload) async {
    await _api.dio.patch('/api/vendor/store', data: payload);
  }
}

final storeSettingsRepositoryProvider =
    Provider<StoreSettingsRepository>((ref) {
  return StoreSettingsRepository(ref.watch(apiClientProvider));
});

final storeDetailProvider = FutureProvider<StoreDetail>((ref) {
  return ref.watch(storeSettingsRepositoryProvider).fetchStore();
});
