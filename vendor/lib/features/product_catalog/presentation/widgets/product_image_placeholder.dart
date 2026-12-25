import 'package:passwala_vendor/core/theme/pass_theme.dart';
import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import '../../../../core/i18n/app_i18n.dart';
import 'package:passwala_vendor/core/theme/pass_fonts.dart';
import '../../../../core/theme/vendor_colors.dart';
import '../../../../core/widgets/photo_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Product photo box: take a photo or choose one from the gallery.
class ProductImagePlaceholder extends StatelessWidget {
  final String? imageName;
  final ValueChanged<String?> onImageSelected;

  const ProductImagePlaceholder({
    super.key,
    required this.imageName,
    required this.onImageSelected,
  });

  Future<void> _pick(BuildContext context) async {
    final path = await pickVendorPhoto(context, title: 'Add product photo');
    if (path != null) onImageSelected(path);
  }

  @override
  Widget build(BuildContext context) {
    final hasImage = imageName != null && imageName!.isNotEmpty;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: hasImage ? VendorColors.cardBg : VendorColors.surfaceSubtle,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: hasImage
              ? VendorColors.primaryOrange.withValues(alpha: 0.4)
              : VendorColors.border,
          width: hasImage ? 1.4 : 1.0,
        ),
      ),
      child: Column(
        children: [
          if (hasImage) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: LocalPhoto(
                path: imageName!,
                height: 170,
                width: double.infinity,
                iconSize: 38,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                OutlinedButton.icon(
                  onPressed: () => _pick(context),
                  icon: const Icon(LucideIcons.refreshCw, size: 16),
                  label: const Text('Replace'),
                  style: OutlinedButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    foregroundColor: VendorColors.primaryOrange,
                    side: const BorderSide(color: VendorColors.primaryOrange),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                OutlinedButton.icon(
                  onPressed: () => onImageSelected(null),
                  icon: const Icon(LucideIcons.trash2, size: 16),
                  label: const Text('Remove'),
                  style: OutlinedButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    foregroundColor: const PassColor(0xFFC2343C, 0xFFDF868B),
                    side: const BorderSide(
                      color: PassColor(0xFFF2C4C6, 0xFF573234),
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
              ],
            ),
          ] else ...[
            InkWell(
              onTap: () => _pick(context),
              borderRadius: BorderRadius.circular(12),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: 20,
                  horizontal: 16,
                ),
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: const BoxDecoration(
                        color: VendorColors.cardBg,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        LucideIcons.imagePlus,
                        size: 28,
                        color: VendorColors.primaryOrange,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Add product photo',
                      style: GoogleFonts.poppins(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: VendorColors.primaryOrange,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Take a photo or choose from gallery',
                      style: GoogleFonts.poppins(
                        fontSize: 11.5,
                        color: VendorColors.secondaryText,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
