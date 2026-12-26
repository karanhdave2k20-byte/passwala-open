import 'package:passwala_vendor/core/theme/pass_theme.dart';
import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import '../../../../core/i18n/app_i18n.dart';
import 'package:passwala_vendor/core/theme/pass_fonts.dart';
import '../../../../core/api/vendor_api.dart';
import '../../../../core/state/vendor_account.dart';
import '../../../../core/state/vendor_sync.dart';
import '../../../../core/widgets/photo_picker.dart';
import '../../../../core/theme/vendor_colors.dart';
import '../../../../core/widgets/app_background.dart';
import '../../../../core/widgets/primary_button.dart';
import '../../../../core/widgets/responsive_layout.dart';
import '../../../vendor_registration/data/models/vendor_registration_draft.dart';
import '../../data/models/vendor_product_draft.dart';
import '../../data/vendor_catalog_store.dart';
import '../widgets/product_price_card.dart';
import '../widgets/product_status_badge.dart';
import 'vendor_edit_product_screen.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../dashboard/presentation/widgets/vendor_tab_router.dart';

/// SCREEN 35 – PRODUCT DETAILS
/// Comprehensive view of a single product draft without fabricated sales or ratings.
class VendorProductDetailsScreen extends StatefulWidget {
  final VendorRegistrationDraft draft;
  final VendorProductDraft product;

  const VendorProductDetailsScreen({
    super.key,
    required this.draft,
    required this.product,
  });

  @override
  State<VendorProductDetailsScreen> createState() =>
      _VendorProductDetailsScreenState();
}

class _VendorProductDetailsScreenState
    extends State<VendorProductDetailsScreen> {
  late VendorProductDraft _product;

  @override
  void initState() {
    super.initState();
    _product = widget.product;
  }

  void _navigateToEdit() async {
    final result = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (context) =>
            VendorEditProductScreen(draft: widget.draft, product: _product),
      ),
    );
    if (result == true && mounted) {
      // Reload updated product from store
      final latest = VendorCatalogStore.instance.products.firstWhere(
        (p) => p.id == _product.id,
        orElse: () => _product,
      );
      setState(() => _product = latest);
    }
  }

  void _confirmDelete() {
    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          title: Text(
            'Delete this product?',
            style: GoogleFonts.poppins(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: VendorColors.primaryText,
            ),
          ),
          content: Text(
            '"${_product.productName}" will be removed from your shop. Customers will not see it any more.',
            style: GoogleFonts.poppins(
              fontSize: 13,
              color: VendorColors.secondaryText,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(
                'Cancel',
                style: GoogleFonts.poppins(
                  fontWeight: FontWeight.w600,
                  color: VendorColors.secondaryText,
                ),
              ),
            ),
            TextButton(
              onPressed: () async {
                Navigator.pop(ctx);
                try {
                  await VendorSync.instance.deleteProduct(_product.id);
                  if (!mounted) return;
                  showVendorMessage(
                    context,
                    '"${_product.productName}" deleted.',
                    error: false,
                  );
                  Navigator.pop(context, true);
                } on VendorApiException catch (e) {
                  if (mounted) showVendorMessage(context, e.message);
                }
              },
              child: Text(
                'Delete',
                style: GoogleFonts.poppins(
                  fontWeight: FontWeight.w700,
                  color: const PassColor(0xFFC2343C, 0xFFDF868B),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      bottomNavigationBar: const VendorNav(1),
      appBar: AppBar(
        title: Text(
          'Product Details',
          style: GoogleFonts.poppins(fontWeight: FontWeight.w700),
        ),
        actions: [
          IconButton(
            icon: const Icon(
              LucideIcons.trash2,
              size: 22,
              color: PassColor(0xFFC2343C, 0xFFDF868B),
            ),
            tooltip: tr('Delete Draft'),
            onPressed: _confirmDelete,
          ),
          IconButton(
            icon: const Icon(
              LucideIcons.pencil,
              size: 22,
              color: VendorColors.primaryOrange,
            ),
            tooltip: tr('Edit Product'),
            onPressed: _navigateToEdit,
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: AppBackground(
        showAmbientGlow: false,
        child: ResponsiveLayout(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Product Header Card
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: VendorColors.cardBg,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: VendorColors.border),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 72,
                        height: 72,
                        decoration: BoxDecoration(
                          color: VendorColors.lightOrange,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: VendorColors.borderSubtle),
                        ),
                        child: _product.imagePath != null
                            ? ClipRRect(
                                borderRadius: BorderRadius.circular(14 - 1),
                                child: LocalPhoto(
                                  path: _product.imagePath!,
                                  iconSize: 32,
                                ),
                              )
                            : const Center(
                                child: Icon(
                                  LucideIcons.package,
                                  size: 32,
                                  color: VendorColors.primaryOrange,
                                ),
                              ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            ProductStatusBadge(status: _product.draftStatus),
                            const SizedBox(height: 6),
                            Text(
                              _product.productName,
                              style: GoogleFonts.poppins(
                                fontSize: 16.5,
                                fontWeight: FontWeight.w800,
                                color: VendorColors.primaryText,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              _product.brandName != null &&
                                      _product.brandName!.isNotEmpty
                                  ? '${_product.brandName} • ${_product.categoryName}'
                                  : _product.categoryName,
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

                const SizedBox(height: 16),

                // Pricing Card
                ProductPriceCard(
                  sellingPrice: _product.sellingPrice,
                  mrp: _product.mrp,
                  unitLabel: _product.unit.label,
                ),

                const SizedBox(height: 16),

                // Product Description & Variants Card
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: VendorColors.cardBg,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: VendorColors.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Product Overview',
                        style: GoogleFonts.poppins(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: VendorColors.primaryText,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        _product.description,
                        style: GoogleFonts.poppins(
                          fontSize: 13,
                          fontWeight: FontWeight.w400,
                          color: VendorColors.secondaryText,
                          height: 1.45,
                        ),
                      ),
                      const SizedBox(height: 14),
                      const Divider(
                        height: 1,
                        color: VendorColors.borderSubtle,
                      ),
                      const SizedBox(height: 12),
                      _buildDetailRow('Measurement Unit', _product.unit.label),
                      const SizedBox(height: 8),
                      _buildDetailRow(
                        'Variants Configured',
                        _product.variants != null &&
                                _product.variants!.isNotEmpty
                            ? _product.variants!
                            : 'Standard / Single Option',
                      ),
                      const SizedBox(height: 8),
                      _buildDetailRow(
                        'Draft Availability',
                        _product.isAvailable
                            ? 'Marked Available'
                            : 'Marked Unavailable',
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 16),

                PrimaryButton(
                  text: 'Edit Product Details',
                  onPressed: _navigateToEdit,
                ),

                const SizedBox(height: 10),

                PrimaryButton(
                  text: 'Back to Product Catalog',
                  variant: ButtonVariant.secondary,
                  onPressed: () => Navigator.pop(context),
                ),

                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.poppins(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: VendorColors.secondaryText,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          value,
          style: GoogleFonts.poppins(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: VendorColors.primaryText,
          ),
        ),
      ],
    );
  }
}
