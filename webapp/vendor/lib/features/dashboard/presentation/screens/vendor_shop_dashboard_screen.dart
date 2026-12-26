import 'package:passwala_vendor/core/theme/pass_theme.dart';
import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import '../../../../core/i18n/app_i18n.dart';
import '../../../../core/widgets/app_text_scale.dart';
import 'package:passwala_vendor/core/theme/pass_fonts.dart';
import '../../../../core/state/vendor_sync.dart';
import '../../../../core/theme/vendor_colors.dart';
import '../../../../core/widgets/trend_chart.dart';
import '../../../orders/data/models/vendor_order.dart';
import '../../../orders/data/vendor_order_store.dart';
import '../../../product_catalog/data/vendor_catalog_store.dart';
import '../widgets/dashboard_record_list.dart';
import '../../../../core/widgets/app_background.dart';
import '../../../../core/widgets/responsive_layout.dart';
import '../../../vendor_registration/data/models/vendor_registration_draft.dart';
import '../widgets/dashboard_empty_state.dart';
import '../widgets/dashboard_preview_banner.dart';
import '../widgets/dashboard_quick_action_card.dart';
import '../widgets/dashboard_summary_card.dart';
import '../../../product_catalog/presentation/screens/vendor_add_product_screen.dart';
import '../../../product_catalog/presentation/screens/vendor_product_catalog_screen.dart';
import '../../../inventory/presentation/screens/vendor_inventory_screen.dart';
import '../../../inventory/presentation/screens/vendor_stock_alerts_screen.dart';
import '../../../orders/presentation/screens/vendor_orders_screen.dart';
import '../widgets/vendor_bottom_navigation.dart';
import '../widgets/vendor_tab_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:passwala_vendor/core/widgets/web_frame.dart';

/// SCREEN 27 – SHOP / RETAIL DASHBOARD
/// Dedicated operational hub preview for retail vendors, storefront stock, and order fulfillment.
class VendorShopDashboardScreen extends StatefulWidget {
  final VendorRegistrationDraft draft;

  const VendorShopDashboardScreen({super.key, required this.draft});

  @override
  State<VendorShopDashboardScreen> createState() =>
      _VendorShopDashboardScreenState();
}

class _VendorShopDashboardScreenState extends State<VendorShopDashboardScreen> {
  int _selectedOrderFilterIndex = 0;
  static const List<String> _filterNames = [
    'New',
    'Processing',
    'Completed',
    'Cancelled',
  ];

  /// The real orders of one queue (0 New, 1 Processing, 2 Completed, 3 Cancelled).
  List<VendorOrder> _queue(int i) =>
      VendorOrderStore.instance.orders.where((o) {
        switch (i) {
          case 0:
            return o.status == OrderStatus.newOrder;
          case 1:
            return o.status == OrderStatus.accepted ||
                o.status == OrderStatus.preparing ||
                o.status == OrderStatus.ready;
          case 2:
            return o.status == OrderStatus.completed;
          default:
            return o.status == OrderStatus.cancelled;
        }
      }).toList();

  List<String> get _orderFilters => [
    for (var i = 0; i < _filterNames.length; i++)
      '${_filterNames[i]} (${_queue(i).length})',
  ];

  @override
  void initState() {
    super.initState();
    VendorSync.instance.addListener(_changed);
    // Fresh orders every time the Business tab opens.
    VendorSync.instance.loadAll();
  }

  @override
  void dispose() {
    VendorSync.instance.removeListener(_changed);
    super.dispose();
  }

  // Until the vendor taps a queue, show the first one that has something.
  bool _pickedTab = false;

