import 'package:passwala/theme/pass_theme.dart';
import 'dart:async';

import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import 'package:flutter/services.dart';
import 'package:passwala/theme/pass_fonts.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';

import '../constants/app_colors.dart';
import '../i18n/app_i18n.dart';
import 'pass_qr.dart';
import 'pass_toon.dart';

/// What the server's upi:// link says: who is paid, how much, which payment.
class UpiRequest {
  const UpiRequest({required this.link, required this.upiId, required this.name, required this.amount, required this.reference});

  final Uri link;
  final String upiId;
  final String name;
  final String amount;
  final String reference;

  /// null when [url] is not a complete UPI payment link.
  static UpiRequest? parse(String? url) {
    final u = url == null ? null : Uri.tryParse(url);
    if (u == null || u.scheme != 'upi') return null;
    final q = u.queryParameters;
    final id = q['pa'] ?? '', amount = q['am'] ?? '';
    if (!id.contains('@') || double.tryParse(amount) == null) return null;
    return UpiRequest(link: u, upiId: id, name: q['pn'] ?? 'Passwala', amount: amount, reference: q['tn'] ?? '');
  }

  /// The same payment for one UPI app. The text after "?" is kept as it is.
  Uri forApp(String prefix) => Uri.parse('$prefix?${link.query}');
}

/// The Passwala Pay page: exact amount, QR, UPI apps, UPI ID and a clock.
/// The caller asks the server whether the money arrived; this only shows it.
class PasswalaPayView extends StatefulWidget {
  const PasswalaPayView({super.key, required this.request, this.expiresAt});

  final UpiRequest request;
  final DateTime? expiresAt;

  @override
  State<PasswalaPayView> createState() => _PasswalaPayViewState();
}

class _PasswalaPayViewState extends State<PasswalaPayView> {
  static final _apps = <(String, String, Color)>[
    // Google Pay listens to another address on an iPhone.
    ('GPay', defaultTargetPlatform == TargetPlatform.iOS ? 'gpay://upi/pay' : 'tez://upi/pay', const PassColor(0xFF2A66B8, 0xFF82ABE3)),
    ('PhonePe', 'phonepe://pay', AppColors.violet),
    ('Paytm', 'paytmmp://pay', const PassColor(0xFF2A66B8, 0xFF82ABE3)),
    ('Other', 'upi://pay', AppColors.primary),
  ];

  Timer? _clock;
  String? _copied;
  String? _problem;

