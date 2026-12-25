import 'package:passwala_vendor/core/widgets/scene_art.dart';
import 'package:passwala_vendor/core/theme/pass_theme.dart';
import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import 'package:flutter/services.dart';
import 'package:passwala_vendor/core/theme/pass_fonts.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/api/vendor_api.dart';
import '../../../../core/i18n/app_i18n.dart';
import '../../../../core/state/vendor_account.dart';
import '../../../../core/theme/vendor_colors.dart';
import '../../../../core/widgets/motion.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

String _inr(num n) =>
    '₹${n == n.roundToDouble() ? n.round() : n.toStringAsFixed(2)}';

String _date(String? iso) {
  final d = DateTime.tryParse(iso ?? '')?.toLocal();
  if (d == null) return '';
  const m = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  return '${d.day} ${m[d.month - 1]} ${d.year}';
}

/// The UPI payment link: it opens a UPI app with Passwala's UPI ID, the amount
/// and the note already filled in. [scheme] is `upi` (the phone offers all its
/// UPI apps) or `paytmmp` (opens Paytm directly).
Uri planPaymentUri({
  required String scheme,
  required String upiId,
  required String name,
  required num amount,
  required String note,
  required String ref,
}) {
  String enc(String v) => Uri.encodeComponent(v);
  final am = amount == amount.roundToDouble()
      ? amount.round().toString()
      : amount.toStringAsFixed(2);
  return Uri.parse(
    '$scheme://pay?pa=${enc(upiId)}&pn=${enc(name)}&am=$am&cu=INR&tn=${enc(note)}&tr=${enc(ref)}',
  );
}

/// The rider plans Passwala offers (set in the admin panel). The rider asks for
/// one, pays Passwala by UPI, and Passwala starts it after checking.
class RiderPlansScreen extends StatefulWidget {
  const RiderPlansScreen({super.key});

  @override
  State<RiderPlansScreen> createState() => _RiderPlansScreenState();
}

class _RiderPlansScreenState extends State<RiderPlansScreen> {
  final _api = VendorApi.instance;
  late Future<Map<String, dynamic>> _future = _api.riderPlans();

  void _reload() {
    setState(() {
      _future = _api.riderPlans();
    });
  }

