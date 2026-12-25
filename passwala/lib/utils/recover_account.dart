import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import '../i18n/app_i18n.dart';
import 'package:passwala/theme/pass_fonts.dart';

import '../constants/app_colors.dart';
import 'device_check.dart';

const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

/// "25 Dec, 3:40 PM" in the phone's time; empty when the date is missing.
String recoverTimeText(Object? iso) {
  final t = DateTime.tryParse('${iso ?? ''}')?.toLocal();
  if (t == null) return '';
  final h = t.hour % 12 == 0 ? 12 : t.hour % 12;
  final m = t.minute.toString().padLeft(2, '0');
  return '${t.day} ${_months[t.month - 1]}, $h:$m ${t.hour >= 12 ? 'PM' : 'AM'}';
}

/// The account was deleted less than 24 hours ago. True = recover it.
Future<bool> askRecoverAccount(BuildContext context, Object? recoverUntil) async {
  final until = recoverTimeText(recoverUntil);
  final yes = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      key: const Key('recover-account-dialog'),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Text(
        'Recover your account?',
        style: GoogleFonts.poppins(fontWeight: FontWeight.w800, fontSize: 17),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'You deleted this account. Recover it now and everything comes back as it was.',
            style: GoogleFonts.poppins(fontSize: 13.5, height: 1.45),
          ),
          if (until.isNotEmpty) ...[
            const SizedBox(height: 14),
            Text(
              'Data is erased for good on',
              style: GoogleFonts.poppins(
                fontSize: 12,
                color: AppColors.textSecondary,
              ),
            ),
            Text(
              until,
              style: GoogleFonts.poppins(
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: Text(
            'Not now',
            style: GoogleFonts.poppins(color: AppColors.textSecondary),
          ),
        ),
        ElevatedButton(
          key: const Key('recover-account-yes'),
          onPressed: () => Navigator.pop(ctx, true),
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.action,
            foregroundColor: AppColors.onAction,
          ),
          child: Text(
            'Recover account',
            style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
          ),
        ),
      ],
    ),
  );
  return yes == true;
}

/// Runs a login and asks what has to be asked: recover a deleted account
/// (within 24 hours), and log out another phone. [attempt] is the login call.
Future<Map<String, dynamic>> loginWithChecks(
  BuildContext context,
  Future<Map<String, dynamic>> Function({
    bool replaceOtherDevice,
    bool recover,
  })
  attempt,
) async {
  var result = await attempt();
  var recover = false;
  if (result['code'] == 'ACCOUNT_DELETED' && context.mounted) {
    recover = await askRecoverAccount(context, result['recoverUntil']);
    if (!recover) {
      return {...result, 'error': 'Your account was not recovered.'};
    }
    result = await attempt(recover: true);
  }
  if (!context.mounted) return result;
  return resolveDeviceConflict(
    context,
    result,
    () => attempt(replaceOtherDevice: true, recover: recover),
  );
}