  @override
  void initState() {
    super.initState();
    if (widget.expiresAt != null) {
      _clock = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() {});
      });
    }
  }

  @override
  void dispose() {
    _clock?.cancel();
    super.dispose();
  }

  Duration get _left {
    final d = widget.expiresAt?.difference(DateTime.now()) ?? Duration.zero;
    return d.isNegative ? Duration.zero : d;
  }

  bool get _over => widget.expiresAt != null && _left == Duration.zero;

  Future<void> _open(String prefix) async {
    setState(() => _problem = null);
    // The chosen app first; if it is not on the phone, let the phone offer any.
    for (final p in {prefix, 'upi://pay'}) {
      try {
        if (await launchUrl(widget.request.forApp(p), mode: LaunchMode.externalApplication)) return;
      } catch (_) {}
    }
    if (mounted) setState(() => _problem = 'No UPI app opened. Scan the QR or copy the UPI ID.');
  }

  Future<void> _copy(String what, String text) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (mounted) setState(() => _copied = what);
  }

  TextStyle _t(double size, FontWeight w, [Color c = AppColors.textPrimary]) =>
      GoogleFonts.poppins(fontSize: size, fontWeight: w, color: c);

  @override
  Widget build(BuildContext context) {
    final r = widget.request;
    final s = _left.inSeconds;
    final clock = '${(s ~/ 60).toString().padLeft(2, '0')}:${(s % 60).toString().padLeft(2, '0')}';
    if (_over) {
      return Column(
        children: [
          const Center(child: PassToon(Toon.rupi, size: 130, mood: ToonMood.thinking)),
          const SizedBox(height: 8),
          Text('This QR has expired', style: _t(16, FontWeight.w800)),
          const SizedBox(height: 4),
          Text(
            'Do not pay on it now. If you already paid, enter the UTR below.',
            textAlign: TextAlign.center,
            style: _t(12.5, FontWeight.w500, AppColors.textSecondary),
          ),
        ],
      );
    }
    return Column(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
          decoration: BoxDecoration(
            gradient: const LinearGradient(colors: [PassColor(0xFFD9F6F6, 0xFF203737), PassColor(0xFFFDEBDC, 0xFF3C2A1B)]),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const PassColor(0xFFCDEBEC, 0xFF385152)),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Pay exactly', style: _t(12, FontWeight.w500, AppColors.textSecondary)),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text('₹${r.amount}', key: const Key('pay-amount'), style: _t(30, FontWeight.w800, AppColors.primary)),
                    ),
                    Text(
                      'Do not change the amount.',
                      style: _t(11, FontWeight.w500, AppColors.textSecondary),
                    ),
                  ],
                ),
              ),
              const PassToon(Toon.rupi, size: 84),
            ],
          ),
        ),
        const SizedBox(height: 14),
        PassQr(key: const Key('pay-qr'), r.link.toString()),
        const SizedBox(height: 8),
        Text(
          'Scan with any UPI app',
          textAlign: TextAlign.center,
          style: _t(12, FontWeight.w600, AppColors.textSecondary),
        ),
        if (widget.expiresAt != null) ...[
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(LucideIcons.timer, size: 14, color: AppColors.primary),
              const SizedBox(width: 5),
              Text(clock, style: _t(13, FontWeight.w700, AppColors.primary)),
            ],
          ),
        ],
        const SizedBox(height: 14),
        Row(
          children: [
            for (final (i, a) in _apps.indexed) ...[
              if (i > 0) const SizedBox(width: 8),
              Expanded(
                child: Material(
                  color: AppColors.raised,
                  borderRadius: BorderRadius.circular(14),
                  child: InkWell(
                    key: Key('pay-app-${a.$1}'),
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => _open(a.$2),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 4),
                      child: Column(
                        children: [
                          Icon(a.$1 == 'Other' ? LucideIcons.ellipsis : LucideIcons.smartphone, size: 19, color: a.$3),
                          const SizedBox(height: 5),
                          FittedBox(fit: BoxFit.scaleDown, child: Text(a.$1, style: _t(11.5, FontWeight.w700))),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
        if (_problem != null) ...[
          const SizedBox(height: 8),
          Text(_problem!, textAlign: TextAlign.center, style: _t(12, FontWeight.w600, const PassColor(0xFFC2343C, 0xFFDF868B))),
        ],
        const SizedBox(height: 12),
        _row('UPI ID', r.upiId, 'id', const Key('pay-upi-id')),
        const SizedBox(height: 8),
        _row('Amount', '₹${r.amount}', 'amount', const Key('pay-copy-amount'), copy: r.amount),
      ],
    );
  }

  Widget _row(String label, String value, String what, Key key, {String? copy}) {
    final done = _copied == what;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 4, 4, 4),
      decoration: BoxDecoration(
        color: AppColors.lightBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Text(label, style: _t(12, FontWeight.w500, AppColors.textSecondary)),
          const SizedBox(width: 10),
          Expanded(
            // The whole UPI ID must be readable, so it shrinks instead of being cut.
            child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerRight, child: Text(value, maxLines: 1, style: _t(13, FontWeight.w700))),
          ),
          TextButton.icon(
            key: key,
            onPressed: () => _copy(what, copy ?? value),
            icon: Icon(done ? LucideIcons.check : LucideIcons.copy, size: 15),
            label: Text(done ? 'Copied' : 'Copy'),
          ),
        ],
      ),
    );
  }
}