  Future<void> _choose(
    Map<String, dynamic> plan,
    Map<String, dynamic>? payTo,
  ) async {
    final utr = TextEditingController();
    final price = (plan['price'] as num?) ?? 0;
    final upiId = payTo == null ? null : '${payTo['upiId']}';
    final payName = payTo == null
        ? 'Passwala'
        : '${payTo['name'] ?? 'Passwala'}';
    final ref = 'PW${DateTime.now().millisecondsSinceEpoch}';
    var opened = false;
    String? problem;
    final sent = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: VendorColors.cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) {
          Future<void> pay(String scheme) async {
            if (upiId == null) return;
            final uri = planPaymentUri(
              scheme: scheme,
              upiId: upiId,
              name: payName,
              amount: price,
              note: 'Passwala ${plan['name']} plan',
              ref: ref,
            );
            var ok = false;
            try {
              ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
            } catch (_) {}
            // Paytm is not installed: let the phone offer any UPI app.
            if (!ok && scheme == 'paytmmp') {
              try {
                ok = await launchUrl(
                  planPaymentUri(
                    scheme: 'upi',
                    upiId: upiId,
                    name: payName,
                    amount: price,
                    note: 'Passwala ${plan['name']} plan',
                    ref: ref,
                  ),
                  mode: LaunchMode.externalApplication,
                );
              } catch (_) {}
            }
            setSheet(() {
              opened = ok;
              problem = ok
                  ? null
                  : 'No UPI app opened. Pay to $upiId with any UPI app, then type the reference below.';
            });
          }

          return Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              18,
              20,
              20 + MediaQuery.of(ctx).viewInsets.bottom,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${plan['name']}',
                    style: GoogleFonts.poppins(
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    '${_inr(price)} for ${plan['duration_days']} day${plan['duration_days'] == 1 ? '' : 's'}',
                    style: GoogleFonts.poppins(
                      fontSize: 13,
                      color: VendorColors.secondaryText,
                    ),
                  ),
                  const SizedBox(height: 14),
                  if (price > 0) ...[
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: VendorColors.lightOrange,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '1. Pay ${_inr(price)} to Passwala',
                            style: GoogleFonts.poppins(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          if (upiId != null) ...[
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    upiId,
                                    key: const Key('plan-upi'),
                                    style: GoogleFonts.poppins(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w800,
                                      color: VendorColors.primaryOrange,
                                    ),
                                  ),
                                ),
                                IconButton(
                                  onPressed: () => Clipboard.setData(
                                    ClipboardData(text: upiId),
                                  ),
                                  icon: const Icon(LucideIcons.copy, size: 18),
                                ),
                              ],
                            ),
                            Row(
                              children: [
                                Expanded(
                                  child: ElevatedButton.icon(
                                    key: const Key('pay-paytm'),
                                    onPressed: () => pay('paytmmp'),
                                    icon: const Icon(
                                      LucideIcons.wallet,
                                      size: 18,
                                    ),
                                    label: Text('Pay with Paytm'),
                                    style: ElevatedButton.styleFrom(
                                      shape: const StadiumBorder(),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: OutlinedButton(
                                    key: const Key('pay-upi'),
                                    onPressed: () => pay('upi'),
                                    style: OutlinedButton.styleFrom(
                                      shape: const StadiumBorder(),
                                    ),
                                    child: Text('Other UPI app'),
                                  ),
                                ),
                              ],
                            ),
                          ] else
                            Text(
                              'Ask Passwala support for the UPI ID.',
                              style: GoogleFonts.poppins(
                                fontSize: 12,
                                color: VendorColors.secondaryText,
                              ),
                            ),
                          const SizedBox(height: 6),
                          Text(
                            opened
                                ? '2. After paying, type the payment reference (UTR) from the payment screen below.'
                                : '2. After paying, type the payment reference (UTR) below and send the request.',
                            style: GoogleFonts.poppins(fontSize: 12.5),
                          ),
                          Text(
                            '3. Passwala checks the payment and starts your plan.',
                            style: GoogleFonts.poppins(fontSize: 12.5),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      key: const Key('plan-utr'),
                      controller: utr,
                      maxLength: 30,
                      onChanged: (_) {
                        if (problem != null) setSheet(() => problem = null);
                      },
                      decoration: InputDecoration(
                        labelText: 'Payment reference (UTR)',
                        counterText: '',
                        errorText: problem,
                        errorMaxLines: 3,
                        filled: true,
                        fillColor: VendorColors.surfaceSubtle,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ] else
                    Text(
                      'This plan is free. Send the request and Passwala starts it.',
                      style: GoogleFonts.poppins(fontSize: 13),
                    ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton(
                      key: const Key('plan-send'),
                      onPressed: () {
                        final ref = utr.text.trim();
                        if (price > 0 &&
                            !RegExp(r'^[A-Za-z0-9]{6,30}$').hasMatch(ref)) {
                          setSheet(
                            () => problem =
                                'Type the payment reference (UTR) of your payment, 6 to 30 letters or digits.',
                          );
                          return;
                        }
                        Navigator.pop(ctx, true);
                      },
                      style: ElevatedButton.styleFrom(
                        shape: const StadiumBorder(),
                      ),
                      child: Text('Send request'),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    final reference = utr.text.trim();
    // The sheet is still sliding away: dispose a moment later.
    Future<void>.delayed(const Duration(milliseconds: 500), utr.dispose);
    if (sent != true || !mounted) return;
    try {
      await _api.riderChoosePlan(
        '${plan['id']}',
        utr: reference.isEmpty ? null : reference,
      );
      if (mounted) {
        showVendorMessage(
          context,
          'Request sent. Passwala will start your plan after checking.',
          error: false,
        );
      }
    } on VendorApiException catch (e) {
      if (mounted) showVendorMessage(context, e.message);
    }
    _reload();
  }

  Widget _hero() => Container(
    height: 130,
    margin: const EdgeInsets.only(bottom: 14),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(24),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.08),
          blurRadius: 16,
          offset: const Offset(0, 6),
        ),
      ],
    ),
    child: ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: Stack(
        fit: StackFit.expand,
        children: [
          const SceneArt(Scene.plans),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  VendorColors.violetSoft.withValues(alpha: 0.96),
                  VendorColors.violetSoft.withValues(alpha: 0),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Ride more, keep more',
                  style: GoogleFonts.poppins(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    color: VendorColors.primaryText,
                  ),
                ),
                Text(
                  'Pick a plan with a lower Passwala share.',
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    color: VendorColors.secondaryText,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: Text(
          'Rider plans',
          style: GoogleFonts.poppins(fontWeight: FontWeight.w800),
        ),
      ),
      body: FutureBuilder<Map<String, dynamic>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      snap.error is VendorApiException
                          ? (snap.error as VendorApiException).message
                          : 'Could not load plans.',
                      textAlign: TextAlign.center,
                    ),
                    TextButton(onPressed: _reload, child: Text('Retry')),
                  ],
                ),
              ),
            );
          }
          final data = snap.data!;
          final plans = (data['plans'] as List)
              .cast<Map>()
              .map((p) => Map<String, dynamic>.from(p))
              .toList();
          final current = Map<String, dynamic>.from(
            data['current'] as Map? ?? {},
          );
          final active = current['active'] as Map?;
          final waiting = current['waiting'] as Map?;
          final payTo = (data['payTo'] as Map?)?.cast<String, dynamic>();
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (plans.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 40),
                  child: Column(
                    children: [
                      const Icon(
                        LucideIcons.crown,
                        size: 54,
                        color: VendorColors.tertiaryText,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'No plans available right now',
                        key: const Key('rider-no-plans'),
                        style: GoogleFonts.poppins(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        'Passwala has not added rider plans yet. Please check again later or contact support.',
                        textAlign: TextAlign.center,
                        style: GoogleFonts.poppins(
                          fontSize: 12.5,
                          color: VendorColors.secondaryText,
                        ),
                      ),
                    ],
                  ),
                ),
              if (active != null)
                _banner(
                  LucideIcons.badgeCheck,
                  const PassColor(0xFF0B7F56, 0xFF79ECC3),
                  'Your plan: ${(active['plan'] as Map)['name']}',
                  'Valid till ${_date(active['expires_at'] as String?)}',
                  key: const Key('plan-active'),
                ),
              if (waiting != null)
                _banner(
                  LucideIcons.hourglass,
                  VendorColors.primaryOrange,
                  'Waiting: ${(waiting['plan'] as Map)['name']}',
                  'Passwala is checking your request.',
                  key: const Key('plan-waiting'),
                ),
              FadeSlideIn(child: _hero()),
              const SizedBox(height: 4),
              for (var i = 0; i < plans.length; i++)
                FadeSlideIn(
                  index: i + 1,
                  child: _planCard(
                    plans[i],
                    payTo,
                    canChoose: waiting == null,
                    // Only the plan that is really running / really asked for is marked.
                    state: _stateOf(plans[i], active, waiting),
                  ),
                ),
              const SizedBox(height: 6),
              Text(
                'The Passwala share is the part of each ride fare that Passwala keeps. Plans and prices are set by Passwala and can change.',
                style: GoogleFonts.poppins(
                  fontSize: 11.5,
                  color: VendorColors.secondaryText,
                  height: 1.4,
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _banner(
    IconData icon,
    Color color,
    String title,
    String sub, {
    Key? key,
  }) => Container(
    key: key,
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.1),
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: color.withValues(alpha: 0.4)),
    ),
    child: Row(
      children: [
        Icon(icon, color: color),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                sub,
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  color: VendorColors.secondaryText,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  /// 'active', 'waiting' or null for one plan card.
  String? _stateOf(Map<String, dynamic> p, Map? active, Map? waiting) {
    String? idOf(Map? sub) => (sub?['plan'] as Map?)?['id']?.toString();
    final id = '${p['id']}';
    if (idOf(active) == id) return 'active';
    if (idOf(waiting) == id) return 'waiting';
    return null;
  }

  Widget _planCard(
    Map<String, dynamic> p,
    Map<String, dynamic>? payTo, {
    required bool canChoose,
    String? state,
  }) {
    final price = (p['price'] as num?) ?? 0;
    final days = (p['duration_days'] as num?)?.round() ?? 1;
    final share = (p['commission_percent'] as num?) ?? 0;
    final perks = ((p['perks'] as List?) ?? const []).map((e) => '$e').toList();
    return Container(
      key: Key('plan-${p['name']}'),
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: VendorColors.cardBg,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: VendorColors.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Wrap(
                  spacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      '${p['name']}',
                      style: GoogleFonts.poppins(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (state != null)
                      Container(
                        key: Key('plan-badge-${p['name']}'),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: state == 'active'
                              ? const PassColor(0xFFE2F5EC, 0xFF21332B)
                              : VendorColors.lightOrange,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          state == 'active' ? 'Active' : 'Waiting',
                          style: GoogleFonts.poppins(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            color: state == 'active'
                                ? const PassColor(0xFF0B7F56, 0xFF79ECC3)
                                : VendorColors.primaryOrange,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Text(
                price == 0 ? 'Free' : _inr(price),
                style: GoogleFonts.poppins(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: VendorColors.primaryOrange,
                ),
              ),
            ],
          ),
          Text(
            '$days day${days == 1 ? '' : 's'} · Passwala share ${share == share.roundToDouble() ? share.round() : share}%',
            style: GoogleFonts.poppins(
              fontSize: 12,
              color: VendorColors.secondaryText,
            ),
          ),
          if ('${p['description'] ?? ''}'.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                '${p['description']}',
                style: GoogleFonts.poppins(fontSize: 12.5, height: 1.35),
              ),
            ),
          for (final perk in perks)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Row(
                children: [
                  const Icon(
                    Icons.check_circle_rounded,
                    size: 16,
                    color: PassColor(0xFF0B7F56, 0xFF79ECC3),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      perk,
                      style: GoogleFonts.poppins(fontSize: 12.5),
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 46,
            child: ElevatedButton(
              key: Key('choose-${p['name']}'),
              onPressed: canChoose && state != 'active'
                  ? () => _choose(p, payTo)
                  : null,
              style: ElevatedButton.styleFrom(shape: const StadiumBorder()),
              child: Text(
                state == 'active'
                    ? 'Your current plan'
                    : state == 'waiting'
                    ? 'Waiting for Passwala'
                    : canChoose
                    ? 'Choose this plan'
                    : 'Available after your request is answered',
              ),
            ),
          ),
        ],
      ),
    );
  }
}
