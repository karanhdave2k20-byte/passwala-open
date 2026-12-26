import 'package:passwala/theme/pass_theme.dart';
import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import '../i18n/app_i18n.dart';
import 'package:flutter/services.dart';
import 'package:passwala/theme/pass_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import '../constants/app_colors.dart';
import '../utils/format.dart';
import '../services/api_service.dart';
import '../widgets/depth3d.dart' show ConfettiBurst;
import '../widgets/pass_toon.dart';
import '../widgets/passwala_pay_view.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'help_support_screen.dart' show utrHelp;

/// Bottom sheets for Passwala Pay: add money and send money.
/// Both return true when the wallet changed, so the caller can reload it.
/// [amount] pre-fills the amount (e.g. what a ticket still needs).
Future<bool> showAddMoneySheet(BuildContext context, {double? amount}) async {
  final changed = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    isDismissible: false,
    enableDrag: false, // a swipe must not drop a payment in progress
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
    ),
    builder: (_) => _AddMoneySheet(initialAmount: amount),
  );
  return changed ?? false;
}

/// How a payment for one thing (a ticket, a service) ended.
class PayResult {
  const PayResult({
    this.credited = false,
    this.bookingId,
    this.bookingIds = const [],
    this.error,
    this.checking = false,
  });

  /// Passwala has the money.
  final bool credited;

  /// The server booked / paid it with that money.
  final String? bookingId;

  /// A cart: one order per shop.
  final List<String> bookingIds;

  /// The money arrived, but this could not be booked (it is kept as balance).
  final String? error;

  /// The customer paid; Passwala still has to see it in the bank.
  final bool checking;
}

/// Opens the UPI QR straight away for [amount]. [payFor] tells the server what
/// it is for, so it finishes the booking by itself when the money arrives.
Future<PayResult> showPaySheet(
  BuildContext context, {
  required double amount,
  required Map<String, dynamic> payFor,
}) async {
  final out = await showModalBottomSheet<Object>(
    context: context,
    isScrollControlled: true,
    isDismissible: false,
    enableDrag: false,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
    ),
    builder: (_) => _AddMoneySheet(initialAmount: amount, payFor: payFor),
  );
  if (out is PayResult) return out;
  return PayResult(credited: out == true);
}

enum PayWay { upi, balance }

/// How to pay [total]. Paytm / UPI goes straight to the QR, with nothing to
/// add to a wallet first. Only someone whose balance (a refund, money a friend
/// sent) covers it all is asked which one to use. Null: closed, or the reason
/// was shown.
Future<PayWay?> choosePayWay(
  BuildContext context,
  double total, {
  required void Function(String) onProblem,
}) async {
  final w = await ApiService().getWallet();
  if (!context.mounted) return null;
  if (!w.ok) {
    onProblem(w.error ?? 'Please try again.');
    return null;
  }
  final balance = Fmt.toDouble(w.data['balance']);
  final upi = w.data['topupAvailable'] == true;
  if (balance < total) {
    if (upi) return PayWay.upi;
    onProblem('Online payment is not available right now. Please try again later.');
    return null;
  }
  return showModalBottomSheet<PayWay>(
    context: context,
    backgroundColor: AppColors.surface,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
    ),
    builder: (ctx) => SafeArea(
      child: _sheetFrame(ctx, 'Pay ${Fmt.rupees(total)}', [
        if (upi) ...[
          _primaryButton(
            'Paytm / UPI',
            () => Navigator.pop(ctx, PayWay.upi),
          ),
          const SizedBox(height: 10),
        ],
        SizedBox(
          width: double.infinity,
          height: 50,
          child: OutlinedButton(
            key: const Key('pay-from-wallet'),
            onPressed: () => Navigator.pop(ctx, PayWay.balance),
            style: OutlinedButton.styleFrom(
              side: const BorderSide(color: AppColors.border),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                'Use my balance (${Fmt.rupees(balance)})',
                style: _t(14, FontWeight.w700),
              ),
            ),
          ),
        ),
      ]),
    ),
  );
}

Future<bool> showSendMoneySheet(BuildContext context) async {
  final changed = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
    ),
    builder: (_) => const _SendMoneySheet(),
  );
  return changed ?? false;
}

TextStyle _t(double size, FontWeight w, [Color? c]) => GoogleFonts.poppins(
  fontSize: size,
  fontWeight: w,
  color: c ?? AppColors.textPrimary,
);

