import 'package:passwala/theme/pass_theme.dart';
import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import '../widgets/pass_toon.dart';
import '../i18n/app_i18n.dart';
import 'package:passwala/theme/pass_fonts.dart';
import '../widgets/app_bottom_nav.dart';
import '../constants/app_colors.dart';
import '../models/partner_catalog_item_model.dart';
import 'partner_add_item_screen.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Passwala – Screen 81: Partner Catalog Management
///
/// Features:
/// 1. Dynamic catalog tailored to partner type (Shop, Service, Event)
/// 2. Category filtering & catalog search bar
/// 3. Tabs: All, Available, Unavailable
/// 4. Add new item action -> Screen 82
/// 5. Edit item action -> Screen 82
/// 6. Honest empty state when no items exist
/// 7. In-memory session state (no fabricated items)
/// 8. Responsive desktop container wrapper
class PartnerCatalogScreen extends StatefulWidget {
  final String
  partnerType; // 'Shop / Retail Business', 'Home / Local Service Provider', 'Event Organizer'
  final List<PartnerCatalogItem>? initialItems;

  const PartnerCatalogScreen({
    super.key,
    this.partnerType = 'Shop / Retail Business',
    this.initialItems,
  });

  @override
  State<PartnerCatalogScreen> createState() => _PartnerCatalogScreenState();
}

class _PartnerCatalogScreenState extends State<PartnerCatalogScreen> {
  final List<PartnerCatalogItem> _items = [];
  final TextEditingController _searchController = TextEditingController();

  String _selectedTab = 'All'; // 'All', 'Available', 'Unavailable'
  String _selectedCategory = 'All';

  bool get _isShop => widget.partnerType == 'Shop / Retail Business';
  bool get _isService => widget.partnerType == 'Home / Local Service Provider';
  bool get _isEvent => widget.partnerType == 'Event Organizer';

