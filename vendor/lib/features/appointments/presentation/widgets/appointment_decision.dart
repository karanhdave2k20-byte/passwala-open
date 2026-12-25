import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/i18n/app_i18n.dart';
import '../../../../core/state/vendor_account.dart';
import '../../../../core/state/vendor_sync.dart';
import '../../../../core/theme/pass_fonts.dart';
import '../../../../core/theme/pass_theme.dart';
import '../../../../core/theme/vendor_colors.dart';
import '../../data/models/vendor_appointment_draft.dart';

const _red = PassColor(0xFFC2343C, 0xFFDF868B);

/// Reject and Accept for a new booking request. Both save on the server, and
/// the customer is told at once.
class AppointmentDecisionButtons extends StatelessWidget {
  const AppointmentDecisionButtons({super.key, required this.appointment});

  final VendorAppointmentDraft appointment;

  Future<void> _accept(BuildContext context) async {
    final ok = await runOnServer(
      context,
      () => VendorSync.instance.setOrderStatus(appointment.id, 'confirmed'),
    );
    if (ok && context.mounted) {
      showVendorMessage(context, 'Booking accepted.', error: false);
    }
  }

  Future<void> _reject(BuildContext context) async {
    final reason = await showModalBottomSheet<AppointmentRejectionReason>(
      context: context,
      backgroundColor: VendorColors.cardBg,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => const _RejectSheet(),
    );
    if (reason == null || !context.mounted) return;
    final ok = await runOnServer(
      context,
      () => VendorSync.instance.setOrderStatus(
        appointment.id,
        'cancelled',
        reason: reason.label,
      ),
    );
    if (ok && context.mounted) {
      showVendorMessage(context, 'Booking rejected.', error: false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(24),
    );
    final style = GoogleFonts.poppins(
      fontSize: 14,
      fontWeight: FontWeight.w700,
    );
    return Row(
      children: [
        Expanded(
          flex: 2,
          child: OutlinedButton(
            key: Key('reject-${appointment.id}'),
            onPressed: () => _reject(context),
            style: OutlinedButton.styleFrom(
              foregroundColor: _red,
              side: const BorderSide(color: VendorColors.border),
              minimumSize: const Size.fromHeight(48),
              shape: shape,
              textStyle: style,
            ),
            child: const Text('Reject', maxLines: 1),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          flex: 3,
          child: ElevatedButton.icon(
            key: Key('accept-${appointment.id}'),
            onPressed: () => _accept(context),
            icon: const Icon(LucideIcons.check, size: 18),
            label: const Text('Accept', maxLines: 1),
            style: ElevatedButton.styleFrom(
              backgroundColor: VendorColors.action,
              foregroundColor: VendorColors.onAction,
              elevation: 0,
              minimumSize: const Size.fromHeight(48),
              shape: shape,
              textStyle: style,
            ),
          ),
        ),
      ],
    );
  }
}

class _RejectSheet extends StatelessWidget {
  const _RejectSheet();

  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Why do you reject this booking?',
            style: GoogleFonts.poppins(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: VendorColors.primaryText,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Tap a reason. The booking is cancelled for the customer.',
            style: GoogleFonts.poppins(
              fontSize: 13,
              color: VendorColors.secondaryText,
            ),
          ),
          const SizedBox(height: 10),
          for (final r in AppointmentRejectionReason.values)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(
                r.label,
                style: GoogleFonts.poppins(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                  color: VendorColors.primaryText,
                ),
              ),
              trailing: const Icon(
                LucideIcons.chevronRight,
                size: 18,
                color: VendorColors.tertiaryText,
              ),
              onTap: () => Navigator.of(context).pop(r),
            ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Keep the booking'),
          ),
        ],
      ),
    ),
  );
}

/// Opens the phone's dialer with the customer's number.
Future<void> callCustomer(BuildContext context, String phone) async {
  final ok = await launchUrl(Uri(scheme: 'tel', path: phone)).catchError((_) => false);
  if (!ok && context.mounted) showVendorMessage(context, 'Call $phone');
}
