import 'package:passwala/theme/pass_theme.dart';
import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import 'package:flutter/services.dart';
import 'package:passwala/theme/pass_fonts.dart';
import '../constants/app_colors.dart';
import '../i18n/app_i18n.dart';
import '../utils/format.dart';
import '../services/api_service.dart';
import '../utils/quick_actions.dart';
import '../utils/share_poster.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// How a bill is divided: everyone pays the same, and the few paise left over
/// are added to the first people, so the shares always add up to the total.
List<double> splitEqually(double total, int people) {
  if (people < 1) return const [];
  final paise = (total * 100).round();
  final base = paise ~/ people;
  final extra = paise - base * people;
  return [for (var i = 0; i < people; i++) (base + (i < extra ? 1 : 0)) / 100];
}

/// Opens the "Split Bill" sheet for [amount].
Future<void> showSplitBillSheet(
  BuildContext context, {
  required double amount,
  String title = 'Bill',
  int people = 2,
  void Function(String message)? onShare,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (_) =>
        _SplitBillSheet(
          amount: amount,
          title: title,
          people: people,
          onShare: onShare,
        ),
  );
}

class _SplitBillSheet extends StatefulWidget {
  const _SplitBillSheet({
    required this.amount,
    required this.title,
    required this.people,
    this.onShare,
  });
  final int people;
  final double amount;
  final String title;
  final void Function(String message)? onShare;

  @override
  State<_SplitBillSheet> createState() => _SplitBillSheetState();
}