Widget _sheetFrame(BuildContext context, String title, List<Widget> children) {
  return Padding(
    padding: EdgeInsets.fromLTRB(
      22,
      18,
      22,
      MediaQuery.of(context).viewInsets.bottom + 22,
    ),
    child: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 38,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.raised,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(title, style: _t(18, FontWeight.w800)),
          const SizedBox(height: 16),
          ...children,
        ],
      ),
    ),
  );
}

Widget _primaryButton(String label, VoidCallback? onTap, {bool busy = false}) {
  return SizedBox(
    width: double.infinity,
    height: 50,
    child: ElevatedButton(
      onPressed: busy ? null : onTap,
      style: ElevatedButton.styleFrom(
        shadowColor: const Color(0x14000000),
        backgroundColor: AppColors.action,
        foregroundColor: AppColors.onAction,
        elevation: 4,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      child: busy
          ? const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: AppColors.onAction,
              ),
            )
          : Text(label, style: _t(14, FontWeight.w700, AppColors.onAction)),
    ),
  );
}

InputDecoration _field(String label, {String? prefix, String? hint}) =>
    InputDecoration(
      labelText: label,
      hintText: hint,
      prefixText: prefix,
      filled: true,
      fillColor: AppColors.lightBg,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
      ),
    );

double? _amountOf(String text) {
  final v = double.tryParse(text.trim());
  if (v == null || v <= 0) return null;
  if ((v * 100 - (v * 100).round()).abs() > 1e-6) return null; // 2 decimals
  return v;
}

String _newKey() {
  final r = Random.secure();
  return List.generate(20, (_) => r.nextInt(36).toRadixString(36)).join();
}

// ---------------------------------------------------------------------------
//  Add money
// ---------------------------------------------------------------------------
class _AddMoneySheet extends StatefulWidget {
  final double? initialAmount;
  final Map<String, dynamic>? payFor; // set: pay for this, no amount step
  const _AddMoneySheet({this.initialAmount, this.payFor});

  @override
  State<_AddMoneySheet> createState() => _AddMoneySheetState();
}

class _AddMoneySheetState extends State<_AddMoneySheet> {
  late final _amount = TextEditingController(
    text: widget.initialAmount == null
        ? ''
        : (widget.initialAmount! == widget.initialAmount!.roundToDouble()
              ? widget.initialAmount!.toStringAsFixed(0)
              : widget.initialAmount!.toStringAsFixed(2)),
  );
  final _utr = TextEditingController();
  bool _upi = false; // own UPI: pay in a UPI app, then send the UTR
  bool _utrSent = false;
  bool _instant = false; // with the UTR the server accepts it at once
  bool _askedUtr = false;
  String _payable = ''; // exact amount to pay (own UPI adds paise)
  UpiRequest? _pay; // QR, UPI ID and apps for this payment
  DateTime? _expiresAt;
  final _api = ApiService();
  // One key per amount: tapping twice (or retrying after a bad network) gives
  // the same payment instead of a second one.
  String _key = _newKey();
  String? _keyAmount;

  bool _busy = false;
  String? _error;
  String? _paymentId; // set once a payment exists and we are waiting for it
  String _waitingText = '';
  bool _done = false;
  bool _closing = false;
  Timer? _poll;
  int _polls = 0;

  @override
  void initState() {
    super.initState();
    if (widget.payFor != null) {
      _busy = true;
      WidgetsBinding.instance.addPostFrameCallback((_) => _start());
    }
  }

