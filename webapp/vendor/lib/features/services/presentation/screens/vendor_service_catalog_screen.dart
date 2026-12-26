import 'package:passwala_vendor/core/theme/pass_theme.dart';
import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import '../../../../core/i18n/app_i18n.dart';
import 'package:passwala_vendor/core/theme/pass_fonts.dart';
import '../../../../core/theme/vendor_colors.dart';
import '../../../../core/widgets/app_background.dart';
import '../../../../core/widgets/responsive_layout.dart';
import '../../../vendor_registration/data/models/vendor_registration_draft.dart';
import '../../data/models/vendor_service_draft.dart';
import '../../data/vendor_service_store.dart';
import '../widgets/service_empty_state.dart';
import '../widgets/service_preview_card.dart';
import '../widgets/service_summary_card.dart';
import '../widgets/vendor_service_card.dart';
import 'vendor_add_service_screen.dart';
import 'vendor_edit_service_screen.dart';
import 'vendor_service_availability_screen.dart';
import 'vendor_service_pricing_screen.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../dashboard/presentation/widgets/vendor_tab_router.dart';
import 'package:passwala_vendor/core/widgets/web_frame.dart';

/// SCREEN 46 – SERVICE CATALOG
/// Central management screen for Home / Local Service providers.
class VendorServiceCatalogScreen extends StatefulWidget {
  final VendorRegistrationDraft? draft;

  const VendorServiceCatalogScreen({super.key, this.draft});

  @override
  State<VendorServiceCatalogScreen> createState() =>
      _VendorServiceCatalogScreenState();
}

