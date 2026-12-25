import 'package:passwala/theme/pass_theme.dart';
import '../widgets/pass_toon.dart';
import '../widgets/depth3d.dart';
import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import '../i18n/app_i18n.dart';
import 'package:passwala/theme/pass_fonts.dart';
import '../constants/app_colors.dart';
import '../models/transaction_model.dart';
import '../services/api_service.dart';
import '../utils/format.dart';
import 'transaction_history_screen.dart';
import 'wallet_actions.dart';
import '../widgets/app_bottom_nav.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Screen 93 – Wallet
///
/// Features:
/// 1. Wallet balance section (displays genuine balance or inactive preview notice).
/// 2. Zero-fake financial data integrity (no invented cashback, rewards, or fake balances).
/// 3. Add Money UI preview with clear integration notice.
/// 4. Shortcut to Screen 94 (Saved Payment Methods).
/// 5. Shortcut to Screen 96 (Transaction History - upcoming).
/// 6. Empty transactions state.
/// 7. Clear wallet preview notice.
/// 8. Responsive desktop container wrapper (> 600px).
/// Loads the wallet from the server, then shows it.
class WalletScreen extends StatefulWidget {
  final double? genuineBalance;

  const WalletScreen({super.key, this.genuineBalance});

  @override
  State<WalletScreen> createState() => _WalletScreenState();
}

class _WalletScreenState extends State<WalletScreen> {
  double? _balance;
  List<TransactionModel>? _transactions;
  bool _topupAvailable = false;

  @override
  void initState() {
    super.initState();
    _balance = widget.genuineBalance;
    _load();
  }

  Future<void> _load() async {
    final api = ApiService();
    if (!await api.hasServerSession()) return;
    final r = await api.getWallet();
    if (!mounted || !r.ok) return;
    setState(() {
      _balance = Fmt.toDouble(r.data['balance']);
      _topupAvailable = r.data['topupAvailable'] == true;
      _transactions = (r.data['transactions'] as List? ?? []).map((raw) {
        final t = Map<String, dynamic>.from(raw);
        final type = t['type']?.toString();
        return TransactionModel(
          id: t['id'].toString(),
          title: t['description']?.toString() ?? 'Passwala Pay',
          type: switch (type) {
            'credit' || 'topup' => 'Money Added',
            'refund' => 'Refund',
            'transfer_in' => 'Received',
            'transfer_out' => 'Sent',
            _ => 'Payment',
          },
          description: t['description']?.toString() ?? '',
          amount: Fmt.toDouble(t['amount']),
          dateTime: Fmt.parse(t['created_at']) ?? DateTime.now(),
          isCredit: const [
            'credit',
            'topup',
            'refund',
            'transfer_in',
          ].contains(type),
        );
      }).toList();
    });
  }

  @override
  Widget build(BuildContext context) => _WalletView(
    genuineBalance: _balance,
    transactions: _transactions,
    topupAvailable: _topupAvailable,
    onChanged: _load,
  );
}

class _WalletView extends StatelessWidget {
  final double? genuineBalance;
  final List<TransactionModel>? transactions;

  final bool topupAvailable;
  final Future<void> Function() onChanged;

  const _WalletView({
    this.genuineBalance,
    this.transactions,
    required this.topupAvailable,
    required this.onChanged,
  });

  Future<void> _addMoney(BuildContext context) async {
    if (!topupAvailable) return _showAddMoneyNotice(context);
    if (await showAddMoneySheet(context)) await onChanged();
  }

  Future<void> _sendMoney(BuildContext context) async {
    if (await showSendMoneySheet(context)) await onChanged();
  }

