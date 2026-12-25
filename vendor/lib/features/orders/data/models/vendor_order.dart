import 'package:passwala_vendor/core/theme/pass_theme.dart';
import 'package:passwala_vendor/core/theme/vendor_colors.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

enum OrderStatus { newOrder, accepted, preparing, ready, completed, cancelled }

extension OrderStatusExtension on OrderStatus {
  String get label {
    switch (this) {
      case OrderStatus.newOrder:
        return 'New';
      case OrderStatus.accepted:
        return 'Accepted';
      case OrderStatus.preparing:
        return 'Preparing';
      case OrderStatus.ready:
        return 'Ready for Handover';
      case OrderStatus.completed:
        return 'Completed';
      case OrderStatus.cancelled:
        return 'Cancelled';
    }
  }

  Color get color {
    switch (this) {
      case OrderStatus.newOrder:
        return VendorColors.primaryOrange; // Blue
      case OrderStatus.accepted:
        return VendorColors.primaryOrange; // Purple
      case OrderStatus.preparing:
        return const PassColor(0xFF9A5E00, 0xFFECBF79); // Amber
      case OrderStatus.ready:
        return VendorColors.primaryOrange; // Brand Orange
      case OrderStatus.completed:
        return const PassColor(0xFF0B7F56, 0xFF79ECC3); // Green
      case OrderStatus.cancelled:
        return const PassColor(0xFFC2343C, 0xFFDF868B); // Red
    }
  }

  Color get backgroundColor {
    switch (this) {
      case OrderStatus.newOrder:
        return VendorColors.lightOrange;
      case OrderStatus.accepted:
        return VendorColors.lightOrange;
      case OrderStatus.preparing:
        return VendorColors.lightOrange;
      case OrderStatus.ready:
        return VendorColors.lightOrange;
      case OrderStatus.completed:
        return const PassColor(0xFFE2F5EC, 0xFF21332B);
      case OrderStatus.cancelled:
        return const PassColor(0xFFFDEAEA, 0xFF391B1B);
    }
  }
}

enum OrderPaymentStatus { pending, paid, refunded, failed }

extension OrderPaymentStatusExtension on OrderPaymentStatus {
  String get label {
    switch (this) {
      case OrderPaymentStatus.pending:
        return 'Payment Pending';
      case OrderPaymentStatus.paid:
        return 'Paid';
      case OrderPaymentStatus.refunded:
        return 'Refunded';
      case OrderPaymentStatus.failed:
        return 'Failed';
    }
  }

  Color get color {
    switch (this) {
      case OrderPaymentStatus.pending:
        return const PassColor(0xFF9A5E00, 0xFFECBF79);
      case OrderPaymentStatus.paid:
        return const PassColor(0xFF0B7F56, 0xFF79ECC3);
      case OrderPaymentStatus.refunded:
        return VendorColors.secondaryText;
      case OrderPaymentStatus.failed:
        return const PassColor(0xFFC2343C, 0xFFDF868B);
    }
  }
}

enum OrderFulfillmentMethod { storePickup, localDelivery }

extension OrderFulfillmentMethodExtension on OrderFulfillmentMethod {
  String get label {
    switch (this) {
      case OrderFulfillmentMethod.storePickup:
        return 'Customer Pickup';
      case OrderFulfillmentMethod.localDelivery:
        return 'Local Delivery';
    }
  }

  IconData get icon {
    switch (this) {
      case OrderFulfillmentMethod.storePickup:
        return LucideIcons.store;
      case OrderFulfillmentMethod.localDelivery:
        return LucideIcons.bike;
    }
  }
}

enum OrderPreparationStatus { notStarted, inProgress, ready }

extension OrderPreparationStatusExtension on OrderPreparationStatus {
  String get label {
    switch (this) {
      case OrderPreparationStatus.notStarted:
        return 'Not Started';
      case OrderPreparationStatus.inProgress:
        return 'In Progress';
      case OrderPreparationStatus.ready:
        return 'Ready for Handover';
    }
  }

  Color get color {
    switch (this) {
      case OrderPreparationStatus.notStarted:
        return VendorColors.secondaryText;
      case OrderPreparationStatus.inProgress:
        return const PassColor(0xFF9A5E00, 0xFFECBF79);
      case OrderPreparationStatus.ready:
        return const PassColor(0xFF0B7F56, 0xFF79ECC3);
    }
  }
}

enum OrderRejectionReason {
  itemUnavailable,
  storeClosed,
  incorrectOrderDetails,
  operationalIssue,
  other,
}

