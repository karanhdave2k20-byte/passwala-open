import 'package:flutter/material.dart';
import '../constants/feature_flags.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Notification Category Item Specification
class NotificationCategoryItem {
  final String keyName;
  final String label;
  final IconData icon;

  const NotificationCategoryItem({
    required this.keyName,
    required this.label,
    required this.icon,
  });

  static const List<NotificationCategoryItem> categories = [
    NotificationCategoryItem(
      keyName: 'orders',
      label: 'Orders',
      icon: LucideIcons.shoppingBag,
    ),
    NotificationCategoryItem(
      keyName: 'services',
      label: 'Services',
      icon: LucideIcons.wrench,
    ),
    if (FeatureFlags.showRides)
      NotificationCategoryItem(
        keyName: 'rides',
        label: 'Rides',
        icon: LucideIcons.car,
      ),
    if (FeatureFlags.showCommunity)
      NotificationCategoryItem(
        keyName: 'community',
        label: 'Community',
        icon: LucideIcons.users,
      ),
    NotificationCategoryItem(
      keyName: 'events',
      label: 'Events',
      icon: LucideIcons.partyPopper,
    ),
    if (FeatureFlags.showMovies)
      NotificationCategoryItem(
        keyName: 'movies',
        label: 'Movies',
        icon: LucideIcons.clapperboard,
      ),
    NotificationCategoryItem(
      keyName: 'offers',
      label: 'Offers',
      icon: LucideIcons.tag,
    ),
  ];

  static NotificationCategoryItem getByKey(String key) {
    return categories.firstWhere(
      (c) => c.keyName.toLowerCase() == key.toLowerCase(),
      orElse: () => const NotificationCategoryItem(
        keyName: 'general',
        label: 'General',
        icon: Icons.notifications_outlined,
      ),
    );
  }
}

/// Notification Data Model (Frontend Memory Only)
class NotificationModel {
  final String id;
  final String title;
  final String description;
  final String category; // 'orders', 'services', 'rides', etc.
  final DateTime? timestamp;
  final bool isRead;
  final String? referenceInfo;
  final String? actionRoute;
  final String? actionLabel;

  const NotificationModel({
    required this.id,
    required this.title,
    required this.description,
    required this.category,
    this.timestamp,
    this.isRead = false,
    this.referenceInfo,
    this.actionRoute,
    this.actionLabel,
  });

  NotificationCategoryItem get categoryItem =>
      NotificationCategoryItem.getByKey(category);

  NotificationModel copyWith({
    String? id,
    String? title,
    String? description,
    String? category,
    DateTime? timestamp,
    bool? isRead,
    String? referenceInfo,
    String? actionRoute,
    String? actionLabel,
  }) {
    return NotificationModel(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      category: category ?? this.category,
      timestamp: timestamp ?? this.timestamp,
      isRead: isRead ?? this.isRead,
      referenceInfo: referenceInfo ?? this.referenceInfo,
      actionRoute: actionRoute ?? this.actionRoute,
      actionLabel: actionLabel ?? this.actionLabel,
    );
  }
}

/// In-Memory Notification Preferences Model
class NotificationPreferencesModel {
  final bool masterEnabled;
  final Map<String, bool> pushPreferences;
  final Map<String, bool> emailPreferences;
  final bool soundEnabled;
  final bool vibrationEnabled;
  final bool quietHoursEnabled;
  final TimeOfDay quietHoursStart;
  final TimeOfDay quietHoursEnd;

  const NotificationPreferencesModel({
    this.masterEnabled = true,
    this.pushPreferences = const {
      'orders': true,
      'services': true,
      'rides': true,
      'community': true,
      'events': true,
      'movies': false,
      'offers': true,
    },
    this.emailPreferences = const {
      'orders': true,
      'services': false,
      'rides': false,
      'community': false,
      'events': false,
      'movies': false,
      'offers': false,
    },
    this.soundEnabled = true,
    this.vibrationEnabled = true,
    this.quietHoursEnabled = false,
    this.quietHoursStart = const TimeOfDay(hour: 22, minute: 0),
    this.quietHoursEnd = const TimeOfDay(hour: 7, minute: 0),
  });

  NotificationPreferencesModel copyWith({
    bool? masterEnabled,
    Map<String, bool>? pushPreferences,
    Map<String, bool>? emailPreferences,
    bool? soundEnabled,
    bool? vibrationEnabled,
    bool? quietHoursEnabled,
    TimeOfDay? quietHoursStart,
    TimeOfDay? quietHoursEnd,
  }) {
    return NotificationPreferencesModel(
      masterEnabled: masterEnabled ?? this.masterEnabled,
      pushPreferences: pushPreferences ?? this.pushPreferences,
      emailPreferences: emailPreferences ?? this.emailPreferences,
      soundEnabled: soundEnabled ?? this.soundEnabled,
      vibrationEnabled: vibrationEnabled ?? this.vibrationEnabled,
      quietHoursEnabled: quietHoursEnabled ?? this.quietHoursEnabled,
      quietHoursStart: quietHoursStart ?? this.quietHoursStart,
      quietHoursEnd: quietHoursEnd ?? this.quietHoursEnd,
    );
  }
}
