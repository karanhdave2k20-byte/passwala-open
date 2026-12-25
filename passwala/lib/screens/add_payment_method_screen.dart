import 'package:passwala/theme/pass_theme.dart';
import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import '../i18n/app_i18n.dart';
import 'package:passwala/theme/pass_fonts.dart';
import '../constants/app_colors.dart';
import '../widgets/app_bottom_nav.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Screen 95 – Add Payment Method
///
/// Features:
/// 1. Payment options selector: UPI, Debit Card, Credit Card, Net Banking.
/// 2. Safe preview form fields only (no full card numbers, CVVs, or UPI PINs).
/// 3. Security guarantee: RBI-compliant network tokenization.
/// 4. Save/Continue preview action returning safe non-sensitive metadata to Screen 94.
/// 5. Back navigation to Screen 94.
/// 6. Responsive desktop container wrapper (> 600px).
class AddPaymentMethodScreen extends StatefulWidget {
  const AddPaymentMethodScreen({super.key});

  @override
  State<AddPaymentMethodScreen> createState() => _AddPaymentMethodScreenState();
}

class _AddPaymentMethodScreenState extends State<AddPaymentMethodScreen> {
  String _selectedOption =
      'UPI'; // 'UPI', 'Debit Card', 'Credit Card', 'Net Banking'

  // Non-sensitive preview controllers
  final TextEditingController _upiIdCtrl = TextEditingController();
  final TextEditingController _cardHolderCtrl = TextEditingController();
  final TextEditingController _cardNickCtrl = TextEditingController();
  String _selectedNetwork = 'Visa';
  String _selectedBank = 'State Bank of India';

  final _formKey = GlobalKey<FormState>();

  @override
  void dispose() {
    _upiIdCtrl.dispose();
    _cardHolderCtrl.dispose();
    _cardNickCtrl.dispose();
    super.dispose();
  }

