import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:passwala_vendor/core/theme/pass_fonts.dart';

import '../../../../core/i18n/app_i18n.dart';
import '../../../../core/theme/vendor_colors.dart';
import '../../../../core/widgets/app_background.dart';
import '../../../../core/widgets/responsive_layout.dart';
import '../../../../core/widgets/support_email_card.dart';
import '../../../dashboard/presentation/widgets/vendor_tab_router.dart';
import '../../data/models/faq_item.dart';
import '../../data/vendor_support_store.dart';
import '../widgets/faq_expandable_card.dart';

TextStyle _t(double size, FontWeight w) => GoogleFonts.poppins(
  fontSize: size,
  fontWeight: w,
  color: VendorColors.primaryText,
);

/// Help: a short list of topics, and our email.
class VendorHelpCenterScreen extends StatelessWidget {
  const VendorHelpCenterScreen({super.key});

  static IconData _icon(FaqCategory c) => switch (c) {
    FaqCategory.accountVerification => LucideIcons.user,
    FaqCategory.productsInventory => LucideIcons.package,
    FaqCategory.orders => LucideIcons.shoppingBag,
    FaqCategory.servicesAppointments => LucideIcons.hammer,
    FaqCategory.eventsTickets => LucideIcons.ticket,
    FaqCategory.earningsPayouts => LucideIcons.wallet,
    FaqCategory.securityPrivacy => LucideIcons.shield,
  };

  @override
  Widget build(BuildContext context) {
    return _HelpPage(
      title: 'Help',
      children: [
        Text('All topics', style: _t(15, FontWeight.w700)),
        const SizedBox(height: 10),
        Material(
          color: VendorColors.cardBg,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: const BorderSide(color: VendorColors.border),
          ),
          child: Column(
            children: [
              for (final c in FaqCategory.values) ...[
                if (c.index > 0)
                  const Divider(
                    height: 1,
                    indent: 16,
                    endIndent: 16,
                    color: VendorColors.border,
                  ),
                ListTile(
                  key: Key('help-${c.name}'),
                  leading: Icon(
                    _icon(c),
                    size: 20,
                    color: VendorColors.primaryOrange,
                  ),
                  title: Text(c.label, style: _t(14, FontWeight.w600)),
                  trailing: const Icon(
                    LucideIcons.chevronRight,
                    size: 18,
                    color: VendorColors.secondaryText,
                  ),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => VendorHelpTopicScreen(c),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 22),
        Text('Need more help?', style: _t(15, FontWeight.w700)),
        const SizedBox(height: 10),
        const SupportEmailCard(),
      ],
    );
  }
}

/// The questions and answers of one topic.
class VendorHelpTopicScreen extends StatelessWidget {
  const VendorHelpTopicScreen(this.category, {super.key});

  final FaqCategory category;

  @override
  Widget build(BuildContext context) {
    return _HelpPage(
      title: category.label,
      children: [
        for (final faq in VendorSupportStore.instance.faqs)
          if (faq.category == category) FaqExpandableCard(faq: faq),
        const SizedBox(height: 12),
        const SupportEmailCard(),
      ],
    );
  }
}

class _HelpPage extends StatelessWidget {
  const _HelpPage({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Scaffold(
    bottomNavigationBar: const VendorNav(4),
    backgroundColor: Colors.transparent,
    appBar: AppBar(
      title: Text(title, style: _t(18, FontWeight.w700)),
      backgroundColor: Colors.transparent,
      elevation: 0,
      centerTitle: false,
      iconTheme: const IconThemeData(color: VendorColors.primaryText),
    ),
    body: AppBackground(
      showAmbientGlow: false,
      child: ResponsiveLayout(
        padding: EdgeInsets.zero,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: children,
        ),
      ),
    ),
  );
}
