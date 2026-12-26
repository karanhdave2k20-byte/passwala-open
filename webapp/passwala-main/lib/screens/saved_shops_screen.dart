import 'package:passwala/theme/pass_theme.dart';
import 'package:passwala/constants/app_colors.dart';
import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import '../widgets/pass_toon.dart';
import '../i18n/app_i18n.dart';
import 'package:passwala/theme/pass_fonts.dart';
import '../controllers/saved_items_controller.dart';
import 'nearby_shops_screen.dart';
import 'shop_details_screen.dart';
import '../widgets/app_bottom_nav.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class SavedShopsScreen extends StatefulWidget {
  final List<ShopItem>? initialShops;

  const SavedShopsScreen({super.key, this.initialShops});

  @override
  State<SavedShopsScreen> createState() => _SavedShopsScreenState();
}

class _SavedShopsScreenState extends State<SavedShopsScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  String _sortBy = 'Recently Saved'; // 'Recently Saved', 'Name A–Z'

  late List<ShopItem> _localShops;

  @override
  void initState() {
    super.initState();
    if (widget.initialShops != null) {
      _localShops = List.from(widget.initialShops!);
    } else {
      _localShops = List.from(SavedItemsController.instance.savedShops);
    }
    SavedItemsController.instance.addListener(_onControllerUpdated);
  }

  void _onControllerUpdated() {
    if (widget.initialShops == null && mounted) {
      setState(() {
        _localShops = List.from(SavedItemsController.instance.savedShops);
      });
    }
  }

  @override
  void dispose() {
    SavedItemsController.instance.removeListener(_onControllerUpdated);
    _searchController.dispose();
    super.dispose();
  }

  void _removeShop(ShopItem shop) {
    setState(() {
      _localShops.removeWhere((s) => s.id == shop.id);
    });
    SavedItemsController.instance.removeShop(shop.id);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Removed "${shop.name}" from saved shops.',
          style: GoogleFonts.poppins(fontSize: 12.5),
        ),
        backgroundColor: AppColors.action,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  List<ShopItem> get _filteredShops {
    var list = _localShops.where((shop) {
      final q = _searchQuery.trim().toLowerCase();
      if (q.isEmpty) return true;
      return shop.name.toLowerCase().contains(q) ||
          shop.category.toLowerCase().contains(q) ||
          (shop.address != null && shop.address!.toLowerCase().contains(q));
    }).toList();

    if (_sortBy == 'Name A–Z') {
      list.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    }
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = MediaQuery.of(context).size.width > 600;

    Widget body = Scaffold(
      bottomNavigationBar: const AppBottomNav(current: AppTab.profile),
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        titleSpacing: 20,

        title: Text(
          'Saved Shops',
          style: GoogleFonts.poppins(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(color: AppColors.lightBg, height: 1),
        ),
      ),
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 20.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Notice Banner
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.lightOrange,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const PassColor(0xFFCDEBEC, 0xFF385152)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      LucideIcons.info,
                      color: AppColors.primary,
                      size: 20,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Saved items are kept in your Passwala account.',
                        style: GoogleFonts.poppins(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                          height: 1.4,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              // Search & Sort Row (if there are saved shops)
              if (_localShops.isNotEmpty) ...[
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _searchController,
                        onChanged: (val) => setState(() => _searchQuery = val),
                        decoration: InputDecoration(
                          hintText: 'Search saved shops...',
                          hintStyle: GoogleFonts.poppins(
                            fontSize: 13,
                            color: AppColors.textMuted,
                          ),
                          prefixIcon: const Icon(
                            LucideIcons.search,
                            size: 20,
                            color: AppColors.primary,
                          ),
                          filled: true,
                          fillColor: AppColors.surface,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(
                              color: AppColors.border,
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(
                              color: AppColors.primary,
                              width: 1.5,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          value: _sortBy,
                          icon: const Icon(
                            LucideIcons.arrowUpDown,
                            color: AppColors.primary,
                            size: 18,
                          ),
                          items: ['Recently Saved', 'Name A–Z'].map((s) {
                            return DropdownMenuItem<String>(
                              value: s,
                              child: Text(
                                s,
                                style: GoogleFonts.poppins(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                            );
                          }).toList(),
                          onChanged: (val) {
                            if (val != null) setState(() => _sortBy = val);
                          },
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
              ],

              // Content List or Empty State
              if (_filteredShops.isEmpty)
                _buildEmptyState()
              else
                Column(
                  children: _filteredShops
                      .map((shop) => _buildShopCard(shop))
                      .toList(),
                ),

              const SizedBox(height: 24),
            ],
          ),
        ),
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

  Widget _buildEmptyState() {
    final bool hasQuery = _searchQuery.trim().isNotEmpty;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(32),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          const PassToon(Toon.thelo, size: 124),
          const SizedBox(height: 16),
          Text(
            hasQuery ? 'No Matching Saved Shops' : 'No Saved Shops Yet',
            style: GoogleFonts.poppins(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            hasQuery
                ? 'Try searching with different keywords.'
                : 'Browse neighborhood stores and tap the heart icon to save your favourites for quick access.',
            textAlign: TextAlign.center,
            style: GoogleFonts.poppins(
              fontSize: 12.5,
              height: 1.4,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: 180,
            height: 44,
            child: ElevatedButton.icon(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const NearbyShopsScreen(),
                  ),
                );
              },
              icon: const Icon(LucideIcons.compass, size: 18),
              label: Text(
                'Explore Shops',
                style: GoogleFonts.poppins(
                  fontSize: 13,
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
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildShopCard(ShopItem shop) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: InkWell(
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => ShopDetailsScreen(shop: shop),
            ),
          );
        },
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: AppColors.lightOrange,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  LucideIcons.store,
                  color: AppColors.primary,
                  size: 26,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      shop.name,
                      style: GoogleFonts.poppins(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      shop.category,
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.primary,
                      ),
                    ),
                    if (shop.address != null && shop.address!.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        shop.address!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                    if (shop.distance != null && shop.distance!.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          const Icon(
                            LucideIcons.navigation,
                            size: 14,
                            color: AppColors.textSecondary,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            shop.distance!,
                            style: GoogleFonts.poppins(
                              fontSize: 11.5,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(
                  Icons.favorite_rounded,
                  color: Colors.redAccent,
                  size: 22,
                ),
                tooltip: tr('Remove from saved'),
                onPressed: () => _removeShop(shop),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
