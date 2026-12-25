import 'package:passwala_vendor/core/theme/vendor_colors.dart';
import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import '../i18n/app_i18n.dart';
import '../../features/vendor_registration/data/city_centres.dart';

import '../../features/account/data/vendor_account_store.dart';
import '../../features/approval/presentation/screens/vendor_approval_wait_screen.dart';
import '../../features/approval/presentation/screens/vendor_complete_profile_screen.dart';
import '../../features/dashboard/presentation/screens/vendor_main_dashboard_screen.dart';
import '../../features/onboarding/presentation/screens/vendor_welcome_screen.dart';
import '../../features/rider/presentation/screens/rider_home_screen.dart';
import '../../features/vendor_registration/data/models/vendor_registration_draft.dart';
import '../api/vendor_api.dart';
import '../widgets/vendor_category_card.dart';
import 'vendor_session.dart';

/// Server type ("shop" | "service" | "event") ↔ app type.
VendorCategoryType vendorTypeFromServer(String t) {
  switch (t) {
    case 'service':
      return VendorCategoryType.localServices;
    case 'event':
      return VendorCategoryType.eventOrganizer;
    default:
      return VendorCategoryType.retailShop;
  }
}

String vendorTypeToServer(VendorCategoryType t) {
  switch (t) {
    case VendorCategoryType.retailShop:
      return 'shop';
    case VendorCategoryType.localServices:
      return 'service';
    case VendorCategoryType.eventOrganizer:
      return 'event';
  }
}

/// The logged-in account as the draft the screens already use.
VendorRegistrationDraft draftFromProfile(
  VendorProfile p, {
  VendorRegistrationDraft? base,
}) {
  final type = vendorTypeFromServer(p.vendorType);
  final d = base ?? VendorRegistrationDraft();
  final draft = d.copyWith(
    vendorType: type,
    ownerLegalName: p.name,
    ownerMobile: p.phone,
    ownerEmail: p.email ?? '',
    businessName: p.businessName,
    businessContactMobile: d.businessContactMobile.isNotEmpty
        ? d.businessContactMobile
        : p.phone,
    businessContactEmail: d.businessContactEmail.isNotEmpty
        ? d.businessContactEmail
        : (p.email ?? ''),
    gstNumber: p.gstNumber,
    licenceNumber: p.licenceNumber,
    aadhaarLast4: p.aadhaarLast4,
    streetRoad: p.addressLine ?? d.streetRoad,
    city: p.city ?? d.city,
    state: p.state ?? d.state,
    pinCode: p.pincode ?? d.pinCode,
  );
  // The server has no map pin, so a pin that was not confirmed on this
  // device starts at the profile's city, not at the default city.
  final centre = cityCentre(draft.city);
  if (centre != null && !draft.mapLocationConfirmed) {
    return draft.copyWith(
      mapLatitude: centre.$1,
      mapLongitude: centre.$2,
      mapLocationPreviewLabel: draft.city,
    );
  }
  return draft;
}

/// Where a logged-in vendor belongs: the profile steps until it is 100% and
/// sent, the waiting screen until Passwala approves it, then the dashboard.
Widget vendorHomeFor(VendorProfile profile, VendorRegistrationDraft draft) {
  // A rider account has its own app: it never sees shop, service or event
  // screens, only the rider home.
  // Home opens only with a 100% profile, also for accounts approved before
  // the profile steps existed.
  if (profile.canOpenHome) {
    return profile.isRider
        ? const RiderHomeScreen()
        : VendorMainDashboardScreen(draft: draft);
  }
  if (profile.isWaiting && profile.profilePercent >= 100) {
    return const VendorApprovalWaitScreen();
  }
  return const VendorCompleteProfileScreen();
}

/// "Open dashboard" buttons go through here: they lead to Home only when the
/// account may open it, else to the step that is still missing.
void openHomeOrNextStep(BuildContext context) {
  final profile = VendorApi.instance.profile;
  if (VendorApi.instance.isLoggedIn && profile != null) {
    openDashboardFor(context, profile);
    return;
  }
  Navigator.of(context).pushAndRemoveUntil(
    MaterialPageRoute(builder: (_) => const VendorWelcomeScreen()),
    (route) => false,
  );
}

/// After a login or sign-up: opens the right screen (see [vendorHomeFor]) and
/// clears the screens behind it.
void openDashboardFor(BuildContext context, VendorProfile profile) {
  VendorSession.instance.selectedType = vendorTypeFromServer(
    profile.vendorType,
  );
  final draft = draftFromProfile(profile);
  VendorAccountStore.instance.updateDraft(draft);
  Navigator.of(context).pushAndRemoveUntil(
    MaterialPageRoute(builder: (_) => vendorHomeFor(profile, draft)),
    (route) => false,
  );
}

/// After a login: opens the account of the kind the person picked on the first
/// screen (Shop, Services, Events or Rider). One login can hold several
/// accounts, so when the server opened a different one, this switches to the
/// right one, or says plainly that this number has no such account and logs
/// out again. It never opens a rider app after "Events" was chosen.
Future<void> openAfterLogin(BuildContext context, VendorProfile profile) async {
  final s = VendorSession.instance;
  final wanted = s.riderFlow
      ? 'rider'
      : (s.selectedType == null ? null : vendorTypeToServer(s.selectedType!));
  if (wanted == null || profile.vendorType == wanted) {
    openDashboardFor(context, profile);
    return;
  }
  final label = wanted == 'rider'
      ? 'Rider'
      : vendorTypeFromServer(wanted).shortName;
  VendorProfile? match;
  try {
    final all = await VendorApi.instance.accounts().timeout(
      const Duration(seconds: 10),
    );
    for (final a in all) {
      if (a.vendorType == wanted) {
        match = await VendorApi.instance.switchAccount(a.id);
        break;
      }
    }
  } catch (_) {}
  if (!context.mounted) return;
  if (match != null) {
    openDashboardFor(context, match);
    return;
  }
  final has = profile.isRider
      ? 'Rider'
      : vendorTypeFromServer(profile.vendorType).shortName;
  await VendorApi.instance.logout();
  if (!context.mounted) return;
  showVendorMessage(
    context,
    'No $label account on this number. It has a $has account. '
    'Go back and pick $has, or sign up as $label with a new number.',
  );
}

/// Shows a short message at the bottom of the screen.
void showVendorMessage(BuildContext context, String text, {bool error = true}) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: error
            ? const Color(0xFFC94F55)
            : const Color(0xFF2A855D),
        content: Row(
          children: [
            Icon(
              error ? Icons.error_rounded : Icons.check_circle_rounded,
              color: VendorColors.onAction,
              size: 22,
            ),
            const SizedBox(width: 10),
            Expanded(child: Text(text)),
          ],
        ),
      ),
    );
}

/// Runs a server step behind a small "please wait" dialog. Shows the
/// server's message and returns false when it fails.
Future<bool> runOnServer(
  BuildContext context,
  Future<void> Function() action,
) async {
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => const PopScope(
      canPop: false,
      child: Center(child: CircularProgressIndicator()),
    ),
  );
  try {
    await action();
    if (context.mounted) Navigator.of(context, rootNavigator: true).pop();
    return true;
  } on VendorApiException catch (e) {
    if (context.mounted) {
      Navigator.of(context, rootNavigator: true).pop();
      showVendorMessage(context, e.message);
    }
    return false;
  }
}

/// Short order number for screens: the first 8 letters of the server id.
String shortOrderId(String id) =>
    id.length > 8 ? id.substring(0, 8).toUpperCase() : id.toUpperCase();