  void _changed() {
    if (!mounted) return;
    setState(() {
      if (_pickedTab) return;
      for (var i = 0; i < 4; i++) {
        if (_queue(i).isNotEmpty) {
          _selectedOrderFilterIndex = i;
          break;
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final draft = widget.draft;
    final businessTitle = draft.businessName.isNotEmpty
        ? draft.businessName
        : 'Your Retail Store';
    final categoryLabel =
        draft.customBusinessCategory ?? draft.businessCategory;

    return Scaffold(
      bottomNavigationBar: VendorBottomNavigation(
        currentIndex: 1,
        onTabSelected: (i) => openVendorTab(context, i, draft),
      ),
      appBar: AppBar(
        title: Text(
          'Shop & Retail Hub',
          style: GoogleFonts.poppins(fontWeight: FontWeight.w700),
        ),
      ),
      body: AppBackground(
        showAmbientGlow: false,
        child: ResponsiveLayout(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Mandatory Read-Only Preview Banner
                DashboardPreviewBanner(status: draft.verificationStatus),

                // Shop Header Summary
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: VendorColors.cardBg,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: VendorColors.border),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: VendorColors.lightOrange,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          LucideIcons.shoppingBag,
                          size: 24,
                          color: VendorColors.primaryOrange,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              businessTitle,
                              style: GoogleFonts.poppins(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: VendorColors.primaryText,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '$categoryLabel • ${draft.shopType?.label ?? "Retail Store"}',
                              style: GoogleFonts.poppins(
                                fontSize: 12,
                                color: VendorColors.secondaryText,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 18),

                // Summary Cards (2x2 Grid) without fake metrics
                Text(
                  'Retail Summary',
                  style: GoogleFonts.poppins(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: VendorColors.primaryText,
                  ),
                ),
                const SizedBox(height: 10),

                GridView.count(
                  crossAxisCount: isSite(context) ? 4 : 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisSpacing: 10,
                  mainAxisSpacing: 10,
                  mainAxisExtent: tileHeight(context, 112),
                  children: [
                    DashboardSummaryCard(
                      title: 'Total Products',
                      emptyValue: VendorCatalogStore.instance.totalCount > 0
                          ? '${VendorCatalogStore.instance.totalCount}'
                          : '--',
                      subtitle: VendorCatalogStore.instance.totalCount > 0
                          ? 'In your catalog'
                          : 'No products added yet',
                      icon: LucideIcons.package,
                    ),
                    DashboardSummaryCard(
                      title: 'Available Stock',
                      emptyValue: VendorCatalogStore.instance.totalCount > 0
                          ? '${VendorCatalogStore.instance.totalCount - VendorCatalogStore.instance.outOfStockCount}'
                          : '--',
                      subtitle: VendorCatalogStore.instance.totalCount > 0
                          ? '${VendorCatalogStore.instance.outOfStockCount} out of stock, ${VendorCatalogStore.instance.lowStockCount} low'
                          : 'Inventory not configured',
                      icon: LucideIcons.warehouse,
                    ),
                    DashboardSummaryCard(
                      title: 'Pending Orders',
                      emptyValue: VendorOrderStore.instance.newOrdersCount > 0
                          ? '${VendorOrderStore.instance.newOrdersCount}'
                          : '--',
                      subtitle: VendorOrderStore.instance.newOrdersCount > 0
                          ? 'Waiting for you to accept'
                          : 'No new orders',
                      icon: Icons.pending_actions_outlined,
                    ),
                    DashboardSummaryCard(
                      title: 'Completed Orders',
                      emptyValue: VendorOrderStore.instance.completedCount > 0
                          ? '${VendorOrderStore.instance.completedCount}'
                          : '--',
                      subtitle: VendorOrderStore.instance.completedCount > 0
                          ? 'Delivered to customers'
                          : 'None completed yet',
                      icon: Icons.task_alt_rounded,
                      accentColor: PassColor(0xFF0B7F56, 0xFF79ECC3),
                    ),
                  ],
                ),

                const SizedBox(height: 22),

                // Real bookings per day (GET /stats).
                const VendorTrendCard(kind: TrendKind.orders),
                const SizedBox(height: 22),

                // Product Management Shortcuts
                Text(
                  'Product Management',
                  style: GoogleFonts.poppins(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: VendorColors.primaryText,
                  ),
                ),
                const SizedBox(height: 10),

                DashboardQuickActionCard(
                  title: 'Add New Product',
                  subtitle: 'Photo, price and stock',
                  icon: LucideIcons.circlePlus,
                  isHighlight: true,
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (context) =>
                            VendorAddProductScreen(draft: draft),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 8),
                DashboardQuickActionCard(
                  title: 'Manage Catalog Products',
                  subtitle: 'Update prices, photos, and item variants',
                  icon: Icons.list_alt_rounded,
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (context) =>
                            VendorProductCatalogScreen(draft: draft),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 8),
                DashboardQuickActionCard(
                  title: 'Inventory & Stock Overview',
                  subtitle: 'Track stock, reorder levels, and adjustments',
                  icon: LucideIcons.warehouse,
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (context) =>
                            VendorInventoryScreen(draft: draft),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 8),
                DashboardQuickActionCard(
                  title: 'Stock & Inventory Alerts',
                  subtitle: 'Set low-stock thresholds & supplier notes',
                  icon: LucideIcons.triangleAlert,
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (context) =>
                            VendorStockAlertsScreen(draft: draft),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 8),
                DashboardQuickActionCard(
                  title: 'Customer Orders',
                  subtitle: 'Review, accept, and manage retail store orders',
                  icon: LucideIcons.receipt,
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (context) => VendorOrdersScreen(draft: draft),
                      ),
                    );
                  },
                ),

                const SizedBox(height: 22),

                // Order Management Preview Tabs
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: Text(
                        'Store Orders',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.poppins(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: VendorColors.primaryText,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    InkWell(
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (context) =>
                                VendorOrdersScreen(draft: draft),
                          ),
                        );
                      },
                      child: Text(
                        'View All Orders',
                        style: GoogleFonts.poppins(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: VendorColors.primaryOrange,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),

                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: _orderFilters.asMap().entries.map((entry) {
                      final isSelected = _selectedOrderFilterIndex == entry.key;
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(entry.value),
                          selected: isSelected,
                          selectedColor: VendorColors.lightOrange,
                          backgroundColor: VendorColors.cardBg,
                          side: BorderSide(
                            color: isSelected
                                ? VendorColors.primaryOrange
                                : VendorColors.border,
                          ),
                          labelStyle: GoogleFonts.poppins(
                            fontSize: 12,
                            fontWeight: isSelected
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: isSelected
                                ? VendorColors.primaryOrange
                                : VendorColors.secondaryText,
                          ),
                          onSelected: (val) {
                            if (val) {
                              setState(() {
                                _pickedTab = true;
                                _selectedOrderFilterIndex = entry.key;
                              });
                            }
                          },
                        ),
                      );
                    }).toList(),
                  ),
                ),

                const SizedBox(height: 12),

                Builder(
                  builder: (context) {
                    final rows = _queue(_selectedOrderFilterIndex)
                      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
                    if (rows.isEmpty) {
                      return const DashboardEmptyState(
                        icon: LucideIcons.shoppingBasket,
                        title: 'No Orders In This Queue',
                        message:
                            'Orders placed by customers in the Passwala app appear here.',
                      );
                    }
                    return DashboardRecordList(
                      records: [
                        for (final o in rows.take(5))
                          DashboardRecord(
                            title: o.customerName.isEmpty
                                ? 'Customer'
                                : o.customerName,
                            subtitle:
                                '${o.totalItemCount} item${o.totalItemCount == 1 ? '' : 's'} · ${shortWhen(o.createdAt)}',
                            trailing: rupees(o.totalAmount),
                            status: o.status.label,
                            statusColor: o.status.color,
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) =>
                                    VendorOrdersScreen(draft: draft),
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                ),

                const SizedBox(height: 28),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
