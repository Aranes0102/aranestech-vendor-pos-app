import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../domain/product_models.dart';

class ProductsRepository {
  ProductsRepository(this._api);

  final ApiClient _api;

  Future<List<PosCategory>> fetchCategories() async {
    final res =
        await _api.dio.get<Map<String, dynamic>>('/api/vendor/categories');
    final raw = (res.data ?? const {})['categories'];
    if (raw is! List) return const [];
    return raw
        .whereType<Map>()
        .map((e) => PosCategory.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  Future<PosCategory> createCategory(String name) async {
    final res = await _api.dio.post<Map<String, dynamic>>(
      '/api/vendor/categories',
      data: {'name': name.trim()},
    );
    final raw = (res.data ?? const {})['category'];
    return PosCategory.fromJson(Map<String, dynamic>.from(raw as Map));
  }

  Future<void> deleteCategory(int id) async {
    await _api.dio.delete('/api/vendor/categories/$id');
  }

  Future<List<PosProduct>> fetchProducts() async {
    final res = await _api.dio.get<Map<String, dynamic>>('/api/vendor/products');
    final raw = (res.data ?? const {})['products'];
    if (raw is! List) return const [];
    return raw
        .whereType<Map>()
        .map((e) => PosProduct.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  Future<void> createProduct({
    int? categoryId,
    required String name,
    required double price,
    String unitLabel = 'pc',
    int stockQuantity = 100,
    bool trackStock = true,
    bool isAvailable = true,
  }) async {
    await _api.dio.post(
      '/api/vendor/products',
      data: {
        'category_id': categoryId,
        'name': name.trim(),
        'price': price,
        'unit_label': unitLabel.trim().isEmpty ? 'pc' : unitLabel.trim(),
        'stock_quantity': stockQuantity,
        'track_stock': trackStock ? 1 : 0,
        'is_available': isAvailable ? 1 : 0,
      },
    );
  }

  Future<void> updateProduct(PosProduct p) async {
    await _api.dio.put(
      '/api/vendor/products/${p.id}',
      data: {
        'category_id': p.categoryId,
        'name': p.name,
        'description': p.description,
        'price': p.price,
        'unit_label': p.unitLabel,
        'stock_quantity': p.stockQuantity,
        'low_stock_threshold': p.lowStockThreshold,
        'track_stock': p.trackStock ? 1 : 0,
        'is_available': p.isAvailable ? 1 : 0,
      },
    );
  }

  Future<void> deleteProduct(int id) async {
    await _api.dio.delete('/api/vendor/products/$id');
  }
}

final productsRepositoryProvider = Provider<ProductsRepository>((ref) {
  return ProductsRepository(ref.watch(apiClientProvider));
});

final categoriesListProvider = FutureProvider<List<PosCategory>>((ref) {
  return ref.watch(productsRepositoryProvider).fetchCategories();
});

final productsListProvider = FutureProvider<List<PosProduct>>((ref) {
  return ref.watch(productsRepositoryProvider).fetchProducts();
});
