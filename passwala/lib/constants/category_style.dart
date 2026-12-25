import 'package:passwala/theme/pass_theme.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// One look per category: its own icon, and the colour of its module
/// (Passwala AQUA: Shops amber, Services green, Events violet), so
/// the app stays one calm system instead of a rainbow of tiles.
class CategoryStyle {
  final IconData icon;
  final Color color;

  const CategoryStyle(this.icon, this.color);

  /// Light background for the icon tile.
  Color get tint => color.withValues(alpha: 0.12);

  /// Two-colour gradient for bigger cards.
  List<Color> get gradient => [
    Color.lerp(color, Colors.white, 0.84)!,
    Color.lerp(color, Colors.white, 0.68)!,
  ];

  static const _fallback = CategoryStyle(
    LucideIcons.layoutGrid,
    PassColor(0xFF6549C8, 0xFF9C8ADB),
  );

  // Keys are matched against the lower-cased name: the first key the name
  // contains wins, so put the more specific words first.
  static const List<MapEntry<String, CategoryStyle>> _styles = [
    // Shops
    MapEntry(
      'grocery',
      CategoryStyle(LucideIcons.shoppingCart, PassColor(0xFFA8560F, 0xFFECAE79)),
    ),
    MapEntry(
      'food',
      CategoryStyle(Icons.lunch_dining_rounded, PassColor(0xFFA8560F, 0xFFECAE79)),
    ),
    MapEntry(
      'fashion',
      CategoryStyle(LucideIcons.shirt, PassColor(0xFFA8560F, 0xFFECAE79)),
    ),
    MapEntry(
      'electronic',
      CategoryStyle(Icons.devices_other_rounded, PassColor(0xFFA8560F, 0xFFECAE79)),
    ),
    MapEntry(
      'pharmacy',
      CategoryStyle(Icons.medication_rounded, PassColor(0xFFA8560F, 0xFFECAE79)),
    ),
    MapEntry(
      'medical',
      CategoryStyle(Icons.medication_rounded, PassColor(0xFFA8560F, 0xFFECAE79)),
    ),
    MapEntry(
      'bakery',
      CategoryStyle(LucideIcons.croissant, PassColor(0xFFA8560F, 0xFFECAE79)),
    ),
    MapEntry(
      'stationery',
      CategoryStyle(Icons.menu_book_rounded, PassColor(0xFFA8560F, 0xFFECAE79)),
    ),
    MapEntry(
      'hardware',
      CategoryStyle(Icons.hardware_rounded, PassColor(0xFFA8560F, 0xFFECAE79)),
    ),
    // Services
    MapEntry(
      'cleaning',
      CategoryStyle(Icons.cleaning_services_rounded, PassColor(0xFF0B7F56, 0xFF79ECC3)),
    ),
    MapEntry('ac', CategoryStyle(Icons.ac_unit_rounded, PassColor(0xFF0B7F56, 0xFF79ECC3))),
    MapEntry('plumb', CategoryStyle(Icons.plumbing_rounded, PassColor(0xFF0B7F56, 0xFF79ECC3))),
    MapEntry(
      'electric',
      CategoryStyle(Icons.electrical_services_rounded, PassColor(0xFF0B7F56, 0xFF79ECC3)),
    ),
    MapEntry(
      'mobile',
      CategoryStyle(LucideIcons.smartphone, PassColor(0xFF0B7F56, 0xFF79ECC3)),
    ),
    MapEntry('beauty', CategoryStyle(LucideIcons.flower, PassColor(0xFF0B7F56, 0xFF79ECC3))),
    MapEntry(
      'salon',
      CategoryStyle(Icons.content_cut_rounded, PassColor(0xFF0B7F56, 0xFF79ECC3)),
    ),
    MapEntry(
      'carpent',
      CategoryStyle(Icons.carpenter_rounded, PassColor(0xFF0B7F56, 0xFF79ECC3)),
    ),
    MapEntry(
      'paint',
      CategoryStyle(Icons.format_paint_rounded, PassColor(0xFF0B7F56, 0xFF79ECC3)),
    ),
    MapEntry(
      'pest',
      CategoryStyle(Icons.pest_control_rounded, PassColor(0xFF0B7F56, 0xFF79ECC3)),
    ),
    MapEntry(
      'repair',
      CategoryStyle(Icons.build_circle_rounded, PassColor(0xFF0B7F56, 0xFF79ECC3)),
    ),
    // Events
    MapEntry(
      'music',
      CategoryStyle(Icons.queue_music_rounded, PassColor(0xFF6549C8, 0xFF9C8ADB)),
    ),
    MapEntry(
      'concert',
      CategoryStyle(Icons.queue_music_rounded, PassColor(0xFF6549C8, 0xFF9C8ADB)),
    ),
    MapEntry(
      'festival',
      CategoryStyle(LucideIcons.partyPopper, PassColor(0xFF6549C8, 0xFF9C8ADB)),
    ),
    MapEntry(
      'comedy',
      CategoryStyle(LucideIcons.drama, PassColor(0xFF6549C8, 0xFF9C8ADB)),
    ),
    MapEntry(
      'sport',
      CategoryStyle(Icons.sports_cricket_rounded, PassColor(0xFF6549C8, 0xFF9C8ADB)),
    ),
    MapEntry(
      'workshop',
      CategoryStyle(LucideIcons.graduationCap, PassColor(0xFF6549C8, 0xFF9C8ADB)),
    ),
    MapEntry(
      'event',
      CategoryStyle(LucideIcons.ticket, PassColor(0xFF6549C8, 0xFF9C8ADB)),
    ),
    // Bookings
    MapEntry(
      'shop_order',
      CategoryStyle(LucideIcons.shoppingBag, PassColor(0xFFA8560F, 0xFFECAE79)),
    ),
    MapEntry(
      'order',
      CategoryStyle(LucideIcons.shoppingBag, PassColor(0xFFA8560F, 0xFFECAE79)),
    ),
    MapEntry(
      'service',
      CategoryStyle(LucideIcons.wrench, PassColor(0xFF0B7F56, 0xFF79ECC3)),
    ),
    MapEntry(
      'ride',
      CategoryStyle(Icons.local_taxi_rounded, PassColor(0xFF9A5E00, 0xFFECBF79)),
    ),
    MapEntry(
      'movie',
      CategoryStyle(LucideIcons.clapperboard, PassColor(0xFFB92E63, 0xFFE184A8)),
    ),
    MapEntry(
      'community',
      CategoryStyle(LucideIcons.users, PassColor(0xFF0A7480, 0xFF79E0EC)),
    ),
    // Generic
    MapEntry('more', CategoryStyle(LucideIcons.layoutGrid, PassColor(0xFF545D6B, 0xFFA9B0BC))),
    MapEntry(
      'other',
      CategoryStyle(LucideIcons.store, PassColor(0xFF6549C8, 0xFF9C8ADB)),
    ),
  ];

  static CategoryStyle of(String? name) {
    final n = (name ?? '').toLowerCase().replaceAll('\n', ' ');
    if (n.isEmpty) return _fallback;
    for (final e in _styles) {
      // "ac" must be a whole word (not inside "practice", "space"...).
      final hit = e.key == 'ac'
          ? RegExp(r'\bac\b').hasMatch(n)
          : n.contains(e.key);
      if (hit) return e.value;
    }
    return _fallback;
  }
}
