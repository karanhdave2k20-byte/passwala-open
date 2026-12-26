import 'package:passwala_vendor/core/theme/pass_theme.dart';
import 'package:passwala_vendor/core/theme/vendor_colors.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

enum ProductDraftStatus { draft, inactive }

enum StockStatus { notConfigured, inStock, lowStock, outOfStock }

extension StockStatusExtension on StockStatus {
  String get label {
    switch (this) {
      case StockStatus.notConfigured:
        return 'Not Configured';
      case StockStatus.inStock:
        return 'In Stock';
      case StockStatus.lowStock:
        return 'Low Stock';
      case StockStatus.outOfStock:
        return 'Out of Stock';
    }
  }

  Color get color {
    switch (this) {
      case StockStatus.notConfigured:
        return VendorColors.secondaryText; // Neutral Slate
      case StockStatus.inStock:
        return const PassColor(0xFF0B7F56, 0xFF79ECC3); // Emerald
      case StockStatus.lowStock:
        return const PassColor(0xFF9A5E00, 0xFFECBF79); // Amber
      case StockStatus.outOfStock:
        return const PassColor(0xFFC2343C, 0xFFDF868B); // Red
    }
  }

  Color get backgroundColor {
    switch (this) {
      case StockStatus.notConfigured:
        return VendorColors.surfaceSubtle;
      case StockStatus.inStock:
        return const PassColor(0xFFE2F5EC, 0xFF21332B);
      case StockStatus.lowStock:
        return VendorColors.lightOrange;
      case StockStatus.outOfStock:
        return const PassColor(0xFFFDEAEA, 0xFF391B1B);
    }
  }
}

enum StockAdjustmentType { add, reduce, set }

extension StockAdjustmentTypeExtension on StockAdjustmentType {
  String get label {
    switch (this) {
      case StockAdjustmentType.add:
        return 'Add Stock';
      case StockAdjustmentType.reduce:
        return 'Reduce Stock';
      case StockAdjustmentType.set:
        return 'Set Stock';
    }
  }
}

class StockAdjustmentDraft {
  final String id;
  final String productId;
  final StockAdjustmentType adjustmentType;
  final int? previousQuantity;
  final int newQuantity;
  final int changeAmount;
  final String reason;
  final String? notes;
  final DateTime timestamp;

  const StockAdjustmentDraft({
    required this.id,
    required this.productId,
    required this.adjustmentType,
    this.previousQuantity,
    required this.newQuantity,
    required this.changeAmount,
    required this.reason,
    this.notes,
    required this.timestamp,
  });
}

extension ProductDraftStatusExtension on ProductDraftStatus {
  String get label {
    switch (this) {
      case ProductDraftStatus.draft:
        return 'Draft Only';
      case ProductDraftStatus.inactive:
        return 'Inactive (Draft)';
    }
  }

  Color get color {
    switch (this) {
      case ProductDraftStatus.draft:
        return const PassColor(0xFF9A5E00, 0xFFECBF79); // Amber
      case ProductDraftStatus.inactive:
        return VendorColors.secondaryText; // Gray
    }
  }

  Color get backgroundColor {
    switch (this) {
      case ProductDraftStatus.draft:
        return VendorColors.lightOrange;
      case ProductDraftStatus.inactive:
        return VendorColors.surfaceSubtle;
    }
  }
}

enum ProductUnit { piece, kg, gram, litre, pack, box, other }

extension ProductUnitExtension on ProductUnit {
  String get label {
    switch (this) {
      case ProductUnit.piece:
        return 'Piece';
      case ProductUnit.kg:
        return 'Kg';
      case ProductUnit.gram:
        return 'Gram';
      case ProductUnit.litre:
        return 'Litre';
      case ProductUnit.pack:
        return 'Pack';
      case ProductUnit.box:
        return 'Box';
      case ProductUnit.other:
        return 'Other';
    }
  }
}

class ProductCategoryDraft {
  final String id;
  final String name;
  final String? description;
  final IconData icon;

  const ProductCategoryDraft({
    required this.id,
    required this.name,
    this.description,
    this.icon = LucideIcons.layoutGrid,
  });

  ProductCategoryDraft copyWith({
    String? id,
    String? name,
    String? description,
    IconData? icon,
  }) {
    return ProductCategoryDraft(
      id: id ?? this.id,
      name: name ?? this.name,
      description: description ?? this.description,
      icon: icon ?? this.icon,
    );
  }

