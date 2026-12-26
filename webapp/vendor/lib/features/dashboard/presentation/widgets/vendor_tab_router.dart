import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;

import '../../../../core/api/vendor_api.dart';
import '../../../../core/i18n/app_i18n.dart';

import '../../../../core/widgets/vendor_category_card.dart';
import '../../../account/data/vendor_account_store.dart';
import '../../../account/presentation/screens/vendor_account_screen.dart';
import '../../../finance/presentation/screens/vendor_earnings_screen.dart';
import '../../../vendor_registration/data/models/vendor_registration_draft.dart';
import '../screens/vendor_activity_screen.dart';
import '../screens/vendor_event_dashboard_screen.dart';
import '../screens/vendor_main_dashboard_screen.dart';
import '../screens/vendor_service_dashboard_screen.dart';
import '../screens/vendor_shop_dashboard_screen.dart';
import 'vendor_bottom_navigation.dart';

/// Footer tabs: 0 Home, 1 Business, 2 Passwala Pay, 3 Activity, 4 Profile.
///
/// Every tab page shows the same footer. Switching tabs replaces the pages
/// above Home, so the footer never disappears and Back returns to Home.
Future<void> openVendorTab(
  BuildContext context,
  int index,
  VendorRegistrationDraft draft,
) async {
  final nav = Navigator.of(context);
  if (index == 0) {
    nav.popUntil((route) => route.isFirst);
    return;
  }
  await nav.pushAndRemoveUntil(
    MaterialPageRoute(builder: (_) => vendorTabPage(index, draft)),
    (route) => route.isFirst,
  );
}

/// The page behind a footer tab.
Widget vendorTabPage(int index, VendorRegistrationDraft draft) {
  switch (index) {
    case 1:
      return vendorBusinessPage(draft);
    case 2:
      return const VendorEarningsScreen();
    case 3:
      return VendorActivityScreen(draft: draft);
    case 4:
      return VendorAccountScreen(draft: draft);
    default:
      return VendorMainDashboardScreen(draft: draft);
  }
}

/// The "Business" tab: the hub of the vendor's own category.
Widget vendorBusinessPage(VendorRegistrationDraft draft) {
  switch (draft.vendorType) {
    case VendorCategoryType.retailShop:
      return VendorShopDashboardScreen(draft: draft);
    case VendorCategoryType.localServices:
      return VendorServiceDashboardScreen(draft: draft);
    case VendorCategoryType.eventOrganizer:
      return VendorEventDashboardScreen(draft: draft);
  }
}

/// The footer for every page opened from a tab, so it never disappears.
///
/// Shown only once the vendor may use Home: sign-up, approval and rider pages
/// share some of these screens and have no vendor footer.
class VendorNav extends StatelessWidget {
  /// The tab this page belongs to.
  final int index;

  /// The page's own Save bar, kept above the footer.
  final Widget? above;

  /// A form: ask before leaving, because typed text would be lost.
  final bool form;

  const VendorNav(this.index, {super.key, this.above, this.form = false});

  Future<void> _go(BuildContext context, int tab) async {
    if (form) {
      final leave = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Leave this page?'),
          content: const Text('What you typed here is not saved yet.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Stay'),
            ),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Leave'),
            ),
          ],
        ),
      );
      if (leave != true || !context.mounted) return;
    }
    await openVendorTab(context, tab, VendorAccountStore.instance.activeDraft);
  }

  @override
  Widget build(BuildContext context) {
    final p = VendorApi.instance.profile;
    if (p == null || p.isRider || !p.canOpenHome) {
      return above ?? const SizedBox.shrink();
    }
    final nav = VendorBottomNavigation(
      currentIndex: index,
      onTabSelected: (i) => _go(context, i),
    );
    if (above == null) return nav;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        MediaQuery.removePadding(
          context: context,
          removeBottom: true,
          child: above!,
        ),
        nav,
      ],
    );
  }
}