  void _showAddMoneyNotice(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        contentPadding: const EdgeInsets.all(24),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const PassToon(Toon.rupi, size: 124),
            const SizedBox(height: 18),
            Text(
              'Adding money is not available yet',
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'Refunds from cancelled orders and bookings come back to your wallet, and you can pay for orders with it at checkout.',
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontSize: 13,
                color: AppColors.textSecondary,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 22),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton(
                onPressed: () => Navigator.pop(ctx),
                style: ElevatedButton.styleFrom(
                  shadowColor: const Color(0x14000000),
                  elevation: 4,
                  backgroundColor: AppColors.action,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: Text(
                  'OK',
                  style: GoogleFonts.poppins(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppColors.onAction,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showTransactionHistoryNotice(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            TransactionHistoryScreen(initialTransactions: transactions),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = MediaQuery.of(context).size.width > 600;

    final Widget content = Scaffold(
      bottomNavigationBar: const AppBottomNav(current: AppTab.profile),
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: Colors.transparent,
        elevation: 0,

        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Passwala Pay',
              style: GoogleFonts.poppins(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            Text(
              'Add, send & pay',
              style: GoogleFonts.poppins(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: AppColors.primary,
              ),
            ),
          ],
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(color: AppColors.lightBg, height: 1),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Wallet Balance Card
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [PassColor(0xFFD3F4F4, 0xFF203636), PassColor(0xFFFBE6D6, 0xFF3A291C)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.08),
                    blurRadius: 18,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(
                              LucideIcons.wallet,
                              color: AppColors.primary,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Available Balance',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.poppins(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textMuted,
                              ),
                            ),
                          ),
                        ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          'Passwala',
                          style: GoogleFonts.poppins(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),

                  // Balance Display (Zero Fake Integrity)
                  if (genuineBalance != null)
                    CountUp(
                      value: genuineBalance!,
                      builder: (context, v) => Text(
                        '₹${v.toStringAsFixed(2)}',
                        style: GoogleFonts.poppins(
                          fontSize: 32,
                          fontWeight: FontWeight.w900,
                          color: AppColors.textPrimary,
                          letterSpacing: -0.5,
                        ),
                      ),
                    )
                  else
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '₹0.00',
                          style: GoogleFonts.poppins(
                            fontSize: 24,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Log in to see your wallet balance',
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ],
                    ),

                  const SizedBox(height: 22),

                  // Add Money Action Button
                  SizedBox(
                    width: double.infinity,
                    height: 46,
                    child: ElevatedButton.icon(
                      icon: const Icon(
                        LucideIcons.circlePlus,
                        size: 18,
                      ),
                      label: Text(
                        'Add Money',
                        style: GoogleFonts.poppins(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      onPressed: () => _addMoney(context),
                      style: ElevatedButton.styleFrom(
                        shadowColor: const Color(0x14000000),
                        backgroundColor: AppColors.action,
                        foregroundColor: AppColors.onAction,
                        elevation: 4,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ),
                  if (genuineBalance != null) ...[
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      height: 46,
                      child: OutlinedButton.icon(
                        icon: const Icon(LucideIcons.send, size: 17),
                        label: Text(
                          'Send Money',
                          style: GoogleFonts.poppins(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        onPressed: () => _sendMoney(context),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.textPrimary,
                          side: BorderSide(
                            color: Colors.white.withValues(alpha: 0.35),
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),

            const SizedBox(height: 22),

            // Management Shortcuts
            Text(
              'Quick Management',
              style: GoogleFonts.poppins(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 12),

            // Shortcut 2: Transaction History -> Screen 96 (Future)
            _buildOptionCard(
              icon: LucideIcons.receipt,
              iconBg: AppColors.lightOrange,
              iconColor: AppColors.primary,
              title: 'Transaction History',
              subtitle: 'Statement of debits, refunds & wallet credits',
              badge: '${transactions?.length ?? 0}',
              onTap: () => _showTransactionHistoryNotice(context),
            ),

            const SizedBox(height: 24),

            // Empty Recent Transactions Section
            Text(
              'Recent Activity',
              style: GoogleFonts.poppins(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 12),

            if (transactions != null && transactions!.isNotEmpty)
              Container(
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  children: [
                    for (final tx in transactions!.take(5))
                      ListTile(
                        title: Text(
                          tx.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.poppins(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        subtitle: Text(
                          '${tx.type} • ${Fmt.date(tx.dateTime)}',
                          style: GoogleFonts.poppins(
                            fontSize: 11,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        trailing: Text(
                          '${tx.isCredit ? '+' : '-'}₹${tx.amount.toStringAsFixed(2)}',
                          style: GoogleFonts.poppins(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: tx.isCredit
                                ? const PassColor(0xFF0B7F56, 0xFF79ECC3)
                                : AppColors.textPrimary,
                          ),
                        ),
                      ),
                  ],
                ),
              )
            else
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(28),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  children: [
                    const PassToon(Toon.rupi, size: 116),
                    const SizedBox(height: 14),
                    Text(
                      'No Transactions Yet',
                      style: GoogleFonts.poppins(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'When you make payments or receive instant refunds, your wallet transactions will appear here.',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),

            const SizedBox(height: 24),

            // Wallet Integration Notice
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.lightOrange,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const PassColor(0xFFCDEBEC, 0xFF385152)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    LucideIcons.shieldCheck,
                    color: AppColors.primary,
                    size: 20,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Refunds for cancelled orders and bookings are added here automatically. No bank or card details are stored in the app.',
                      style: GoogleFonts.poppins(
                        fontSize: 11.5,
                        color: AppColors.primary,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 24),
          ],
        ),
      ),
    );

    if (isDesktop) {
      return Scaffold(
        backgroundColor: Colors.transparent,
        body: Center(
          child: Container(
            width: 410,
            height: 870,
            margin: const EdgeInsets.symmetric(vertical: 24),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(38),
              border: Border.all(color: AppColors.border, width: 1.5),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.08),
                  blurRadius: 24,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            clipBehavior: Clip.antiAlias,
            child: content,
          ),
        ),
      );
    }

    return content;
  }

  Widget _buildOptionCard({
    required IconData icon,
    required Color iconBg,
    required Color iconColor,
    required String title,
    required String subtitle,
    required String badge,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: iconBg,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(icon, color: iconColor, size: 24),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          title,
                          style: GoogleFonts.poppins(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.lightBg,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          badge,
                          style: GoogleFonts.poppins(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              LucideIcons.chevronRight,
              color: AppColors.textMuted,
              size: 16,
            ),
          ],
        ),
      ),
    );
  }
}