  static List<ProductCategoryDraft> defaultCategories() {
    return const [
      ProductCategoryDraft(
        id: 'cat_1',
        name: 'Grocery & Daily Needs',
        description: 'Packaged foods, staples, dairy & essentials',
        icon: LucideIcons.shoppingCart,
      ),
      ProductCategoryDraft(
        id: 'cat_2',
        name: 'Fashion & Clothing',
        description: 'Men, women, kids wear & apparel',
        icon: LucideIcons.shirt,
      ),
      ProductCategoryDraft(
        id: 'cat_3',
        name: 'Electronics',
        description: 'Home appliances, smart gadgets & audio',
        icon: LucideIcons.monitorSmartphone,
      ),
      ProductCategoryDraft(
        id: 'cat_4',
        name: 'Mobile Accessories',
        description: 'Cases, chargers, cables & screen guards',
        icon: LucideIcons.smartphone,
      ),
      ProductCategoryDraft(
        id: 'cat_5',
        name: 'Beauty & Personal Care',
        description: 'Skincare, cosmetics, perfumes & hygiene',
        icon: LucideIcons.flower,
      ),
      ProductCategoryDraft(
        id: 'cat_6',
        name: 'Pharmacy & Healthcare',
        description: 'OTC wellness products & first aid items',
        icon: Icons.medical_services_rounded,
      ),
      ProductCategoryDraft(
        id: 'cat_7',
        name: 'Home & Furniture',
        description: 'Decor, kitchenware, bedding & furniture',
        icon: Icons.chair_rounded,
      ),
      ProductCategoryDraft(
        id: 'cat_8',
        name: 'Food & Bakery',
        description: 'Breads, cakes, savories & packaged treats',
        icon: LucideIcons.croissant,
      ),
      ProductCategoryDraft(
        id: 'cat_9',
        name: 'Sports & Fitness',
        description: 'Athletic equipment, gym gear & apparel',
        icon: Icons.fitness_center_rounded,
      ),
      ProductCategoryDraft(
        id: 'cat_10',
        name: 'Other',
        description: 'General retail & miscellaneous products',
        icon: Icons.more_horiz_rounded,
      ),
    ];
  }
}

class VendorProductDraft {
  final String id;
  final String productName;
  final String description;
  final String categoryName;
  final String? brandName;
  final double sellingPrice;
  final double? mrp;
  final ProductUnit unit;
  final String? variants;
  final String? imagePath;
  final bool isAvailable;
  final ProductDraftStatus draftStatus;
  final DateTime createdAt;
  final DateTime updatedAt;

  // Batch 08 Inventory Attributes (Local in-memory draft state)
  final int? stockQuantity; // null means Not Configured; 0 means Out of Stock
  final int? reorderThreshold;
  final double? costPrice;
  final List<StockAdjustmentDraft> adjustmentHistory;

  const VendorProductDraft({
    required this.id,
    required this.productName,
    required this.description,
    required this.categoryName,
    this.brandName,
    required this.sellingPrice,
    this.mrp,
    this.unit = ProductUnit.piece,
    this.variants,
    this.imagePath,
    this.isAvailable = true,
    this.draftStatus = ProductDraftStatus.draft,
    required this.createdAt,
    required this.updatedAt,
    this.stockQuantity,
    this.reorderThreshold,
    this.costPrice,
    this.adjustmentHistory = const [],
  });

  bool get isStockConfigured => stockQuantity != null;

  StockStatus get stockStatus {
    if (stockQuantity == null) {
      return StockStatus.notConfigured;
    }
    if (stockQuantity! <= 0) {
      return StockStatus.outOfStock;
    }
    if (reorderThreshold != null && stockQuantity! <= reorderThreshold!) {
      return StockStatus.lowStock;
    }
    return StockStatus.inStock;
  }

  double? get discountPercentage {
    if (mrp != null && mrp! > sellingPrice && mrp! > 0) {
      return ((mrp! - sellingPrice) / mrp!) * 100;
    }
    return null;
  }

  double? get estimatedMarginAmount {
    if (costPrice != null && sellingPrice > 0) {
      return sellingPrice - costPrice!;
    }
    return null;
  }

  double? get estimatedMarginPercentage {
    if (costPrice != null && sellingPrice > 0) {
      return ((sellingPrice - costPrice!) / sellingPrice) * 100;
    }
    return null;
  }

  VendorProductDraft copyWith({
    String? id,
    String? productName,
    String? description,
    String? categoryName,
    String? brandName,
    double? sellingPrice,
    double? mrp,
    ProductUnit? unit,
    String? variants,
    String? imagePath,
    bool? isAvailable,
    ProductDraftStatus? draftStatus,
    DateTime? createdAt,
    DateTime? updatedAt,
    int? stockQuantity,
    bool setStockNull = false,
    int? reorderThreshold,
    bool setThresholdNull = false,
    double? costPrice,
    bool setCostPriceNull = false,
    List<StockAdjustmentDraft>? adjustmentHistory,
  }) {
    return VendorProductDraft(
      id: id ?? this.id,
      productName: productName ?? this.productName,
      description: description ?? this.description,
      categoryName: categoryName ?? this.categoryName,
      brandName: brandName ?? this.brandName,
      sellingPrice: sellingPrice ?? this.sellingPrice,
      mrp: mrp ?? this.mrp,
      unit: unit ?? this.unit,
      variants: variants ?? this.variants,
      imagePath: imagePath ?? this.imagePath,
      isAvailable: isAvailable ?? this.isAvailable,
      draftStatus: draftStatus ?? this.draftStatus,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      stockQuantity: setStockNull
          ? null
          : (stockQuantity ?? this.stockQuantity),
      reorderThreshold: setThresholdNull
          ? null
          : (reorderThreshold ?? this.reorderThreshold),
      costPrice: setCostPriceNull ? null : (costPrice ?? this.costPrice),
      adjustmentHistory: adjustmentHistory ?? this.adjustmentHistory,
    );
  }
}