  @override
  void initState() {
    super.initState();
    if (widget.initialItems != null && widget.initialItems!.isNotEmpty) {
      _items.addAll(widget.initialItems!);
    } else {
      _items.addAll(PartnerCatalogSession.items);
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<String> get _categories {
    final Set<String> cats = {'All'};
    for (final item in _items) {
      if (item.category.isNotEmpty) cats.add(item.category);
    }
    return cats.toList();
  }

  List<PartnerCatalogItem> get _filteredItems {
    final query = _searchController.text.trim().toLowerCase();

    return _items.where((item) {
      // 1. Tab filter
      if (_selectedTab == 'Available' && !item.isAvailable) return false;
      if (_selectedTab == 'Unavailable' && item.isAvailable) return false;

      // 2. Category filter
      if (_selectedCategory != 'All' && item.category != _selectedCategory) {
        return false;
      }

      // 3. Search query
      if (query.isNotEmpty) {
        final matchesName = item.name.toLowerCase().contains(query);
        final matchesCat = item.category.toLowerCase().contains(query);
        final matchesDesc = item.description.toLowerCase().contains(query);
        if (!matchesName && !matchesCat && !matchesDesc) return false;
      }

      return true;
    }).toList();
  }

  Future<void> _openAddItem() async {
    final result = await Navigator.push<PartnerCatalogItem>(
      context,
      MaterialPageRoute(
        builder: (_) => PartnerAddItemScreen(partnerType: widget.partnerType),
      ),
    );

    if (result != null && mounted) {
      setState(() {
        _items.add(result);
        _syncSession();
      });
    }
  }

  void _syncSession() {
    PartnerCatalogSession.items.clear();
    PartnerCatalogSession.items.addAll(_items);
  }

  Future<void> _openEditItem(PartnerCatalogItem item, int index) async {
    final result = await Navigator.push<PartnerCatalogItem>(
      context,
      MaterialPageRoute(
        builder: (_) => PartnerAddItemScreen(
          partnerType: widget.partnerType,
          initialItem: item,
        ),
      ),
    );

    if (result != null && mounted) {
      setState(() {
        final idx = _items.indexWhere((i) => i.id == item.id);
        if (idx != -1) {
          _items[idx] = result;
          _syncSession();
        }
      });
    }
  }

  void _toggleItemAvailability(PartnerCatalogItem item) {
    setState(() {
      final idx = _items.indexWhere((i) => i.id == item.id);
      if (idx != -1) {
        _items[idx] = item.copyWith(isAvailable: !item.isAvailable);
        _syncSession();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = MediaQuery.of(context).size.width > 600;

    final String screenTitle;
    if (_isShop) {
      screenTitle = 'Product Catalog';
    } else if (_isService) {
      screenTitle = 'Service Catalog';
    } else {
      screenTitle = 'Events Catalog';
    }

    final body = Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: Colors.transparent,
        elevation: 0,
        surfaceTintColor: Colors.transparent,

        title: Text(
          screenTitle,
          style: GoogleFonts.poppins(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: AppColors.textPrimary,
          ),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(
              LucideIcons.circlePlus,
              color: AppColors.primary,
            ),
            tooltip: tr('Add Item'),
            onPressed: _openAddItem,
          ),
          const SizedBox(width: 4),
        ],
      ),
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
            decoration: BoxDecoration(
              color: AppColors.surface,
              border: const Border(top: BorderSide(color: AppColors.border)),
            ),
            child: SafeArea(
              child: SizedBox(
                height: 50,
                child: ElevatedButton.icon(
                  onPressed: _openAddItem,
                  icon: const Icon(LucideIcons.plus, size: 20),
                  label: Text(
                    _isShop
                        ? 'Add New Product'
                        : (_isService ? 'Add New Service' : 'Add New Event'),
                    style: GoogleFonts.poppins(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    shadowColor: const Color(0x14000000),
                    backgroundColor: AppColors.action,
                    foregroundColor: AppColors.onAction,
                    elevation: 4,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const AppBottomNav(current: AppTab.profile),
        ],
      ),
      body: Column(
        children: [
          // Search & Filters Header
          Container(
            color: AppColors.surface,
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: Column(
              children: [
                // Search Input
                Container(
                  height: 44,
                  decoration: BoxDecoration(
                    color: AppColors.lightBg,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: TextField(
                    controller: _searchController,
                    onChanged: (val) => setState(() {}),
                    style: GoogleFonts.poppins(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                    decoration: InputDecoration(
                      hintText: _isShop
                          ? 'Search products by name...'
                          : (_isService
                                ? 'Search services...'
                                : 'Search events...'),
                      hintStyle: GoogleFonts.poppins(
                        fontSize: 13,
                        color: AppColors.textMuted,
                      ),
                      prefixIcon: const Icon(
                        LucideIcons.search,
                        color: AppColors.textSecondary,
                        size: 20,
                      ),
                      suffixIcon: _searchController.text.isNotEmpty
                          ? IconButton(
                              icon: const Icon(
                                LucideIcons.x,
                                size: 16,
                                color: AppColors.textSecondary,
                              ),
                              onPressed: () {
                                _searchController.clear();
                                setState(() {});
                              },
                            )
                          : null,
                      filled: false,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 12,
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 10),

                // Availability Filter Tabs
                Row(
                  children:
                      ['All', 'Available', 'Unavailable']
                          .map((tab) {
                            final isSelected = _selectedTab == tab;
                            return Expanded(
                              child: InkWell(
                                onTap: () => setState(() => _selectedTab = tab),
                                borderRadius: BorderRadius.circular(10),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 7,
                                  ),
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: isSelected
                                        ? AppColors.lightOrange
                                        : Colors.transparent,
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: isSelected
                                          ? AppColors.primary
                                          : AppColors.border,
                                    ),
                                  ),
                                  child: Text(
                                    tab,
                                    style: GoogleFonts.poppins(
                                      fontSize: 12,
                                      fontWeight: isSelected
                                          ? FontWeight.w800
                                          : FontWeight.w600,
                                      color: isSelected
                                          ? AppColors.primary
                                          : AppColors.textSecondary,
                                    ),
                                  ),
                                ),
                              ),
                            );
                          })
                          .expand((w) => [w, const SizedBox(width: 8)])
                          .toList()
                        ..removeLast(),
                ),

                // Category Chips if any exist
                if (_categories.length > 2) ...[
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 32,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: _categories.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 6),
                      itemBuilder: (context, idx) {
                        final cat = _categories[idx];
                        final isSel = _selectedCategory == cat;
                        return ChoiceChip(
                          label: Text(cat),
                          selected: isSel,
                          labelStyle: GoogleFonts.poppins(
                            fontSize: 11.5,
                            fontWeight: isSel
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: isSel
                                ? AppColors.onPrimary
                                : AppColors.textSecondary,
                          ),
                          selectedColor: AppColors.glow,
                          backgroundColor: AppColors.lightBg,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                          showCheckmark: false,
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          onSelected: (val) {
                            if (val) setState(() => _selectedCategory = cat);
                          },
                        );
                      },
                    ),
                  ),
                ],
              ],
            ),
          ),

          // Items List or Empty State
          Expanded(
            child: _filteredItems.isEmpty
                ? _buildEmptyState()
                : ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: _filteredItems.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      final item = _filteredItems[index];
                      return _buildItemCard(item, index);
                    },
                  ),
          ),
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
            child: body,
          ),
        ),
      );
    }