class _VendorServiceCatalogScreenState
    extends State<VendorServiceCatalogScreen> {
  final TextEditingController _searchController = TextEditingController();
  int _selectedFilterIndex = 0;

  static const List<String> _filters = [
    'All Services',
    'Active Drafts',
    'Inactive Drafts',
  ];

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _navigateToAddService() async {
    final result = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (context) => VendorAddServiceScreen(draft: widget.draft),
      ),
    );
    if (result == true && mounted) {
      setState(() {});
    }
  }

  void _navigateToEditService(VendorServiceDraft service) async {
    final result = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (context) =>
            VendorEditServiceScreen(draft: widget.draft, service: service),
      ),
    );
    if (result == true && mounted) {
      setState(() {});
    }
  }

  void _navigateToPricing() async {
    final result = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (context) => VendorServicePricingScreen(draft: widget.draft),
      ),
    );
    if (result == true && mounted) {
      setState(() {});
    }
  }

  void _navigateToAvailability() async {
    final result = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (context) =>
            VendorServiceAvailabilityScreen(draft: widget.draft),
      ),
    );
    if (result == true && mounted) {
      setState(() {});
    }
  }

  void _showServiceDetailsModal(VendorServiceDraft service) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Container(
          decoration: const BoxDecoration(
            color: VendorColors.cardBg,
            borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
          ),
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: VendorColors.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 16),
              ServicePreviewCard(service: service),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () {
                        Navigator.pop(ctx);
                        _navigateToEditService(service);
                      },
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(
                          color: VendorColors.primaryOrange,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      child: Text(
                        'Edit Service',
                        style: GoogleFonts.poppins(
                          fontWeight: FontWeight.w700,
                          color: VendorColors.primaryOrange,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () => Navigator.pop(ctx),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: VendorColors.action,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      child: Text(
                        'Done',
                        style: GoogleFonts.poppins(
                          fontWeight: FontWeight.w700,
                          color: VendorColors.onAction,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  List<VendorServiceDraft> _getFilteredServices() {
    final all = VendorServiceStore.instance.services;
    final query = _searchController.text.trim().toLowerCase();

    var list = all;

    if (_selectedFilterIndex == 1) {
      list = all.where((s) => s.isActiveDraft).toList();
    } else if (_selectedFilterIndex == 2) {
      list = all.where((s) => !s.isActiveDraft).toList();
    }

    if (query.isNotEmpty) {
      list = list.where((s) {
        final matchName = s.serviceName.toLowerCase().contains(query);
        final matchCat = s.categoryName.toLowerCase().contains(query);
        return matchName || matchCat;
      }).toList();
    }

    return list;
  }

  @override
  Widget build(BuildContext context) {
    final store = VendorServiceStore.instance;
    final filteredServices = _getFilteredServices();
    final businessTitle = widget.draft?.businessName.isNotEmpty == true
        ? widget.draft!.businessName
        : 'Service Catalog';

    return Scaffold(
      bottomNavigationBar: const VendorNav(1),
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'My Services',
              style: GoogleFonts.poppins(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: VendorColors.primaryText,
              ),
            ),
            Text(
              '$businessTitle • Manage services your business provides',
              style: GoogleFonts.poppins(
                fontSize: 11.5,
                fontWeight: FontWeight.w500,
                color: VendorColors.secondaryText,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(LucideIcons.badgeIndianRupee, size: 22),
            tooltip: tr('Rate Cards & Pricing'),
            onPressed: _navigateToPricing,
          ),
          IconButton(
            icon: const Icon(LucideIcons.clock, size: 22),
            tooltip: tr('Service Availability'),
            onPressed: _navigateToAvailability,
          ),
          const SizedBox(width: 6),
        ],
      ),
      floatingActionButton: store.totalCount == 0
          ? null
          : FloatingActionButton.extended(
              backgroundColor: VendorColors.action,
              icon: const Icon(LucideIcons.plus, color: VendorColors.onAction),
              label: Text(
                'Add Service',
                style: GoogleFonts.poppins(
                  fontWeight: FontWeight.w700,
                  color: VendorColors.onAction,
                ),
              ),
              onPressed: _navigateToAddService,
            ),
      body: AppBackground(
        showAmbientGlow: false,
        child: ResponsiveLayout(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Summary Metrics Row (Derived strictly from actual local records)
              Row(
                children: [
                  ServiceSummaryCard(
                    title: 'Total Services',
                    count: store.totalCount,
                    icon: LucideIcons.pencilRuler,
                  ),
                  const SizedBox(width: 8),
                  ServiceSummaryCard(
                    title: 'Active Drafts',
                    count: store.activeCount,
                    icon: Icons.check_circle_outline_rounded,
                    accentColor: const PassColor(0xFF0B7F56, 0xFF79ECC3),
                  ),
                  const SizedBox(width: 8),
                  ServiceSummaryCard(
                    title: 'Inactive',
                    count: store.inactiveCount,
                    icon: Icons.pause_circle_outline_rounded,
                    accentColor: VendorColors.secondaryText,
                  ),
                  const SizedBox(width: 8),
                  ServiceSummaryCard(
                    title: 'Categories',
                    count: store.categoriesCount,
                    icon: LucideIcons.layoutGrid,
                    accentColor: VendorColors.primaryOrange,
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Search Field
              TextField(
                controller: _searchController,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: 'Search services by name or category...',
                  hintStyle: GoogleFonts.poppins(
                    fontSize: 13,
                    color: VendorColors.secondaryText,
                  ),
                  prefixIcon: const Icon(
                    LucideIcons.search,
                    size: 20,
                    color: VendorColors.secondaryText,
                  ),
                  suffixIcon: _searchController.text.isNotEmpty
                      ? IconButton(
                          icon: const Icon(LucideIcons.x, size: 18),
                          onPressed: () {
                            _searchController.clear();
                            setState(() {});
                          },
                        )
                      : null,
                  filled: true,
                  fillColor: VendorColors.cardBg,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: VendorColors.border),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: VendorColors.border),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(
                      color: VendorColors.primaryOrange,
                      width: 1.6,
                    ),
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // Filter Tabs
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: List.generate(_filters.length, (index) {
                    final isSelected = _selectedFilterIndex == index;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(_filters[index]),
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
                          if (val) setState(() => _selectedFilterIndex = index);
                        },
                      ),
                    );
                  }),
                ),
              ),
              const SizedBox(height: 12),

              // Services List or Honest Empty State
              Expanded(
                child: filteredServices.isEmpty
                    ? ServiceEmptyState(
                        title: _selectedFilterIndex == 0
                            ? 'No Services Listed Yet'
                            : 'No ${_filters[_selectedFilterIndex]} Found',
                        message: _selectedFilterIndex == 0
                            ? 'Start building your service menu. Define the repair, maintenance, or trade services you offer to local clients.'
                            : 'There are no service drafts matching the active filter. Use the "Add Service" button below to create one.',
                        onAddService: _navigateToAddService,
                      )
                    : SiteList(
                        gap: 0,
                        itemCount: filteredServices.length,
                        itemBuilder: (context, index) {
                          final service = filteredServices[index];
                          return VendorServiceCard(
                            service: service,
                            onEdit: () => _navigateToEditService(service),
                            onView: () => _showServiceDetailsModal(service),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
