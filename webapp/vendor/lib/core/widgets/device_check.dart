import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import '../i18n/app_i18n.dart';
import 'package:passwala_vendor/core/theme/pass_fonts.dart';

import '../api/vendor_api.dart';
import '../theme/vendor_colors.dart';
import 'recover_account.dart';

/// Runs a login. If the account was deleted less than 24 hours ago, asks to
/// recover it first. If the account is already logged in on another phone, asks
/// the vendor; on "Continue here" it runs again and that phone is logged out.
/// Any other error, or "Cancel", is rethrown as it was.
Future<T> loginWithDeviceCheck<T>(
  BuildContext context,
  Future<T> Function({required bool replaceOtherDevice, required bool recover})
  attempt, {
  bool recover = false,
}) async {
  try {
    return await attempt(replaceOtherDevice: false, recover: recover);
  } on VendorApiException catch (e) {
    if (e.code == 'ACCOUNT_DELETED' &&
        !recover &&
        e.data['recoverUntil'] != null &&
        context.mounted) {
      if (!await askRecoverAccount(context, e.data['recoverUntil'])) {
        throw const VendorApiException('Your account was not recovered.');
      }
      if (!context.mounted) rethrow;
      return loginWithDeviceCheck(context, attempt, recover: true);
    }
    if (e.code != 'DEVICE_IN_USE' || !context.mounted) rethrow;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          'Already logged in',
          style: GoogleFonts.poppins(fontWeight: FontWeight.w700),
        ),
        content: Text(
          'This business account is logged in on another phone. Continue '
          'here? That phone will be logged out.',
          style: GoogleFonts.poppins(fontSize: 14),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(
              'Cancel',
              style: GoogleFonts.poppins(color: VendorColors.secondaryText),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: VendorColors.action,
              foregroundColor: VendorColors.onAction,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(
              'Continue here',
              style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true) rethrow;
    return attempt(replaceOtherDevice: true, recover: recover);
  }
}