    return body;
  }

  Widget _buildItemCard(PartnerCatalogItem item, int index) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Thumbnail icon container
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: AppColors.lightOrange,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    _isShop
                        ? LucideIcons.shoppingBag
                        : (_isService
                              ? LucideIcons.wrench
                              : LucideIcons.partyPopper),
                    color: AppColors.primary,
                    size: 26,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.name,
                        style: GoogleFonts.poppins(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        item.category,
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 4),
                      if (item.price != null)
                        Text(
                          '₹${item.price!.toStringAsFixed(item.price!.truncateToDouble() == item.price ? 0 : 2)}${item.unit != null ? ' / ${item.unit}' : ''}',
                          style: GoogleFonts.poppins(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: AppColors.primary,
                          ),
                        )
                      else if (_isEvent)
                        Text(
                          'Free Event',
                          style: GoogleFonts.poppins(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: const PassColor(0xFF0B7F56, 0xFF79ECC3),
                          ),
                        ),
                    ],
                  ),
                ),
                // Status Switch
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: item.isAvailable
                            ? const PassColor(0xFFE2F5EC, 0xFF21332B)
                            : AppColors.lightBg,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        item.isAvailable ? 'Available' : 'Unavailable',
                        style: GoogleFonts.poppins(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: item.isAvailable
                              ? const PassColor(0xFF0B7F56, 0xFF79ECC3)
                              : AppColors.textSecondary,
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Switch.adaptive(
                      value: item.isAvailable,
                      activeTrackColor: AppColors.glow,
                      onChanged: (val) => _toggleItemAvailability(item),
                    ),
                  ],
                ),
              ],
            ),

            if (item.description.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                item.description,
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                  height: 1.35,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],

            // Contextual details (service duration, stock qty, event date)
            if (item.serviceDuration != null ||
                item.stockQuantity != null ||
                item.eventDate != null) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  if (item.stockQuantity != null)
                    _buildPill(
                      'Stock: ${item.stockQuantity} ${item.unit ?? 'units'}',
                    ),
                  if (item.serviceDuration != null)
                    _buildPill('Duration: ${item.serviceDuration}'),
                  if (item.eventDate != null)
                    _buildPill(
                      'Date: ${item.eventDate!.day}/${item.eventDate!.month}/${item.eventDate!.year}',
                    ),
                ],
              ),
            ],

            const SizedBox(height: 10),
            const Divider(height: 1, color: AppColors.border),
            const SizedBox(height: 6),

            // Card Action Buttons
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton.icon(
                  onPressed: () => _openEditItem(item, index),
                  icon: const Icon(
                    LucideIcons.pencil,
                    size: 14,
                    color: AppColors.textSecondary,
                  ),
                  label: Text(
                    'Edit',
                    style: GoogleFonts.poppins(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                TextButton.icon(
                  onPressed: () {
                    setState(() {
                      _items.removeAt(index);
                      _syncSession();
                    });
                  },
                  icon: const Icon(
                    LucideIcons.trash2,
                    size: 14,
                    color: Colors.redAccent,
                  ),
                  label: Text(
                    'Remove',
                    style: GoogleFonts.poppins(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: Colors.redAccent,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPill(String text) {
    return Container(
      margin: const EdgeInsets.only(right: 6),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: AppColors.lightBg,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        text,
        style: GoogleFonts.poppins(
          fontSize: 10.5,
          fontWeight: FontWeight.w600,
          color: AppColors.textSecondary,
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const PassToon(Toon.dabbo, size: 124),
            const SizedBox(height: 18),
            Text(
              _items.isEmpty
                  ? 'Your catalog is empty'
                  : 'No matching items found',
              style: GoogleFonts.poppins(
                fontSize: 16.5,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              _items.isEmpty
                  ? (_isShop
                        ? 'Add your store products to preview how customers will browse your catalog.'
                        : (_isService
                              ? 'Add your services to preview your service offerings.'
                              : 'Add your events to preview your event listings.'))
                  : 'Try adjusting your search terms or filter tabs.',
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontSize: 13,
                color: AppColors.textSecondary,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 20),
            if (_items.isEmpty)
              ElevatedButton.icon(
                onPressed: _openAddItem,
                icon: const Icon(LucideIcons.plus, size: 18),
                label: Text(
                  _isShop
                      ? 'Add First Product'
                      : (_isService ? 'Add First Service' : 'Add First Event'),
                  style: GoogleFonts.poppins(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  shadowColor: const Color(0x14000000),
                  backgroundColor: AppColors.action,
                  foregroundColor: AppColors.onAction,
                  elevation: 4,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 12,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
