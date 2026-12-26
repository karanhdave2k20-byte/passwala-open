import 'package:passwala_vendor/core/theme/pass_theme.dart';
import 'package:passwala_vendor/core/theme/vendor_colors.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

enum TransactionType {
  orderEarnings,
  eventTicketEarnings,
  serviceEarnings,
  refund,
  platformFee,
  payout,
}

extension TransactionTypeExtension on TransactionType {
  String get label {
    switch (this) {
      case TransactionType.orderEarnings:
        return 'Retail Order Earnings';
      case TransactionType.eventTicketEarnings:
        return 'Event Ticket Earnings';
      case TransactionType.serviceEarnings:
        return 'Service Booking Earnings';
      case TransactionType.refund:
        return 'Customer Refund';
      case TransactionType.platformFee:
        return 'Platform Commission';
      case TransactionType.payout:
        return 'Withdrawal to UPI';
    }
  }

  bool get isCredit {
    switch (this) {
      case TransactionType.orderEarnings:
      case TransactionType.eventTicketEarnings:
      case TransactionType.serviceEarnings:
        return true;
      case TransactionType.refund:
      case TransactionType.platformFee:
      case TransactionType.payout:
        return false;
    }
  }

  IconData get icon {
    switch (this) {
      case TransactionType.orderEarnings:
        return LucideIcons.shoppingBag;
      case TransactionType.eventTicketEarnings:
        return LucideIcons.ticket;
      case TransactionType.serviceEarnings:
        return LucideIcons.hammer;
      case TransactionType.refund:
        return LucideIcons.rotateCcw;
      case TransactionType.platformFee:
        return LucideIcons.percent;
      case TransactionType.payout:
        return LucideIcons.landmark;
    }
  }
}

enum TransactionStatus { pending, completed, processing, failed }

extension TransactionStatusExtension on TransactionStatus {
  String get label {
    switch (this) {
      case TransactionStatus.pending:
        return 'Pending Settlement';
      case TransactionStatus.completed:
        return 'Completed';
      case TransactionStatus.processing:
        return 'Processing';
      case TransactionStatus.failed:
        return 'Failed';
    }
  }

  Color get color {
    switch (this) {
      case TransactionStatus.pending:
        return const PassColor(0xFF9A5E00, 0xFFECBF79); // Amber
      case TransactionStatus.completed:
        return const PassColor(0xFF0B7F56, 0xFF79ECC3); // Emerald
      case TransactionStatus.processing:
        return VendorColors.primaryOrange; // Blue
      case TransactionStatus.failed:
        return const PassColor(0xFFC2343C, 0xFFDF868B); // Red
    }
  }
}

class TransactionTimelineEvent {
  final String title;
  final String description;
  final DateTime timestamp;
  final IconData icon;

  const TransactionTimelineEvent({
    required this.title,
    required this.description,
    required this.timestamp,
    required this.icon,
  });
}

class VendorTransaction {
  final String id;
  final String referenceId;
  final TransactionType type;
  final TransactionStatus status;
  final double amount;
  final DateTime timestamp;
  final String? relatedReference;
  final String? notes;
  final List<TransactionTimelineEvent> timeline;

  const VendorTransaction({
    required this.id,
    required this.referenceId,
    required this.type,
    required this.status,
    required this.amount,
    required this.timestamp,
    this.relatedReference,
    this.notes,
    this.timeline = const [],
  });

  VendorTransaction copyWith({
    String? id,
    String? referenceId,
    TransactionType? type,
    TransactionStatus? status,
    double? amount,
    DateTime? timestamp,
    String? relatedReference,
    String? notes,
    List<TransactionTimelineEvent>? timeline,
  }) {
    return VendorTransaction(
      id: id ?? this.id,
      referenceId: referenceId ?? this.referenceId,
      type: type ?? this.type,
      status: status ?? this.status,
      amount: amount ?? this.amount,
      timestamp: timestamp ?? this.timestamp,
      relatedReference: relatedReference ?? this.relatedReference,
      notes: notes ?? this.notes,
      timeline: timeline ?? this.timeline,
    );
  }
}
