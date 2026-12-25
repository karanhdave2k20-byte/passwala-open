import 'package:passwala_vendor/core/theme/pass_theme.dart';
import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import '../../../../core/i18n/app_i18n.dart';
import 'package:passwala_vendor/core/theme/pass_fonts.dart';
import '../../../../core/theme/vendor_colors.dart';
import '../../../../core/widgets/app_background.dart';
import '../../../../core/widgets/form_section.dart';
import '../../../../core/widgets/responsive_layout.dart';
import '../../data/models/vendor_transaction.dart';
import '../../data/vendor_finance_store.dart';
import '../widgets/transaction_status_badge.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../dashboard/presentation/widgets/vendor_tab_router.dart';

/// SCREEN 70 – PAYOUT & TRANSACTION DETAILS
/// Diagnostic audit log and statement details for completed or pending transactions.
class VendorPayoutDetailsScreen extends StatelessWidget {
  final String transactionId;

  const VendorPayoutDetailsScreen({super.key, required this.transactionId});

  @override
  Widget build(BuildContext context) {
    final txn = VendorFinanceStore.instance.findTransactionById(transactionId);

    if (txn == null) {
      return Scaffold(
        bottomNavigationBar: const VendorNav(2),
        appBar: AppBar(title: const Text('Transaction Details')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  LucideIcons.receipt,
                  size: 48,
                  color: VendorColors.secondaryText,
                ),
                const SizedBox(height: 14),
                Text(
                  'Transaction Record Unavailable',
                  style: GoogleFonts.poppins(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'No local financial ledger record matches this transaction identifier.',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.poppins(
                    fontSize: 12.5,
                    color: VendorColors.secondaryText,
                  ),
                ),
                const SizedBox(height: 18),
                ElevatedButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Back to Transactions'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final d = txn.timestamp;
    final dateStr =
        '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year} at ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
    final isCredit = txn.type.isCredit;
    final amountSign = isCredit ? '+' : '-';
    final amountColor = isCredit
        ? VendorColors.success
        : const PassColor(0xFFC2343C, 0xFFDF868B);

    return Scaffold(
      bottomNavigationBar: const VendorNav(2),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: Text(
          txn.referenceId,
          style: GoogleFonts.poppins(fontWeight: FontWeight.w700),
        ),
      ),
      body: AppBackground(
        showAmbientGlow: false,
        color: formPageColor,
        child: ResponsiveLayout(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Top Reference Card
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: VendorColors.cardBg,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: VendorColors.border),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Transaction Reference',
                              style: GoogleFonts.poppins(
                                fontSize: 11,
                                color: VendorColors.secondaryText,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              txn.referenceId,
                              style: GoogleFonts.poppins(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: VendorColors.primaryText,
                              ),
                            ),
                          ],
                        ),
                      ),
                      TransactionStatusBadge(status: txn.status),
                    ],
                  ),
                ),

                const SizedBox(height: 14),

                // Amount Highlight Card
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: VendorColors.cardBg,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: VendorColors.border),
                  ),
                  child: Column(
                    children: [
                      Text(
                        'Total Transaction Amount',
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          color: VendorColors.secondaryText,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '$amountSign₹${txn.amount.toStringAsFixed(2)}',
                        style: GoogleFonts.poppins(
                          fontSize: 26,
                          fontWeight: FontWeight.w800,
                          color: amountColor,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        txn.type.label,
                        style: GoogleFonts.poppins(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: VendorColors.primaryText,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 14),

                // Transaction Particulars
                _buildSectionContainer(
                  title: 'Transaction Particulars',
                  icon: Icons.receipt_outlined,
                  children: [
                    _buildRow(
                      icon: LucideIcons.layoutGrid,
                      label: 'Entry Type',
                      value: txn.type.label,
                    ),
                    const Divider(height: 16, color: VendorColors.borderSubtle),
                    _buildRow(
                      icon: LucideIcons.calendar,
                      label: 'Date & Time',
                      value: dateStr,
                    ),
                    if (txn.relatedReference != null) ...[
                      const Divider(
                        height: 16,
                        color: VendorColors.borderSubtle,
                      ),
                      _buildRow(
                        icon: LucideIcons.tag,
                        label: 'Associated Order / Job',
                        value: txn.relatedReference!,
                      ),
                    ],
                    if (txn.notes != null) ...[
                      const Divider(
                        height: 16,
                        color: VendorColors.borderSubtle,
                      ),
                      _buildRow(
                        icon: LucideIcons.fileText,
                        label: 'Ledger Remarks',
                        value: txn.notes!,
                      ),
                    ],
                  ],
                ),

                // Timeline Log
                if (txn.timeline.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  _buildSectionContainer(
                    title: 'Settlement Milestones',
                    icon: LucideIcons.history,
                    children: txn.timeline.map((event) {
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                color: VendorColors.surfaceSubtle,
                                shape: BoxShape.circle,
                                border: Border.all(color: VendorColors.border),
                              ),
                              child: Icon(
                                event.icon,
                                size: 14,
                                color: VendorColors.primaryOrange,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    event.title,
                                    style: GoogleFonts.poppins(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                      color: VendorColors.primaryText,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    event.description,
                                    style: GoogleFonts.poppins(
                                      fontSize: 11.5,
                                      color: VendorColors.secondaryText,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
                ],

                const SizedBox(height: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSectionContainer({
    required String title,
    required IconData icon,
    required List<Widget> children,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: VendorColors.cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: VendorColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: VendorColors.primaryOrange),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: GoogleFonts.poppins(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: VendorColors.primaryText,
                  ),
                ),
              ),
            ],
          ),
          const Divider(height: 18, color: VendorColors.borderSubtle),
          ...children,
        ],
      ),
    );
  }

  Widget _buildRow({
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 15, color: VendorColors.secondaryText),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            label,
            style: GoogleFonts.poppins(
              fontSize: 12.5,
              fontWeight: FontWeight.w500,
              color: VendorColors.secondaryText,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: GoogleFonts.poppins(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: VendorColors.primaryText,
            ),
          ),
        ),
      ],
    );
  }
}
