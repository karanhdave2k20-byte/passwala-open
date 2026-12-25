import 'package:passwala_vendor/core/theme/pass_theme.dart';
import 'package:passwala_vendor/core/theme/vendor_colors.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

enum TicketOrderStatus { pending, confirmed, cancelled, refunded }

extension TicketOrderStatusExtension on TicketOrderStatus {
  String get label {
    switch (this) {
      case TicketOrderStatus.pending:
        return 'Pending';
      case TicketOrderStatus.confirmed:
        return 'Confirmed';
      case TicketOrderStatus.cancelled:
        return 'Cancelled';
      case TicketOrderStatus.refunded:
        return 'Refunded';
    }
  }

  Color get color {
    switch (this) {
      case TicketOrderStatus.pending:
        return const PassColor(0xFF9A5E00, 0xFFECBF79); // Amber
      case TicketOrderStatus.confirmed:
        return const PassColor(0xFF0B7F56, 0xFF79ECC3); // Emerald
      case TicketOrderStatus.cancelled:
        return VendorColors.secondaryText; // Gray
      case TicketOrderStatus.refunded:
        return const PassColor(0xFFC2343C, 0xFFDF868B); // Red
    }
  }

  IconData get icon {
    switch (this) {
      case TicketOrderStatus.pending:
        return LucideIcons.hourglass;
      case TicketOrderStatus.confirmed:
        return Icons.check_circle_outline_rounded;
      case TicketOrderStatus.cancelled:
        return LucideIcons.circleX;
      case TicketOrderStatus.refunded:
        return LucideIcons.rotateCcw;
    }
  }
}

class TicketOrderTimelineEvent {
  final String title;
  final String description;
  final DateTime timestamp;
  final IconData icon;

  const TicketOrderTimelineEvent({
    required this.title,
    required this.description,
    required this.timestamp,
    required this.icon,
  });
}

class VendorTicketOrder {
  final String id;
  final String orderReference;
  final String eventId;
  final String eventTitle;
  final String ticketCategoryId;
  final String ticketCategoryName;
  final int quantity;
  final double unitPrice;
  final double totalAmount;
  final TicketOrderStatus status;
  final String customerName;
  final String customerPhone;
  final String? customerEmail;
  final String paymentStatus;
  final String? cancellationReason;
  final String? refundReason;
  final String? internalNotes;
  final List<TicketOrderTimelineEvent> timeline;
  final DateTime createdAt;
  final DateTime? updatedAt;

  const VendorTicketOrder({
    required this.id,
    required this.orderReference,
    required this.eventId,
    required this.eventTitle,
    required this.ticketCategoryId,
    required this.ticketCategoryName,
    required this.quantity,
    required this.unitPrice,
    required this.totalAmount,
    this.status = TicketOrderStatus.confirmed,
    required this.customerName,
    required this.customerPhone,
    this.customerEmail,
    this.paymentStatus = 'Paid',
    this.cancellationReason,
    this.refundReason,
    this.internalNotes,
    this.timeline = const [],
    required this.createdAt,
    this.updatedAt,
  });

  VendorTicketOrder copyWith({
    String? id,
    String? orderReference,
    String? eventId,
    String? eventTitle,
    String? ticketCategoryId,
    String? ticketCategoryName,
    int? quantity,
    double? unitPrice,
    double? totalAmount,
    TicketOrderStatus? status,
    String? customerName,
    String? customerPhone,
    String? customerEmail,
    String? paymentStatus,
    String? cancellationReason,
    String? refundReason,
    String? internalNotes,
    List<TicketOrderTimelineEvent>? timeline,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return VendorTicketOrder(
      id: id ?? this.id,
      orderReference: orderReference ?? this.orderReference,
      eventId: eventId ?? this.eventId,
      eventTitle: eventTitle ?? this.eventTitle,
      ticketCategoryId: ticketCategoryId ?? this.ticketCategoryId,
      ticketCategoryName: ticketCategoryName ?? this.ticketCategoryName,
      quantity: quantity ?? this.quantity,
      unitPrice: unitPrice ?? this.unitPrice,
      totalAmount: totalAmount ?? this.totalAmount,
      status: status ?? this.status,
      customerName: customerName ?? this.customerName,
      customerPhone: customerPhone ?? this.customerPhone,
      customerEmail: customerEmail ?? this.customerEmail,
      paymentStatus: paymentStatus ?? this.paymentStatus,
      cancellationReason: cancellationReason ?? this.cancellationReason,
      refundReason: refundReason ?? this.refundReason,
      internalNotes: internalNotes ?? this.internalNotes,
      timeline: timeline ?? this.timeline,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
