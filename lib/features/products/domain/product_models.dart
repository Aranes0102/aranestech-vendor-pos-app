import '../../../core/utils/json_parsers.dart';

class PosCategory {
  const PosCategory({
    required this.id,
    required this.name,
    this.icon = 'utensils',
    this.sortOrder = 0,
  });

  final int id;
  final String name;
  final String icon;
  final int sortOrder;

  factory PosCategory.fromJson(Map<String, dynamic> json) {
    return PosCategory(
      id: parseInt(json['id']),
      name: (json['name'] ?? '').toString(),
      icon: (json['icon'] ?? 'utensils').toString(),
      sortOrder: parseInt(json['sort_order']),
    );
  }
}

class PosProduct {
  const PosProduct({
    required this.id,
    this.categoryId,
    this.categoryName = '',
    required this.name,
    this.description = '',
    required this.price,
    this.unitLabel = 'pc',
    this.stockQuantity = 0,
    this.lowStockThreshold = 10,
    this.trackStock = true,
    this.isAvailable = true,
    this.imageUrl = '',
  });

  final int id;
  final int? categoryId;
  final String categoryName;
  final String name;
  final String description;
  final double price;
  final String unitLabel;
  final int stockQuantity;
  final int lowStockThreshold;
  final bool trackStock;
  final bool isAvailable;
  final String imageUrl;

  PosProduct copyWith({
    int? categoryId,
    String? name,
    double? price,
    String? unitLabel,
    int? stockQuantity,
    bool? trackStock,
    bool? isAvailable,
  }) {
    return PosProduct(
      id: id,
      categoryId: categoryId ?? this.categoryId,
      categoryName: categoryName,
      name: name ?? this.name,
      description: description,
      price: price ?? this.price,
      unitLabel: unitLabel ?? this.unitLabel,
      stockQuantity: stockQuantity ?? this.stockQuantity,
      lowStockThreshold: lowStockThreshold,
      trackStock: trackStock ?? this.trackStock,
      isAvailable: isAvailable ?? this.isAvailable,
      imageUrl: imageUrl,
    );
  }

  factory PosProduct.fromJson(Map<String, dynamic> json) {
    return PosProduct(
      id: parseInt(json['id']),
      categoryId:
          json['category_id'] != null ? parseInt(json['category_id']) : null,
      categoryName: (json['category_name'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      description: (json['description'] ?? '').toString(),
      price: parseDouble(json['price']),
      unitLabel: (json['unit_label'] ?? 'pc').toString(),
      stockQuantity: parseInt(json['stock_quantity']),
      lowStockThreshold: parseInt(json['low_stock_threshold'], fallback: 10),
      trackStock: parseBool(json['track_stock'], fallback: true),
      isAvailable: parseBool(json['is_available'], fallback: true),
      imageUrl: (json['image_url'] ?? '').toString(),
    );
  }
}