  void _handleSavePreview() {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    String title;
    String subtitle;

    if (_selectedOption == 'UPI') {
      final vpa = _upiIdCtrl.text.trim();
      title = 'UPI • $vpa';
      subtitle = 'Verified UPI ID (Preview Token)';
    } else if (_selectedOption == 'Debit Card') {
      final holder = _cardHolderCtrl.text.trim();
      final nick = _cardNickCtrl.text.trim();
      title = nick.isNotEmpty ? nick : '$_selectedNetwork Debit Card';
      subtitle = '$holder • Tokenized';
    } else if (_selectedOption == 'Credit Card') {
      final holder = _cardHolderCtrl.text.trim();
      final nick = _cardNickCtrl.text.trim();
      title = nick.isNotEmpty ? nick : '$_selectedNetwork Credit Card';
      subtitle = '$holder • Tokenized';
    } else {
      title = _selectedBank;
      subtitle = 'Net Banking Account Preview';
    }

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        contentPadding: const EdgeInsets.all(24),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: const BoxDecoration(
                color: PassColor(0xFFE2F5EC, 0xFF21332B),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                LucideIcons.shieldCheck,
                color: PassColor(0xFF0B7F56, 0xFF79ECC3),
                size: 34,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Payment Method Preview',
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'Your payment method preview has been added to session memory. Real payment method linking requires live payment gateway integration.\n\nNo actual financial credentials or PINs were collected.',
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontSize: 12.5,
                color: AppColors.textSecondary,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 46,
              child: ElevatedButton(
                onPressed: () {
                  Navigator.pop(ctx);
                  Navigator.pop(context, {
                    'title': title,
                    'subtitle': subtitle,
                  });
                },
                style: ElevatedButton.styleFrom(
                  shadowColor: const Color(0x14000000),
                  elevation: 4,
                  backgroundColor: AppColors.action,
                  foregroundColor: AppColors.onAction,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: Text(
                  'Return to Saved Methods',
                  style: GoogleFonts.poppins(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        ),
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
              'Add Payment Method',
              style: GoogleFonts.poppins(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            Text(
              'Tokenized Security Preview',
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
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Security Guarantee Banner
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const PassColor(0xFFE2F5EC, 0xFF21332B),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const PassColor(0xFFB9E4D2, 0xFF385247)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      LucideIcons.shield,
                      color: PassColor(0xFF0B7F56, 0xFF79ECC3),
                      size: 20,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Passwala complies with RBI guidelines. We NEVER collect or store full 16-digit card numbers, CVV codes, or UPI PINs.',
                        style: GoogleFonts.poppins(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: const PassColor(0xFF0B7F56, 0xFF79ECC3),
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 22),

              Text(
                'Select Payment Option',
                style: GoogleFonts.poppins(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 12),

              // Option Selector Chips
              Row(
                children: [
                  _buildOptionChip('UPI', LucideIcons.landmark),
                  const SizedBox(width: 8),
                  _buildOptionChip('Debit Card', LucideIcons.creditCard),
                  const SizedBox(width: 8),
                  _buildOptionChip('Credit Card', Icons.credit_score_rounded),
                  const SizedBox(width: 8),
                  _buildOptionChip(
                    'Net Banking',
                    LucideIcons.wallet,
                  ),
                ],
              ),

              const SizedBox(height: 24),

              // Dynamic Form based on selected option
              if (_selectedOption == 'UPI') _buildUpiForm(),
              if (_selectedOption == 'Debit Card' ||
                  _selectedOption == 'Credit Card')
                _buildCardForm(),
              if (_selectedOption == 'Net Banking') _buildNetBankingForm(),

              const SizedBox(height: 24),

              // Tokenization Info Box
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.lightOrange,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const PassColor(0xFFCDEBEC, 0xFF385152)),
                ),
                child: Row(
                  children: [
                    const Icon(
                      LucideIcons.info,
                      color: AppColors.primary,
                      size: 22,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Tokenized payments enable one-tap checkout without exposing your financial credentials. Tokens can be revoked anytime.',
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

              const SizedBox(height: 32),

              // Save Button
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  onPressed: _handleSavePreview,
                  style: ElevatedButton.styleFrom(
                    shadowColor: const Color(0x14000000),
                    backgroundColor: AppColors.action,
                    foregroundColor: AppColors.onAction,
                    elevation: 4,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: Text(
                    'Save Payment Method (Preview)',
                    style: GoogleFonts.poppins(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 12),

              SizedBox(
                width: double.infinity,
                height: 48,
                child: OutlinedButton(
                  onPressed: () => Navigator.pop(context),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.textSecondary,
                    side: const BorderSide(color: AppColors.border),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: Text(
                    'Cancel',
                    style: GoogleFonts.poppins(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 20),
            ],
          ),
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

  Widget _buildOptionChip(String title, IconData icon) {
    final isSelected = _selectedOption == title;
    return Expanded(
      child: InkWell(
        onTap: () => setState(() => _selectedOption = title),
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: isSelected ? AppColors.lightOrange : AppColors.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isSelected ? AppColors.primary : AppColors.border,
            ),
          ),
          child: Column(
            children: [
              Icon(
                icon,
                size: 20,
                color: isSelected ? AppColors.primary : AppColors.textSecondary,
              ),
              const SizedBox(height: 4),
              Text(
                title,
                style: GoogleFonts.poppins(
                  fontSize: 10.5,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                  color: isSelected
                      ? AppColors.primary
                      : AppColors.textSecondary,
                ),
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildUpiForm() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Link UPI ID / VPA',
            style: GoogleFonts.poppins(
              fontSize: 14.5,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Enter your Virtual Payment Address (e.g. Google Pay, PhonePe, Paytm).',
            style: GoogleFonts.poppins(
              fontSize: 12,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _upiIdCtrl,
            decoration: InputDecoration(
              labelText: 'UPI ID (VPA)',
              hintText: 'username@okhdfcbank',
              prefixIcon: const Icon(
                LucideIcons.atSign,
                size: 20,
                color: AppColors.textSecondary,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(
                  color: AppColors.primary,
                  width: 1.5,
                ),
              ),
            ),
            validator: trError((v) {
              if (v == null || v.trim().isEmpty) {
                return 'Please enter a UPI ID (e.g. name@bank)';
              }
              if (!v.contains('@')) {
                return 'Enter a valid UPI ID containing "@"';
              }
              return null;
            }),
          ),
        ],
      ),
    );
  }

  Widget _buildCardForm() {
    final isCredit = _selectedOption == 'Credit Card';

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            isCredit
                ? 'Link Credit Card (Tokenized)'
                : 'Link Debit Card (Tokenized)',
            style: GoogleFonts.poppins(
              fontSize: 14.5,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Provide safe cardholder descriptors. 16-digit card number and CVV are entered only on certified payment gateway screens.',
            style: GoogleFonts.poppins(
              fontSize: 12,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 16),

          TextFormField(
            controller: _cardHolderCtrl,
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(
              labelText: 'Cardholder Name',
              hintText: 'As printed on card',
              prefixIcon: const Icon(
                LucideIcons.user,
                size: 20,
                color: AppColors.textSecondary,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(
                  color: AppColors.primary,
                  width: 1.5,
                ),
              ),
            ),
            validator: trError((v) => (v == null || v.trim().isEmpty)
                ? 'Enter cardholder name'
                : null),
          ),

          const SizedBox(height: 14),

          DropdownButtonFormField<String>(
            initialValue: _selectedNetwork,
            decoration: InputDecoration(
              labelText: 'Card Network',
              prefixIcon: const Icon(
                LucideIcons.creditCard,
                size: 20,
                color: AppColors.textSecondary,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            items: ['Visa', 'Mastercard', 'RuPay', 'American Express'].map((
              net,
            ) {
              return DropdownMenuItem(value: net, child: Text(net));
            }).toList(),
            onChanged: (val) {
              if (val != null) setState(() => _selectedNetwork = val);
            },
          ),

          const SizedBox(height: 14),

          TextFormField(
            controller: _cardNickCtrl,
            decoration: InputDecoration(
              labelText: 'Card Nickname (Optional)',
              hintText: 'e.g. Salary Account, Personal Card',
              prefixIcon: const Icon(
                Icons.label_outline_rounded,
                size: 20,
                color: AppColors.textSecondary,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNetBankingForm() {
    final banks = [
      'State Bank of India',
      'HDFC Bank',
      'ICICI Bank',
      'Axis Bank',
      'Kotak Mahindra Bank',
      'Punjab National Bank',
    ];

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Net Banking Preview',
            style: GoogleFonts.poppins(
              fontSize: 14.5,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Select your bank for direct net-banking checkout verification.',
            style: GoogleFonts.poppins(
              fontSize: 12,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 16),
          DropdownButtonFormField<String>(
            initialValue: _selectedBank,
            decoration: InputDecoration(
              labelText: 'Select Bank',
              prefixIcon: const Icon(
                LucideIcons.landmark,
                size: 20,
                color: AppColors.textSecondary,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            items: banks.map((bank) {
              return DropdownMenuItem(value: bank, child: Text(bank));
            }).toList(),
            onChanged: (val) {
              if (val != null) setState(() => _selectedBank = val);
            },
          ),
        ],
      ),
    );
  }
}
