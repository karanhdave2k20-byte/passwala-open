import 'package:flutter/material.dart';
import '../../../../core/theme/vendor_colors.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Categories of vendor notifications.
enum NotificationCategory {
  all,
  orders,
  appointments,
  events,
  payments,
  account,
  system,
}

extension NotificationCategoryExtension on NotificationCategory {
  String get label {
    switch (this) {
      case NotificationCategory.all:
        return 'All';
      case NotificationCategory.orders:
        return 'Orders';
      case NotificationCategory.appointments:
        return 'Appointments';
      case NotificationCategory.events:
        return 'Events';
      case NotificationCategory.payments:
        return 'Payments';
      case NotificationCategory.account:
        return 'Account';
      case NotificationCategory.system:
        return 'System';
    }
  }

  IconData get icon {
    switch (this) {
      case NotificationCategory.all:
        return LucideIcons.bell;
      case NotificationCategory.orders:
        return LucideIcons.receipt;
      case NotificationCategory.appointments:
        return LucideIcons.calendarDays;
      case NotificationCategory.events:
        return LucideIcons.partyPopper;
      case NotificationCategory.payments:
        return LucideIcons.wallet;
      case NotificationCategory.account:
        return LucideIcons.shieldCheck;
      case NotificationCategory.system:
        return LucideIcons.info;
    }
  }

  Color get color {
    switch (this) {
      case NotificationCategory.all:
        return VendorColors.secondaryText;
      case NotificationCategory.orders:
        return VendorColors.primaryOrange;
      case NotificationCategory.appointments:
        return VendorColors.primaryOrange;
      case NotificationCategory.events:
        return VendorColors.primaryOrange;
      case NotificationCategory.payments:
        return VendorColors.success;
      case NotificationCategory.account:
        return VendorColors.primaryOrange;
      case NotificationCategory.system:
        return VendorColors.secondaryText;
    }
  }
}

/// Represents a single notification item in the notification center.
class VendorNotificationItem {
  final String id;
  final NotificationCategory category;
  final String title;
  final String body;
  final DateTime timestamp;
  final bool isRead;
  final String? actionRoute;

  const VendorNotificationItem({
    required this.id,
    required this.category,
    required this.title,
    required this.body,
    required this.timestamp,
    this.isRead = false,
    this.actionRoute,
  });

  VendorNotificationItem copyWith({
    String? id,
    NotificationCategory? category,
    String? title,
    String? body,
    DateTime? timestamp,
    bool? isRead,
    String? actionRoute,
  }) {
    return VendorNotificationItem(
      id: id ?? this.id,
      category: category ?? this.category,
      title: title ?? this.title,
      body: body ?? this.body,
      timestamp: timestamp ?? this.timestamp,
      isRead: isRead ?? this.isRead,
      actionRoute: actionRoute ?? this.actionRoute,
    );
  }
}
