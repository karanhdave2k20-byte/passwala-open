import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:passwala_vendor/core/theme/pass_fonts.dart';

import '../../../../core/i18n/app_i18n.dart';
import '../../../../core/state/vendor_sync.dart';
import '../../../../core/theme/vendor_colors.dart';
import '../../../dashboard/presentation/widgets/vendor_tab_router.dart';
import '../../data/models/vendor_transaction.dart';
import '../../data/vendor_finance_store.dart';
import '../widgets/transaction_card.dart';
import '../widgets/vendor_withdraw_sheet.dart';
import 'vendor_payout_details_screen.dart';
import 'vendor_transactions_screen.dart';

/// Passwala Pay for vendors (the Pay tab): balance, withdraw to UPI, history.
/// Every number comes from the server; nothing is made up while it loads.
class VendorEarningsScreen extends StatefulWidget {
  const VendorEarningsScreen({super.key});

  @override
  State<VendorEarningsScreen> createState() => _VendorEarningsScreenState();
}

class _VendorEarningsScreenState extends State<VendorEarningsScreen> {
  final _store = VendorFinanceStore.instance;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    VendorSync.instance.addListener(_changed);
    _load();
  }

  @override
  void dispose() {
    VendorSync.instance.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  Future<void> _load() async {
    await VendorSync.instance.reloadWallet();
    if (mounted) setState(() => _loading = false);
  }

  static String _money(double v) => '₹${v.toStringAsFixed(2)}';

  /// Withdrawals Passwala has not sent yet.
  double get _onTheWay => _store.transactions
      .where(
        (t) =>
            t.type == TransactionType.payout &&
            t.status == TransactionStatus.processing,
      )
      .fold(0, (sum, t) => sum + t.amount);

  TextStyle _text(double size, FontWeight weight, Color color) =>
      GoogleFonts.poppins(fontSize: size, fontWeight: weight, color: color);

  @override
  Widget build(BuildContext context) {
    final known = _store.serverBalance != null;
    final rows = _store.transactions;
    return Scaffold(
      backgroundColor: Colors.transparent,
      bottomNavigationBar: const VendorNav(2),
      appBar: AppBar(
        title: Text(
          'Passwala Pay',
          style: GoogleFonts.poppins(fontWeight: FontWeight.w700),
        ),
      ),
      body: RefreshIndicator(
        color: VendorColors.primaryOrange,
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
          children: [
            _balanceCard(known),
            const SizedBox(height: 14),
            Row(
              children: [
                _fact('Earned', _store.totalEarnings, known),
                const SizedBox(width: 10),
                _fact('On the way', _onTheWay, known),
                const SizedBox(width: 10),
                _fact('Withdrawn', _store.paidOutTotal, known),
              ],
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Payments',
                    style: _text(17, FontWeight.w800, VendorColors.primaryText),
                  ),
                ),
                if (rows.length > 10)
                  TextButton(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const VendorTransactionsScreen(),
                      ),
                    ),
                    child: const Text('See all'),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            if (rows.isEmpty)
              _howItWorks()
            else
              for (final t in rows.take(10))
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: TransactionCard(
                    transaction: t,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) =>
                            VendorPayoutDetailsScreen(transactionId: t.id),
                      ),
                    ),
                  ),
                ),
          ],
        ),
      ),
    );
  }

  Widget _balanceCard(bool known) {
    final can = known && _store.availableBalance >= _store.minPayout;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: VendorColors.payGradient,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: VendorColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                LucideIcons.wallet,
                size: 20,
                color: VendorColors.primaryOrange,
              ),
              const SizedBox(width: 8),
              Text(
                'Your balance',
                style: _text(13.5, FontWeight.w600, VendorColors.secondaryText),
              ),
            ],
          ),
          const SizedBox(height: 6),
          if (known || _loading)
            Text(
              known ? _money(_store.availableBalance) : '₹ --',
              key: const Key('pay-balance'),
              style: _text(32, FontWeight.w800, VendorColors.primaryText),
            )
          else
            Text(
              'Could not load your balance. Pull down to try again.',
              style: _text(13, FontWeight.w600, VendorColors.primaryText),
            ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            height: 50,
            child: ElevatedButton.icon(
              key: const Key('pay-withdraw'),
              onPressed: can ? () => showWithdrawSheet(context) : null,
              icon: const Icon(LucideIcons.arrowUpRight, size: 18),
              label: Text(
                'Withdraw to UPI',
                style: GoogleFonts.poppins(fontWeight: FontWeight.w700),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: VendorColors.action,
                foregroundColor: VendorColors.onAction,
                disabledBackgroundColor: VendorColors.raised,
                disabledForegroundColor: VendorColors.secondaryText,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
            ),
          ),
          if (known && !can) ...[
            const SizedBox(height: 8),
            Text(
              'You can withdraw from ₹${_store.minPayout.toStringAsFixed(0)}.',
              style: _text(12, FontWeight.w500, VendorColors.secondaryText),
            ),
          ],
        ],
      ),
    );
  }

  Widget _fact(String label, double value, bool known) => Expanded(
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      decoration: BoxDecoration(
        color: VendorColors.cardBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: VendorColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              known ? _money(value) : '--',
              style: _text(15, FontWeight.w800, VendorColors.primaryText),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: _text(11.5, FontWeight.w500, VendorColors.secondaryText),
          ),
        ],
      ),
    ),
  );

  Widget _howItWorks() => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: VendorColors.cardBg,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: VendorColors.border),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'No payments yet',
          style: _text(15, FontWeight.w700, VendorColors.primaryText),
        ),
        const SizedBox(height: 14),
        for (final (icon, line) in const [
          (LucideIcons.smartphone, 'A customer pays you with Passwala Pay.'),
          (
            LucideIcons.circleCheck,
            'The order, booking or ticket is completed.',
          ),
          (
            LucideIcons.wallet,
            'The money comes here. Withdraw it to your UPI ID.',
          ),
        ])
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(
              children: [
                Icon(icon, size: 20, color: VendorColors.primaryOrange),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    line,
                    style: _text(
                      13,
                      FontWeight.w500,
                      VendorColors.secondaryText,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    ),
  );
}
