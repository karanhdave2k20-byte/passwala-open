import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import '../i18n/app_i18n.dart';
import 'package:passwala/theme/pass_fonts.dart';
import '../constants/app_colors.dart';
import '../models/movie_booking_model.dart';
import 'movie_booking_summary_screen.dart';
import '../widgets/app_bottom_nav.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Screen 86 – Movie Food & Beverage Add-ons
///
/// Features:
/// 1. Category tabs: Popcorn, Drinks, Combos, Snacks.
/// 2. Product cards with illustrative cinema concession items.
/// 3. In-memory quantity increment and decrement (quantity >= 0).
/// 4. Selected add-ons summary drawer/bar.
/// 5. Skip F&B action to proceed directly.
/// 6. Continue button navigating to Screen 87 (Movie Booking Summary).
/// 7. Strict disclaimer: preview menu, zero fake discounts, live pricing depends on cinema partner.
/// 8. Responsive desktop container wrapper (> 600px).
class MovieAddonsScreen extends StatefulWidget {
  final MovieBookingModel booking;

  const MovieAddonsScreen({super.key, required this.booking});

  @override
  State<MovieAddonsScreen> createState() => _MovieAddonsScreenState();
}

class _MovieAddonsScreenState extends State<MovieAddonsScreen> {
  String _selectedCategory = 'All';
  final List<String> _categories = [
    'All',
    'Popcorn',
    'Drinks',
    'Combos',
    'Snacks',
  ];

  // Preview catalog items for cinema concession stand demo
  late List<MovieAddonItem> _addonsCatalog;

  @override
  void initState() {
    super.initState();
    _initCatalog();
  }

  void _initCatalog() {
    final defaultCatalog = [
      const MovieAddonItem(
        id: 'pop_1',
        name: 'Classic Salted Popcorn',
        category: 'Popcorn',
        description:
            'Warm, freshly popped cinema corn tossed with pure butter & sea salt.',
        iconName: 'popcorn',
      ),
      const MovieAddonItem(
        id: 'pop_2',
        name: 'Golden Caramel Popcorn',
        category: 'Popcorn',
        description:
            'Crispy jumbo mushroom corn coated in rich, caramelized glaze.',
        iconName: 'popcorn',
      ),
      const MovieAddonItem(
        id: 'pop_3',
        name: 'Cheese Supreme Popcorn',
        category: 'Popcorn',
        description: 'Generously dusted with savory aged cheddar seasoning.',
        iconName: 'popcorn',
      ),
      const MovieAddonItem(
        id: 'drk_1',
        name: 'Chilled Cola (Large)',
        category: 'Drinks',
        description: 'Ice-cold refreshing sparkling cola beverage (650 ml).',
        iconName: 'drink',
      ),
      const MovieAddonItem(
        id: 'drk_2',
        name: 'Sparkling Lemonade',
        category: 'Drinks',
        description:
            'Zesty lemon cooler infused with mint and crushed ice (500 ml).',
        iconName: 'drink',
      ),
      const MovieAddonItem(
        id: 'drk_3',
        name: 'Packaged Mineral Water',
        category: 'Drinks',
        description: 'Pure sealed spring mineral water bottle (1 Litre).',
        iconName: 'drink',
      ),
      const MovieAddonItem(
        id: 'cmb_1',
        name: 'Cinema Duo Combo',
        category: 'Combos',
        description: '1 Large Salted Popcorn + 2 Chilled Regular Beverages.',
        iconName: 'combo',
      ),
      const MovieAddonItem(
        id: 'cmb_2',
        name: 'Caramel & Nachos Box',
        category: 'Combos',
        description: '1 Medium Caramel Popcorn + 1 Loaded Cheese Nachos.',
        iconName: 'combo',
      ),
      const MovieAddonItem(
        id: 'snk_1',
        name: 'Warm Nachos with Cheese Dip',
        category: 'Snacks',
        description:
            'Stone-ground crispy tortilla chips served with warm melted jalapeno cheese.',
        iconName: 'snack',
      ),
      const MovieAddonItem(
        id: 'snk_2',
        name: 'Gourmet French Fries',
        category: 'Snacks',
        description:
            'Crispy golden potato batons seasoned with peri-peri herbs.',
        iconName: 'snack',
      ),
    ];

    // Restore any existing quantities from previous selection
    _addonsCatalog = defaultCatalog.map((item) {
      final existing = widget.booking.selectedAddons.firstWhere(
        (a) => a.id == item.id,
        orElse: () => item,
      );
      return item.copyWith(quantity: existing.quantity);
    }).toList();
  }

  void _updateQuantity(String id, int delta) {
    setState(() {
      final index = _addonsCatalog.indexWhere((item) => item.id == id);
      if (index >= 0) {
        final current = _addonsCatalog[index].quantity;
        final updatedQty = (current + delta).clamp(0, 10);
        _addonsCatalog[index] = _addonsCatalog[index].copyWith(
          quantity: updatedQty,
        );
      }
    });
  }

  List<MovieAddonItem> get _selectedAddons {
    return _addonsCatalog.where((item) => item.quantity > 0).toList();
  }

  int get _totalSelectedCount {
    return _selectedAddons.fold(0, (sum, item) => sum + item.quantity);
  }