extension OrderRejectionReasonExtension on OrderRejectionReason {
  String get label {
    switch (this) {
      case OrderRejectionReason.itemUnavailable:
        return 'Item Unavailable';
      case OrderRejectionReason.storeClosed:
        return 'Store Closed';
      case OrderRejectionReason.incorrectOrderDetails:
        return 'Incorrect Order Details';
      case OrderRejectionReason.operationalIssue:
        return 'Operational Issue';
      case OrderRejectionReason.other:
        return 'Other';
    }
  }
}

class VendorOrderItem {
  final String productId;
  final String productName;
  final int quantity;
  final double unitPrice;
  final String unitLabel;
  final bool isPrepared;

  const VendorOrderItem({
    required this.productId,
    required this.productName,
    required this.quantity,
    required this.unitPrice,
    this.unitLabel = 'Piece',
    this.isPrepared = false,
  });

  double get totalPrice => quantity * unitPrice;

  VendorOrderItem copyWith({
    String? productId,
    String? productName,
    int? quantity,
    double? unitPrice,
    String? unitLabel,
    bool? isPrepared,
  }) {
    return VendorOrderItem(
      productId: productId ?? this.productId,
      productName: productName ?? this.productName,
      quantity: quantity ?? this.quantity,
      unitPrice: unitPrice ?? this.unitPrice,
      unitLabel: unitLabel ?? this.unitLabel,
      isPrepared: isPrepared ?? this.isPrepared,
    );
  }
}

class VendorOrder {
  final String id;
  final String customerId;
  final String customerName;
  final String? customerPhone;
  final List<VendorOrderItem> items;
  final OrderStatus status;
  final OrderPaymentStatus paymentStatus;
  final String paymentMethod;
  final OrderFulfillmentMethod fulfillmentMethod;
  final String? deliveryAddress;
  final double taxAmount;
  final double deliveryFee;
  final String? rejectionReason;
  final String? vendorNotes;
  final String? preparationNotes;
  final String? handoverNotes;
  final int? estimatedPrepMinutes;
  final OrderPreparationStatus preparationStatus;
  final DateTime createdAt;
  final DateTime updatedAt;

  const VendorOrder({
    required this.id,
    required this.customerId,
    required this.customerName,
    this.customerPhone,
    required this.items,
    this.status = OrderStatus.newOrder,
    this.paymentStatus = OrderPaymentStatus.pending,
    this.paymentMethod = 'UPI',
    this.fulfillmentMethod = OrderFulfillmentMethod.storePickup,
    this.deliveryAddress,
    this.taxAmount = 0.0,
    this.deliveryFee = 0.0,
    this.rejectionReason,
    this.vendorNotes,
    this.preparationNotes,
    this.handoverNotes,
    this.estimatedPrepMinutes,
    this.preparationStatus = OrderPreparationStatus.notStarted,
    required this.createdAt,
    required this.updatedAt,
  });

  double get itemsSubtotal =>
      items.fold(0.0, (sum, item) => sum + item.totalPrice);
  double get totalAmount => itemsSubtotal + taxAmount + deliveryFee;
  int get totalItemCount => items.fold(0, (sum, item) => sum + item.quantity);

  VendorOrder copyWith({
    String? id,
    String? customerId,
    String? customerName,
    String? customerPhone,
    List<VendorOrderItem>? items,
    OrderStatus? status,
    OrderPaymentStatus? paymentStatus,
    String? paymentMethod,
    OrderFulfillmentMethod? fulfillmentMethod,
    String? deliveryAddress,
    double? taxAmount,
    double? deliveryFee,
    String? rejectionReason,
    String? vendorNotes,
    String? preparationNotes,
    String? handoverNotes,
    int? estimatedPrepMinutes,
    OrderPreparationStatus? preparationStatus,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return VendorOrder(
      id: id ?? this.id,
      customerId: customerId ?? this.customerId,
      customerName: customerName ?? this.customerName,
      customerPhone: customerPhone ?? this.customerPhone,
      items: items ?? this.items,
      status: status ?? this.status,
      paymentStatus: paymentStatus ?? this.paymentStatus,
      paymentMethod: paymentMethod ?? this.paymentMethod,
      fulfillmentMethod: fulfillmentMethod ?? this.fulfillmentMethod,
      deliveryAddress: deliveryAddress ?? this.deliveryAddress,
      taxAmount: taxAmount ?? this.taxAmount,
      deliveryFee: deliveryFee ?? this.deliveryFee,
      rejectionReason: rejectionReason ?? this.rejectionReason,
      vendorNotes: vendorNotes ?? this.vendorNotes,
      preparationNotes: preparationNotes ?? this.preparationNotes,
      handoverNotes: handoverNotes ?? this.handoverNotes,
      estimatedPrepMinutes: estimatedPrepMinutes ?? this.estimatedPrepMinutes,
      preparationStatus: preparationStatus ?? this.preparationStatus,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
