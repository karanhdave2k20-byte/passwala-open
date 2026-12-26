import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import '../i18n/app_i18n.dart';
import 'package:flutter/services.dart';
import 'package:passwala_vendor/core/theme/pass_fonts.dart';
import 'package:url_launcher/url_launcher.dart';

import '../constants/support.dart';
import '../theme/vendor_colors.dart';

/// Passwala's support email. Tap opens the mail app; without one the address
/// is copied.
class SupportEmailCard extends StatelessWidget {
  const SupportEmailCard({super.key});

  Future<void> _open(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    var ok = false;
    try {
      ok = await launchUrl(
        Uri(scheme: 'mailto', path: kSupportEmail),
        mode: LaunchMode.externalApplication,
      );
    } catch (_) {}
    if (ok) return;
    await Clipboard.setData(const ClipboardData(text: kSupportEmail));
    messenger.showSnackBar(
      const SnackBar(content: Text('Email address copied.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: VendorColors.cardBg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: VendorColors.border),
      ),
      child: InkWell(
        key: const Key('support-email'),
        borderRadius: BorderRadius.circular(16),
        onTap: () => _open(context),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              const Icon(Icons.mail_outline_rounded, color: VendorColors.primaryOrange),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Email support',
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        color: VendorColors.secondaryText,
                      ),
                    ),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        kSupportEmail,
                        style: GoogleFonts.poppins(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: VendorColors.primaryText,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                color: VendorColors.secondaryText,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
