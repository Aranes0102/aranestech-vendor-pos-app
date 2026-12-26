import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../domain/inventory_models.dart';

class InventoryRepository {
  InventoryRepository(this._api);

  final ApiClient _api;

  Future<InventoryOverview> fetchOverview() async {
    final res = await _api.dio
        .get<Map<String, dynamic>>('/api/vendor/inventory/overview');
    return InventoryOverview.fromJson(res.data ?? const {});
  }

  Future<List<InventoryMovement>> fetchMovements({int limit = 100}) async {
    final res = await _api.dio.get<Map<String, dynamic>>(
      '/api/vendor/inventory/movements',
      queryParameters: {'limit': limit},
    );
    final raw = (res.data ?? const {})['movements'];
    if (raw is! List) return const [];
    return raw
        .whereType<Map>()
        .map((e) => InventoryMovement.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  Future<String> adjustStock({
    required String itemType,
    required int itemId,
    required String movementType,
    double? quantity,
    double? actualCount,
    double? unitCost,
    String reason = '',
    bool recordExpense = false,
  }) async {
    final res = await _api.dio.post<Map<String, dynamic>>(
      '/api/vendor/inventory/adjust',
      data: {
        'item_type': itemType,
        'item_id': itemId,
        'movement_type': movementType,
        'quantity': ?quantity,
        'actual_count': ?actualCount,
        'unit_cost': ?unitCost,
        'reason': reason.trim(),
        'record_expense': recordExpense,
      },
    );
    return (res.data ?? const {})['message']?.toString() ?? 'Na-update ang stock.';
  }

  Future<void> createSupply({
    required String name,
    required String category,
    required String unitLabel,
    required double stockQuantity,
    required double lowStockThreshold,
    double costPrice = 0,
    String notes = '',
  }) async {
    await _api.dio.post(
      '/api/vendor/inventory/supplies',
      data: {
        'name': name.trim(),
        'category': category.trim(),
        'unit_label': unitLabel.trim().isEmpty ? 'pc' : unitLabel.trim(),
        'stock_quantity': stockQuantity,
        'low_stock_threshold': lowStockThreshold,
        'cost_price': costPrice,
        'notes': notes.trim(),
      },
    );
  }

  Future<void> deleteSupply(int id) async {
    await _api.dio.delete('/api/vendor/inventory/supplies/$id');
  }
}

final inventoryRepositoryProvider = Provider<InventoryRepository>((ref) {
  return InventoryRepository(ref.watch(apiClientProvider));
});

final inventoryOverviewProvider = FutureProvider<InventoryOverview>((ref) {
  return ref.watch(inventoryRepositoryProvider).fetchOverview();
});

final inventoryMovementsProvider =
    FutureProvider<List<InventoryMovement>>((ref) {
  return ref.watch(inventoryRepositoryProvider).fetchMovements();
});