  void _proceedToSummary() {
    final updatedBooking = widget.booking.copyWith(
      selectedAddons: _selectedAddons,
    );

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => MovieBookingSummaryScreen(booking: updatedBooking),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = MediaQuery.of(context).size.width > 600;

    final filteredItems = _selectedCategory == 'All'
        ? _addonsCatalog
        : _addonsCatalog
              .where((item) => item.category == _selectedCategory)
              .toList();

    final Widget content = Scaffold(
      bottomNavigationBar: const AppBottomNav(current: AppTab.bookings),
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        automaticallyImplyLeading: true,
        backgroundColor: Colors.transparent,
        elevation: 0,

        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Food & Beverages',
              style: GoogleFonts.poppins(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            Text(
              'Optional Cinema Add-ons (Preview)',
              style: GoogleFonts.poppins(
                fontSize: 11,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: _proceedToSummary,
            child: Text(
              'Skip',
              style: GoogleFonts.poppins(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: AppColors.textSecondary,
              ),
            ),
          ),
          const SizedBox(width: 8),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(color: AppColors.lightBg, height: 1),
        ),
      ),
      body: Column(
        children: [
          // Preview Notice Banner
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            color: AppColors.lightOrange,
            child: Row(
              children: [
                const Icon(
                  LucideIcons.info,
                  size: 16,
                  color: AppColors.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Preview menu • Actual concession items & counter prices depend on cinema partner.',
                    style: GoogleFonts.poppins(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: AppColors.primary,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Category Selector Tabs
          Container(
            color: AppColors.surface,
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: _categories.map((cat) {
                  final isSelected = _selectedCategory == cat;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: InkWell(
                      onTap: () => setState(() => _selectedCategory = cat),
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? AppColors.lightOrange
                              : AppColors.lightBg,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: isSelected
                                ? AppColors.primary
                                : AppColors.border,
                          ),
                        ),
                        child: Text(
                          cat,
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            fontWeight: isSelected
                                ? FontWeight.w700
                                : FontWeight.w600,
                            color: isSelected
                                ? AppColors.primary
                                : AppColors.textSecondary,
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
          ),

          const Divider(height: 1, color: AppColors.border),

          // Product List
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: filteredItems.length,
              separatorBuilder: (ctx, i) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final item = filteredItems[index];
                return _buildAddonCard(item);
              },
            ),
          ),

          // Bottom Bar
          _buildBottomBar(),
        ],
      ),
    );

    if (isDesktop) {
      return Scaffold(
        backgroundColor: Colors.transparent,
        body: Center(
          child: Container(
            width: 410,
            height: 870,
            margin: const EdgeInsets.symmetric(vertical: 24),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(38),
              border: Border.all(color: AppColors.border, width: 1.5),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.08),
                  blurRadius: 24,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            clipBehavior: Clip.antiAlias,
            child: content,
          ),
        ),
      );
    }

    return content;
  }

  Widget _buildAddonCard(MovieAddonItem item) {
    IconData getCategoryIcon() {
      switch (item.category) {
        case 'Popcorn':
          return Icons.grain_rounded;
        case 'Drinks':
          return Icons.local_drink_rounded;
        case 'Combos':
          return Icons.fastfood_rounded;
        case 'Snacks':
        default:
          return Icons.lunch_dining_rounded;
      }
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: item.quantity > 0
              ? AppColors.primary.withValues(alpha: 0.4)
              : AppColors.border,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Icon Container Placeholder
          Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(
              color: AppColors.lightOrange,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(getCategoryIcon(), color: AppColors.primary, size: 26),
          ),
          const SizedBox(width: 14),

          // Item Info
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        item.name,
                        style: GoogleFonts.poppins(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.lightBg,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        item.category,
                        style: GoogleFonts.poppins(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  item.description,
                  style: GoogleFonts.poppins(
                    fontSize: 11.5,
                    color: AppColors.textSecondary,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 8),

                // Pricing Notice & Counter
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        'Counter Pricing (Preview)',
                        style: GoogleFonts.poppins(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ),

                    // Quantity Control
                    Container(
                      height: 32,
                      decoration: BoxDecoration(
                        color: item.quantity > 0
                            ? AppColors.lightOrange
                            : AppColors.lightBg,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: item.quantity > 0
                              ? AppColors.primary
                              : AppColors.border,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            iconSize: 16,
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(
                              minWidth: 30,
                              minHeight: 30,
                            ),
                            icon: const Icon(
                              LucideIcons.minus,
                              color: AppColors.textSecondary,
                            ),
                            onPressed: item.quantity > 0
                                ? () => _updateQuantity(item.id, -1)
                                : null,
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: Text(
                              '${item.quantity}',
                              style: GoogleFonts.poppins(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: item.quantity > 0
                                    ? AppColors.primary
                                    : AppColors.textSecondary,
                              ),
                            ),
                          ),
                          IconButton(
                            iconSize: 16,
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(
                              minWidth: 30,
                              minHeight: 30,
                            ),
                            icon: const Icon(
                              LucideIcons.plus,
                              color: AppColors.primary,
                            ),
                            onPressed: () => _updateQuantity(item.id, 1),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomBar() {
    final count = _totalSelectedCount;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: const Border(top: BorderSide(color: AppColors.border)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    count == 0
                        ? 'No add-ons selected'
                        : '$count ${count == 1 ? "item" : "items"} selected',
                    style: GoogleFonts.poppins(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Cinema counter menu preview',
                    style: GoogleFonts.poppins(
                      fontSize: 11,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 14),
            ElevatedButton(
              onPressed: _proceedToSummary,
              style: ElevatedButton.styleFrom(
                shadowColor: const Color(0x14000000),
                backgroundColor: AppColors.action,
                foregroundColor: AppColors.onAction,
                elevation: 4,
                padding: const EdgeInsets.symmetric(
                  horizontal: 22,
                  vertical: 13,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    count > 0 ? 'Review ($count)' : 'Continue',
                    style: GoogleFonts.poppins(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(width: 4),
                  const Icon(LucideIcons.chevronRight, size: 12),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
