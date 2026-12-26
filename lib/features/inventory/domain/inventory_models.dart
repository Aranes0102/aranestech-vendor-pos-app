import '../../../core/utils/json_parsers.dart';

class InventoryProductItem {
  const InventoryProductItem({
    required this.id,
    this.categoryId,
    required this.categoryName,
    required this.name,
    required this.unitLabel,
    required this.price,
    required this.stockQuantity,
    required this.lowStockThreshold,
    this.costPrice,
    required this.trackStock,
    required this.isAvailable,
    required this.stockStatus,
  });

  final int id;
  final int? categoryId;
  final String categoryName;
  final String name;
  final String unitLabel;
  final double price;
  final double stockQuantity;
  final double lowStockThreshold;
  final double? costPrice;
  final bool trackStock;
  final bool isAvailable;
  final String stockStatus; // 'ok' | 'low' | 'out' | 'untracked'

  factory InventoryProductItem.fromJson(Map<String, dynamic> json) {
    return InventoryProductItem(
      id: parseInt(json['id']),
      categoryId:
          json['category_id'] != null ? parseInt(json['category_id']) : null,
      categoryName: (json['category_name'] ?? 'Uncategorized').toString(),
      name: (json['name'] ?? '').toString(),
      unitLabel: (json['unit_label'] ?? 'pc').toString(),
      price: parseDouble(json['price']),
      stockQuantity: parseDouble(json['stock_quantity']),
      lowStockThreshold: parseDouble(json['low_stock_threshold'], fallback: 10),
      costPrice:
          json['cost_price'] != null ? parseDouble(json['cost_price']) : null,
      trackStock: parseBool(json['track_stock'], fallback: true),
      isAvailable: parseBool(json['is_available'], fallback: true),
      stockStatus: (json['stock_status'] ?? 'ok').toString(),
    );
  }
}

class InventorySupplyItem {
  const InventorySupplyItem({
    required this.id,
    required this.name,
    required this.category,
    required this.unitLabel,
    required this.stockQuantity,
    required this.lowStockThreshold,
    this.costPrice,
    this.notes = '',
    required this.stockStatus,
  });

  final int id;
  final String name;
  final String category;
  final String unitLabel;
  final double stockQuantity;
  final double lowStockThreshold;
  final double? costPrice;
  final String notes;
  final String stockStatus;

  factory InventorySupplyItem.fromJson(Map<String, dynamic> json) {
    return InventorySupplyItem(
      id: parseInt(json['id']),
      name: (json['name'] ?? '').toString(),
      category: (json['category'] ?? 'General').toString(),
      unitLabel: (json['unit_label'] ?? 'pc').toString(),
      stockQuantity: parseDouble(json['stock_quantity']),
      lowStockThreshold: parseDouble(json['low_stock_threshold'], fallback: 5),
      costPrice:
          json['cost_price'] != null ? parseDouble(json['cost_price']) : null,
      notes: (json['notes'] ?? '').toString(),
      stockStatus: (json['stock_status'] ?? 'ok').toString(),
    );
  }
}

class InventoryMovement {
  const InventoryMovement({
    required this.id,
    required this.itemType,
    required this.itemName,
    required this.unitLabel,
    required this.movementType,
    required this.quantityDelta,
    required this.stockBefore,
    required this.stockAfter,
    this.reason = '',
    this.actorName = '',
    this.manilaTime = '',
  });

  final int id;
  final String itemType;
  final String itemName;
  final String unitLabel;
  final String movementType;
  final double quantityDelta;
  final double stockBefore;
  final double stockAfter;
  final String reason;
  final String actorName;
  final String manilaTime;

  factory InventoryMovement.fromJson(Map<String, dynamic> json) {
    return InventoryMovement(
      id: parseInt(json['id']),
      itemType: (json['item_type'] ?? 'product').toString(),
      itemName: (json['item_name'] ?? '').toString(),
      unitLabel: (json['unit_label'] ?? 'pc').toString(),
      movementType: (json['movement_type'] ?? '').toString(),
      quantityDelta: parseDouble(json['quantity_delta']),
      stockBefore: parseDouble(json['stock_before']),
      stockAfter: parseDouble(json['stock_after']),
      reason: (json['reason'] ?? '').toString(),
      actorName: (json['actor_name'] ?? '').toString(),
      manilaTime: (json['manila_time'] ?? json['created_at'] ?? '').toString(),
    );
  }
}

class InventoryOverview {
  const InventoryOverview({
    required this.canManage,
    required this.lowStockCount,
    required this.outOfStockCount,
    required this.alertCount,
    required this.trackedProducts,
    required this.activeSupplies,
    this.totalStockValue,
    required this.products,
    required this.supplies,
    this.supplyCategories = const ['General'],
  });

  final bool canManage;
  final int lowStockCount;
  final int outOfStockCount;
  final int alertCount;
  final int trackedProducts;
  final int activeSupplies;
  final double? totalStockValue;
  final List<InventoryProductItem> products;
  final List<InventorySupplyItem> supplies;
  final List<String> supplyCategories;

  factory InventoryOverview.fromJson(Map<String, dynamic> json) {
    final s = json['summary'] is Map
        ? Map<String, dynamic>.from(json['summary'] as Map)
        : const <String, dynamic>{};

    final prods = <InventoryProductItem>[];
    if (json['products'] is List) {
      for (final e in json['products'] as List) {
        if (e is Map) {
          prods.add(InventoryProductItem.fromJson(Map<String, dynamic>.from(e)));
        }
      }
    }

    final sups = <InventorySupplyItem>[];
    if (json['supplies'] is List) {
      for (final e in json['supplies'] as List) {
        if (e is Map) {
          sups.add(InventorySupplyItem.fromJson(Map<String, dynamic>.from(e)));
        }
      }
    }

    final cats = <String>[];
    if (json['supply_categories'] is List) {
      for (final c in json['supply_categories'] as List) {
        cats.add(c.toString());
      }
    }

    return InventoryOverview(
      canManage: parseBool(json['can_manage']),
      lowStockCount: parseInt(s['low_stock_count']),
      outOfStockCount: parseInt(s['out_of_stock_count']),
      alertCount: parseInt(s['alert_count']),
      trackedProducts: parseInt(s['tracked_products']),
      activeSupplies: parseInt(s['active_supplies'], fallback: sups.length),
      totalStockValue: s['total_stock_value'] != null
          ? parseDouble(s['total_stock_value'])
          : null,
      products: prods,
      supplies: sups,
      supplyCategories: cats.isEmpty ? const ['General'] : cats,
    );
  }
}