class _SplitBillSheetState extends State<_SplitBillSheet> {
  late final TextEditingController _amount = TextEditingController(
    text: widget.amount > 0 ? _plain(widget.amount) : '',
  );
  late int _people = widget.people.clamp(2, 30);
  final _upi = TextEditingController();
  String? _upiError;
  bool _askedUpi = false;
  String? _payerName;
  String? _payerPhone;

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      final saved = p.getString(_upiKey);
      if (mounted && saved != null && _upi.text.isEmpty) {
        setState(() => _upi.text = saved);
      }
    });
    // Who is asking for the money: their name and number go in the message.
    ApiService().getCurrentUser().then((u) {
      if (!mounted || u == null) return;
      setState(() {
        _payerName = (u['fullName'] ?? u['full_name'] ?? u['name'])?.toString();
        _payerPhone = (u['phone'] ?? u['phoneNumber'])?.toString();
      });
    });
  }

  static const _upiKey = 'split_upi_id';

  static String _plain(double v) =>
      v == v.truncateToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);

  double get _total => double.tryParse(_amount.text.trim()) ?? 0;

  @override
  void dispose() {
    _amount.dispose();
    _upi.dispose();
    super.dispose();
  }

  double get _each => splitEqually(_total, _people).first;

  Future<void> _share() async {
    final upi = _upi.text.trim();
    if (upi.isNotEmpty && !isUpiId(upi)) {
      setState(() => _upiError = 'Enter a UPI ID like name@okaxis.');
      return;
    }
    // Without a UPI ID there is no QR: ask once, then send it anyway.
    if (upi.isEmpty && !_askedUpi) {
      setState(() {
        _askedUpi = true;
        _upiError = 'Add your UPI ID to send a payment QR. Tap again to send without it.';
      });
      return;
    }
    setState(() => _upiError = null);
    final message = _message();
    if (widget.onShare != null) return widget.onShare!(message);
    if (upi.isNotEmpty) {
      final p = await SharedPreferences.getInstance();
      await p.setString(_upiKey, upi);
    }
    final who = (_payerName ?? '').trim();
    final each = _each, total = _total, people = _people;
    await QuickActions.shareWithImage(
      message,
      () => drawSharePoster(
        heading: 'PASSWALA SPLIT BILL',
        title: widget.title,
        rows: [
          ('Total', Fmt.rupees(total)),
          ('People', '$people'),
          if (who.isNotEmpty) ('Pay to', who),
        ],
        bigLabel: 'Each person pays',
        big: Fmt.rupees(each),
        qr: upi.isEmpty
            ? null
            : upiPayLink(upiId: upi, name: who, amount: each, note: widget.title),
        code: upi.isEmpty ? null : upi,
        note: upi.isEmpty
            ? null
            : 'Scan with Paytm, GPay, PhonePe or any UPI app. The amount is filled in.',
      ),
      'passwala-split-bill.png',
    );
  }

  String _message() {
    final each = _each;
    final upi = _upi.text.trim();
    final phone = (_payerPhone ?? '').replaceAll(RegExp(r'\D'), '');
    final ten = phone.length > 10 ? phone.substring(phone.length - 10) : phone;
    final who = (_payerName ?? '').trim();
    return [
      '💸 Split Bill · ${widget.title}',
      'Total: ${Fmt.rupees(_total)} · $_people people',
      'Each person pays: ${Fmt.rupees(each)}',
      '',
      if (who.isNotEmpty || ten.isNotEmpty)
        'Please pay your share to ${who.isEmpty ? 'me' : who}${ten.isEmpty ? '' : ' (+91 $ten)'}.',
      if (upi.isNotEmpty) 'Paytm / UPI ID: $upi (or scan the QR code)',
      'Passwala Pay: open the Passwala app > Passwala Pay > Send money${ten.isEmpty ? '' : ' > $ten'}.',
      '',
      'Passwala: everything you need, near you. ${ApiService.siteBaseUrl}',
    ].join('\n');
  }

  @override
  Widget build(BuildContext context) {
    final shares = splitEqually(_total, _people);
    final top = shares.isEmpty ? 0.0 : shares.first;
    final bottom = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 12, 20, 20 + bottom),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 44,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [
                        AppColors.primaryGradientStart,
                        AppColors.primaryGradientEnd,
                      ],
                    ),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(
                    Icons.call_split_rounded,
                    color: AppColors.textPrimary,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Split Bill',
                        style: GoogleFonts.poppins(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      Text(
                        'Split this bill with friends',
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            Text(
              'Bill amount',
              style: GoogleFonts.poppins(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 6),
            TextField(
              key: const Key('split-amount'),
              controller: _amount,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                LengthLimitingTextInputFormatter(10),
              ],
              onChanged: (_) => setState(() {}),
              style: GoogleFonts.poppins(
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
              decoration: InputDecoration(
                prefixText: '₹ ',
                filled: true,
                fillColor: AppColors.lightBg,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: AppColors.border),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Number of people',
                    style: GoogleFonts.poppins(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                _roundBtn(
                  LucideIcons.minus,
                  _people > 2
                      ? () => setState(() => _people = (_people - 1).clamp(2, 30))
                      : null,
                  const Key('split-minus'),
                ),
                SizedBox(
                  width: 44,
                  child: Center(
                    child: Text(
                      '$_people',
                      style: GoogleFonts.poppins(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
                _roundBtn(
                  LucideIcons.plus,
                  _people < 30
                      ? () => setState(() => _people = (_people + 1).clamp(2, 30))
                      : null,
                  const Key('split-plus'),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.lightOrange,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: const PassColor(0xFFCDEBEC, 0xFF385152)),
              ),
              child: Column(
                children: [
                  Text(
                    'Each person pays',
                    style: GoogleFonts.poppins(
                      fontSize: 12.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    Fmt.rupees(top),
                    key: const Key('split-each'),
                    style: GoogleFonts.poppins(
                      fontSize: 30,
                      fontWeight: FontWeight.w800,
                      color: AppColors.primary,
                    ),
                  ),
                  if (shares.isNotEmpty && shares.last != top)
                    Text(
                      '${Fmt.rupees(shares.last)} × ${shares.where((s) => s == shares.last).length}',
                      style: GoogleFonts.poppins(
                        fontSize: 11.5,
                        color: AppColors.textSecondary,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              key: const Key('split-upi'),
              controller: _upi,
              keyboardType: TextInputType.emailAddress,
              autocorrect: false,
              onChanged: (_) => setState(() => _upiError = null),
              decoration: InputDecoration(
                labelText: 'Your UPI ID',
                hintText: 'name@okaxis',
                helperText: 'Friends get a Paytm / UPI QR code to pay you',
                helperMaxLines: 2,
                errorText: _upiError,
                errorMaxLines: 3,
                filled: true,
                fillColor: AppColors.lightBg,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: AppColors.border),
                ),
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton.icon(
                key: const Key('split-share'),
                onPressed: _total > 0
                    ? _share
                    : null,
                icon: const Icon(LucideIcons.share2, size: 19),
                label: Text(
                  'Send split request',
                  style: GoogleFonts.poppins(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.action,
                  foregroundColor: AppColors.onAction,
                  shape: const StadiumBorder(),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _roundBtn(IconData icon, VoidCallback? onTap, Key key) {
    return Material(
      color: onTap == null ? AppColors.border : AppColors.lightOrange,
      shape: const CircleBorder(),
      child: InkWell(
        key: key,
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Icon(
            icon,
            size: 22,
            color: onTap == null ? AppColors.textMuted : AppColors.primary,
          ),
        ),
      ),
    );
  }
}

/// A small outlined "Split Bill" button used next to totals.
class SplitBillButton extends StatelessWidget {
  const SplitBillButton({
    super.key,
    required this.amount,
    this.title = 'Bill',
    this.people = 2,
    this.expanded = true,
    this.onShare,
  });

  final double amount;
  final String title;

  /// How many people the sheet starts with.
  final int people;
  final bool expanded;
  final void Function(String message)? onShare;

  @override
  Widget build(BuildContext context) {
    final button = OutlinedButton.icon(
      key: const Key('split-bill-button'),
      onPressed: () =>
          showSplitBillSheet(
            context,
            amount: amount,
            title: title,
            people: people,
            onShare: onShare,
          ),
      icon: const Icon(Icons.call_split_rounded, size: 18),
      label: Text(
        'Split Bill',
        style: GoogleFonts.poppins(fontSize: 13.5, fontWeight: FontWeight.w700),
      ),
      style: OutlinedButton.styleFrom(
        shape: const StadiumBorder(),
        minimumSize: const Size(0, 46),
        backgroundColor: AppColors.lightOrange,
      ),
    );
    return expanded ? SizedBox(width: double.infinity, child: button) : button;
  }
}