  @override
  void dispose() {
    _poll?.cancel();
    _amount.dispose();
    _utr.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    final amount = _amountOf(_amount.text);
    if (amount == null) {
      setState(() => _error = 'Enter a valid amount.');
      return;
    }
    if (_keyAmount != _amount.text.trim()) {
      _key = _newKey();
      _keyAmount = _amount.text.trim();
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final r = await _api.startTopup(amount, _key, payFor: widget.payFor);
    if (!mounted) return;
    if (!r.ok) {
      setState(() {
        _busy = false;
        _error = r.error ?? 'Could not start the payment.';
      });
      return;
    }
    final payment = Map<String, dynamic>.from(r.data['payment'] as Map);
    final id = payment['id'].toString();
    final status = payment['status']?.toString();
    if (status == 'succeeded') return _finish(true);
    if (status == 'failed' || status == 'cancelled' || status == 'expired') {
      // An old attempt with this key ended: use a fresh key next time.
      _key = _newKey();
      setState(() {
        _busy = false;
        _error = 'That payment did not go through. Please try again.';
      });
      return;
    }

    if (payment['connector'] == 'sandbox') {
      final p = await _api.sandboxPay(id);
      if (!mounted) return;
      if (p.ok) {
        if (widget.payFor == null) return _finish(true);
        _paymentId = id;
        return _check();
      }
      setState(() {
        _busy = false;
        _error = p.error ?? 'Test payment failed.';
      });
      return;
    }

    final url = payment['redirect_url']?.toString();
    if (payment['connector'] == 'upi') {
      _payable = Fmt.toDouble(payment['amount']).toStringAsFixed(2);
      _pay = UpiRequest.parse(url);
      _expiresAt = DateTime.tryParse('${payment['expires_at']}');
      setState(() {
        _busy = false;
        _upi = true;
        _instant = payment['instantWithUtr'] == true;
        _paymentId = id;
        _utrSent = payment['status'] == 'processing';
        _waitingText = _utrSent
            ? _checkingText
            : _instant
            ? _instantText
            : 'After paying, come back here and tap "I have paid".';
      });
      _startPolling();
      return;
    }
    final uri = url == null ? null : Uri.tryParse(url);
    var opened = false;
    try {
      opened =
          uri != null &&
          await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {}
    if (!mounted) return;
    if (!opened) {
      setState(() {
        _busy = false;
        _error = 'Could not open the payment page.';
      });
      return;
    }
    setState(() {
      _busy = false;
      _paymentId = id;
      _waitingText =
          'Complete the payment in your browser or UPI app, then come back here.';
    });
    _startPolling();
  }

  static const _instantText =
      'After paying, enter the 12 digit UPI transaction ID (UTR) from your UPI app. It is confirmed at once.';

  String get _checkingText => widget.payFor == null
      ? 'Thanks! We are checking your payment. The money is added to your balance once it is confirmed. You can close this: you will get a notification.'
      : 'Thanks! We are checking your payment. As soon as it is confirmed, everything is done by itself. You can close this: you will get a notification.';

  /// "I have paid": works with or without the UTR.
  Future<void> _claim() async {
    if (_utr.text.trim().isNotEmpty) return _sendUtr();
    // The UTR confirms it at once: ask once, then let it go to a check by hand.
    if (_instant && !_askedUtr) {
      setState(() {
        _askedUtr = true;
        _error = 'Enter the 12 digit number to get it at once. No number? Tap "I have paid" again and we check it.';
      });
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final r = await _api.claimPaid(_paymentId!);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (r.ok) {
        _utrSent = true;
        _waitingText = _checkingText;
      } else {
        _error = r.error ?? 'Could not send this. Please try again.';
      }
    });
    if (r.ok) _startPolling();
  }

  void _startPolling() {
    _polls = 0;
    _poll?.cancel();
    _poll = Timer.periodic(const Duration(seconds: 3), (_) => _check());
  }

  Future<void> _sendUtr() async {
    final utr = _utr.text.replaceAll(RegExp(r'\s'), '');
    if (!RegExp(r'^\d{12}$').hasMatch(utr)) {
      setState(() => _error = 'Enter the 12 digit UTR number.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final r = await _api.submitUtr(_paymentId!, utr);
    if (!mounted) return;
    if (!r.ok) {
      setState(() {
        _busy = false;
        _error = r.error ?? 'Could not send the UTR.';
      });
      return;
    }
    setState(() {
      _busy = false;
      _utrSent = true;
      _instant = false;
      _waitingText = _checkingText;
    });
    _startPolling();
    if (r.data['status'] == 'succeeded') await _check(); // no wait for the timer
  }

  Future<void> _check() async {
    final id = _paymentId;
    if (id == null || _closing) return;
    // A UPI payment stays open for 30 minutes.
    if (++_polls > (_upi ? 620 : 200)) {
      _poll?.cancel();
      if (mounted) {
        setState(
          () => _waitingText =
              'Still waiting. If you paid, you will get a notification as soon as it is confirmed. You can close this.',
        );
      }
      return;
    }
    final r = await _api.getPayment(id);
    if (!mounted || !r.ok) return;
    final status = (r.data['payment'] as Map?)?['status']?.toString();
    if (status == 'succeeded') {
      if (widget.payFor == null) return _finish(true);
      final done = (r.data['payment'] as Map)['payFor'] as Map?;
      final state = done?['status']?.toString();
      if (state == 'pending' || state == 'running') return; // a moment more
      _poll?.cancel();
      _closing = true;
      Navigator.pop(
        context,
        PayResult(
          credited: true,
          bookingId: done?['bookingId']?.toString(),
          bookingIds: [
            for (final id in done?['bookingIds'] as List? ?? const []) '$id',
          ],
          error: done?['error']?.toString(),
        ),
      );
    } else if (status == 'failed' ||
        status == 'cancelled' ||
        status == 'expired') {
      _poll?.cancel();
      setState(() {
        _paymentId = null;
        _upi = false;
        _utrSent = false;
        _key = _newKey();
        _error = 'The payment was not completed.';
      });
    }
  }

  bool _showUtrHelp = false;

  /// Takes the 12 digit number out of whatever was copied in the UPI app.
  Future<void> _pasteUtr() async {
    final copied = (await Clipboard.getData(Clipboard.kTextPlain))?.text ?? '';
    final utr = RegExp(r'(?<!\d)\d{12}(?!\d)').firstMatch(copied)?[0];
    if (!mounted) return;
    setState(() {
      _error = utr == null ? 'No 12 digit number was copied.' : null;
      if (utr != null) _utr.text = utr;
    });
  }

  List<Widget> _utrField() => [
    TextField(
      key: const Key('pay-utr'),
      controller: _utr,
      keyboardType: TextInputType.number,
      inputFormatters: [
        FilteringTextInputFormatter.digitsOnly,
        LengthLimitingTextInputFormatter(12),
      ],
      decoration: _field(
        _instant
            ? 'UPI transaction ID (UTR)'
            : 'UTR number (optional, checks faster)',
        hint: '12 digits',
      ).copyWith(
        suffixIcon: TextButton(
          key: const Key('utr-paste'),
          onPressed: _pasteUtr,
          child: Text('Paste', style: _t(12.5, FontWeight.w700, AppColors.primary)),
        ),
      ),
    ),
    InkWell(
      key: const Key('utr-help'),
      onTap: () => setState(() => _showUtrHelp = !_showUtrHelp),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            const Icon(LucideIcons.circleHelp, size: 16, color: AppColors.primary),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                'What is a UTR and where do I find it?',
                style: _t(12.5, FontWeight.w600, AppColors.primary),
              ),
            ),
          ],
        ),
      ),
    ),
    if (_showUtrHelp)
      Text(
        utrHelp,
        style: _t(12, FontWeight.w500, AppColors.textSecondary).copyWith(height: 1.5),
      ),
    if (_error != null) ...[
      const SizedBox(height: 8),
      Text(
        _error!,
        style: _t(12, FontWeight.w600, const PassColor(0xFFC2343C, 0xFFDF868B)),
      ),
    ],
  ];

  void _finish(bool ok) {
    _poll?.cancel();
    setState(() {
      _busy = false;
      _done = ok;
      _paymentId = null;
    });
  }

  Future<void> _cancel() async {
    _closing = true;
    _poll?.cancel();
    final id = _paymentId;
    if (id != null) {
      // If it was already paid the server keeps it, and the wallet is credited.
      await _api.cancelPayment(id);
    }
    if (mounted) Navigator.pop(context, false);
  }

  @override
  Widget build(BuildContext context) {
    if (_done) {
      return _sheetFrame(context, 'Money added', [
        const Center(
          child: Stack(
            alignment: Alignment.center,
            children: [
              Positioned.fill(child: ConfettiBurst(height: 140)),
              PassToon(Toon.rupi, size: 140),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Center(
          child: Text(
            '₹${_payable.isEmpty ? _amount.text.trim() : _payable} is now in your Passwala Pay balance.',
            textAlign: TextAlign.center,
            style: _t(13, FontWeight.w500, AppColors.textSecondary),
          ),
        ),
        const SizedBox(height: 20),
        _primaryButton('Done', () => Navigator.pop(context, true)),
      ]);
    }
    if (_paymentId != null && _upi && !_utrSent) {
      return _sheetFrame(context, 'Pay by Paytm / UPI', [
        if (_pay != null) PasswalaPayView(request: _pay!, expiresAt: _expiresAt),
        const SizedBox(height: 14),
        Row(
          children: [
            const Icon(LucideIcons.info, size: 18, color: AppColors.primary),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                _waitingText,
                style: _t(12.5, FontWeight.w500, AppColors.textSecondary),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        ..._utrField(),
        const SizedBox(height: 16),
        _primaryButton('I have paid', _claim, busy: _busy),
        const SizedBox(height: 8),
        TextButton(
          onPressed: _cancel,
          child: Text(
            'I did not pay: cancel',
            style: _t(13, FontWeight.w600, AppColors.textSecondary),
          ),
        ),
      ]);
    }
    if (_paymentId != null) {
      return _sheetFrame(
        context,
        _upi ? 'Verifying payment' : 'Waiting for payment',
        [
          const Center(
            child: PassToon(Toon.rupi, size: 130, mood: ToonMood.thinking),
          ),
          const SizedBox(height: 12),
          Text(
            _waitingText,
            textAlign: TextAlign.center,
            style: _t(12.5, FontWeight.w500, AppColors.textSecondary),
          ),
          if (_upi && _instant) ...[
            const SizedBox(height: 16),
            ..._utrField(),
            const SizedBox(height: 12),
            _primaryButton('Confirm now', _sendUtr, busy: _busy),
          ],
          const SizedBox(height: 18),
          OutlinedButton(
            // After the UTR is sent the payment cannot be cancelled: just close.
            onPressed: _utrSent
                ? () {
                    _closing = true;
                    _poll?.cancel();
                    if (widget.payFor == null) {
                      Navigator.pop(context, false);
                    } else {
                      Navigator.pop(context, const PayResult(checking: true));
                    }
                  }
                : _cancel,
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(46),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: Text(
              _utrSent ? 'Close' : 'Cancel payment',
              style: _t(13, FontWeight.w700),
            ),
          ),
        ],
      );
    }
    if (widget.payFor != null) {
      return _sheetFrame(context, 'Pay by Paytm / UPI', [
        const Center(child: PassToon(Toon.rupi, size: 104)),
        const SizedBox(height: 16),
        if (_error == null)
          const Center(child: CircularProgressIndicator(color: AppColors.primary))
        else ...[
          Text(
            _error!,
            key: const Key('pay-error'),
            textAlign: TextAlign.center,
            style: _t(13, FontWeight.w600, const PassColor(0xFFC2343C, 0xFFDF868B)),
          ),
          const SizedBox(height: 16),
          _primaryButton('Try again', _start, busy: _busy),
        ],
        const SizedBox(height: 8),
        TextButton(
          onPressed: _busy ? null : () => Navigator.pop(context, false),
          child: Text(
            'Close',
            style: _t(13, FontWeight.w600, AppColors.textSecondary),
          ),
        ),
      ]);
    }
    return _sheetFrame(context, 'Add money to Passwala Pay', [
      const Center(child: PassToon(Toon.rupi, size: 104)),
      const SizedBox(height: 12),
      TextField(
        controller: _amount,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [
          FilteringTextInputFormatter.allow(RegExp(r'^\d{0,6}(\.\d{0,2})?')),
        ],
        decoration: _field('Amount', prefix: '₹ '),
        onChanged: (_) => setState(() => _error = null),
      ),
      const SizedBox(height: 12),
      Wrap(
        spacing: 8,
        children: [
          for (final v in const [100, 500, 1000, 2000])
            ActionChip(
              label: Text(
                '+₹$v',
                style: _t(12, FontWeight.w700, AppColors.primary),
              ),
              backgroundColor: AppColors.lightOrange,
              side: BorderSide.none,
              onPressed: () => setState(() {
                final cur = _amountOf(_amount.text) ?? 0;
                _amount.text = (cur + v).toStringAsFixed(
                  cur == cur.roundToDouble() ? 0 : 2,
                );
                _error = null;
              }),
            ),
        ],
      ),
      if (_error != null) ...[
        const SizedBox(height: 10),
        Text(_error!, style: _t(12, FontWeight.w600, const PassColor(0xFFC2343C, 0xFFDF868B))),
      ],
      const SizedBox(height: 18),
      _primaryButton('Add money', _start, busy: _busy),
      const SizedBox(height: 8),
      TextButton(
        onPressed: _busy ? null : () => Navigator.pop(context, false),
        child: Text(
          'Close',
          style: _t(13, FontWeight.w600, AppColors.textSecondary),
        ),
      ),
    ]);
  }
}

// ---------------------------------------------------------------------------
//  Send money
// ---------------------------------------------------------------------------
class _SendMoneySheet extends StatefulWidget {
  const _SendMoneySheet();

  @override
  State<_SendMoneySheet> createState() => _SendMoneySheetState();
}

class _SendMoneySheetState extends State<_SendMoneySheet> {
  final _phone = TextEditingController();
  final _amount = TextEditingController();
  final _note = TextEditingController();
  final _api = ApiService();

  bool _busy = false;
  String? _error;
  String? _receiverName; // masked name once the number was checked
  String? _checkedPhone;
  String? _sentTo;
  double? _sentAmount;

  @override
  void dispose() {
    _phone.dispose();
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _lookup() async {
    final phone = _phone.text.trim();
    if (!RegExp(r'^[6-9]\d{9}$').hasMatch(phone)) {
      setState(() => _error = 'Enter a valid 10 digit mobile number.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final r = await _api.lookupReceiver(phone);
    if (!mounted) return;
    if (!r.ok) {
      setState(() {
        _busy = false;
        _receiverName = null;
        _error = r.error ?? 'Could not check this number.';
      });
      return;
    }
    setState(() {
      _busy = false;
      _checkedPhone = phone;
      _receiverName = (r.data['receiver'] as Map?)?['name']?.toString();
    });
  }

  Future<void> _send() async {
    final amount = _amountOf(_amount.text);
    if (amount == null) {
      setState(() => _error = 'Enter a valid amount.');
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          'Send ₹${amount.toStringAsFixed(2)}?',
          style: _t(16, FontWeight.w800),
        ),
        content: Text(
          'To $_receiverName (${_checkedPhone!.substring(0, 2)}******${_checkedPhone!.substring(8)}). This cannot be undone.',
          style: _t(12.5, FontWeight.w500, AppColors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Send'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final note = _note.text.trim();
    final r = await _api.sendMoney(
      _checkedPhone!,
      amount,
      note.isEmpty ? null : note,
    );
    if (!mounted) return;
    if (!r.ok) {
      setState(() {
        _busy = false;
        _error = r.error ?? 'Could not send the money.';
      });
      return;
    }
    setState(() {
      _busy = false;
      _sentTo = _receiverName;
      _sentAmount = amount;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_sentTo != null) {
      return _sheetFrame(context, 'Money sent', [
        const Center(
          child: Stack(
            alignment: Alignment.center,
            children: [
              Positioned.fill(child: ConfettiBurst(height: 140)),
              PassToon(Toon.rupi, size: 140),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Center(
          child: Text(
            '₹${_sentAmount!.toStringAsFixed(2)} sent to $_sentTo.',
            textAlign: TextAlign.center,
            style: _t(13, FontWeight.w500, AppColors.textSecondary),
          ),
        ),
        const SizedBox(height: 20),
        _primaryButton('Done', () => Navigator.pop(context, true)),
      ]);
    }
    return _sheetFrame(context, 'Send money', [
      TextField(
        controller: _phone,
        enabled: _receiverName == null,
        keyboardType: TextInputType.phone,
        inputFormatters: [
          FilteringTextInputFormatter.digitsOnly,
          LengthLimitingTextInputFormatter(10),
        ],
        decoration: _field("Receiver's mobile number", prefix: '+91 '),
      ),
      if (_receiverName == null) ...[
        if (_error != null) ...[
          const SizedBox(height: 10),
          Text(
            _error!,
            style: _t(12, FontWeight.w600, const PassColor(0xFFC2343C, 0xFFDF868B)),
          ),
        ],
        const SizedBox(height: 16),
        _primaryButton('Check number', _lookup, busy: _busy),
      ] else ...[
        const SizedBox(height: 10),
        Row(
          children: [
            const Icon(
              LucideIcons.shieldCheck,
              color: PassColor(0xFF0B7F56, 0xFF79ECC3),
              size: 18,
            ),
            const SizedBox(width: 6),
            Text(
              'Passwala user: $_receiverName',
              style: _t(12.5, FontWeight.w700),
            ),
            const Spacer(),
            TextButton(
              onPressed: () => setState(() {
                _receiverName = null;
                _checkedPhone = null;
              }),
              child: const Text('Change'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _amount,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'^\d{0,5}(\.\d{0,2})?')),
          ],
          decoration: _field('Amount', prefix: '₹ '),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _note,
          maxLength: 80,
          decoration: _field('Note (optional)'),
        ),
        if (_error != null) ...[
          const SizedBox(height: 4),
          Text(
            _error!,
            style: _t(12, FontWeight.w600, const PassColor(0xFFC2343C, 0xFFDF868B)),
          ),
        ],
        const SizedBox(height: 14),
        _primaryButton('Send money', _send, busy: _busy),
      ],
    ]);
  }
}
