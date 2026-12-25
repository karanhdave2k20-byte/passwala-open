import 'package:passwala/theme/pass_theme.dart';
import 'dart:async';

import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import '../i18n/app_i18n.dart';
import 'package:flutter/services.dart';
import 'package:passwala/theme/pass_fonts.dart';
import '../constants/app_colors.dart';
import '../services/api_service.dart';
import 'get_started_screen.dart';
import '../widgets/app_bottom_nav.dart';

/// Screen 101 – Account Deactivation & Privacy
///
/// Features:
/// 1. Account status overview & privacy transparency.
/// 2. Deactivation explanation (pausing visibility vs deletion).
/// 3. Data export information under DPDP / data protection guidelines.
/// 4. Confirmation checklist and safety safeguards.
/// 5. Submit Deactivation Request preview action.
/// 6. Back navigation to Screen 63.
/// 7. Responsive desktop container wrapper (> 600px).
class AccountDeactivationScreen extends StatefulWidget {
  const AccountDeactivationScreen({super.key});

  @override
  State<AccountDeactivationScreen> createState() =>
      _AccountDeactivationScreenState();
}

class _AccountDeactivationScreenState extends State<AccountDeactivationScreen> {
  bool _understandsConsequences = false;

  Future<void> _handleSubmitDeactivation() async {
    final api = ApiService();
    if (await api.hasServerSession()) {
      if (!mounted) return;
      final sure = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(
            'Delete your account?',
            style: GoogleFonts.poppins(fontWeight: FontWeight.w800),
          ),
          content: Text(
            'Your profile, addresses, bookings, saved items and wallet history '
            'will be erased after 24 hours. Until then you can log in again to recover it.',
            style: GoogleFonts.poppins(fontSize: 13, height: 1.4),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Keep account'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text(
                'Delete',
                style: TextStyle(color: PassColor(0xFFC2343C, 0xFFDF868B)),
              ),
            ),
          ],
        ),
      );
      if (sure != true || !mounted) return;
      final deleted = await showModalBottomSheet<bool>(
        context: context,
        isScrollControlled: true,
        backgroundColor: AppColors.surface,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        builder: (_) => const DeleteAccountCodeSheet(),
      );
      if (deleted != true || !mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const GetStartedScreen()),
        (route) => false,
      );
      messenger.showSnackBar(
        const SnackBar(
          content: Text(
            'Your account was deleted. Log in within 24 hours to recover it.',
          ),
          duration: Duration(seconds: 6),
        ),
      );
      return;
    }
    if (!mounted) return;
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
                color: AppColors.lightOrange,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.pause_circle_outline_rounded,
                color: AppColors.primary,
                size: 36,
              ),
            ),
            const SizedBox(height: 18),
            Text(
              'Please log in',
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'Log in to delete your account. Nothing was changed.',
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
              height: 46,
              child: ElevatedButton(
                onPressed: () {
                  Navigator.pop(ctx);
                  Navigator.pop(context);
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
                  'Return to Security',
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
              'Account & Privacy',
              style: GoogleFonts.poppins(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            Text(
              'Delete your account',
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
            // Status Card
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppColors.border),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: const BoxDecoration(
                      color: PassColor(0xFFE2F5EC, 0xFF21332B),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.check_circle_rounded,
                      color: PassColor(0xFF0B7F56, 0xFF79ECC3),
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Account Status: Active',
                          style: GoogleFonts.poppins(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        Text(
                          'Your account is active. You can keep using Passwala or delete it below.',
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
            ),

            const SizedBox(height: 20),

            // Deactivation Explanation Card
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'What happens when you delete?',
                    style: GoogleFonts.poppins(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Your account is closed at once. For 24 hours you can log in again to recover it. After that your profile, addresses, bookings, saved items, reviews and wallet history are erased and cannot be brought back.',
                    style: GoogleFonts.poppins(
                      fontSize: 12.5,
                      color: AppColors.textSecondary,
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Divider(height: 1, color: AppColors.border),
                  const SizedBox(height: 14),

                  Text(
                    'Before you delete:',
                    style: GoogleFonts.poppins(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  _buildBullet('After 24 hours any wallet balance is lost. Use it first.'),
                  _buildBullet(
                    'Finish or cancel active orders and bookings first.',
                  ),
                  _buildBullet('You will be logged out on all your devices.'),
                  _buildBullet(
                    'After 24 hours you can sign up again with the same number, as a new account.',
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            // Confirmation Checkbox Card
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const PassColor(0xFFFFF2DE, 0xFF3C2E18),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: const PassColor(0xFFF0D9B5, 0xFF584932)),
              ),
              child: Row(
                children: [
                  Checkbox(
                    value: _understandsConsequences,
                    activeColor: const PassColor(0xFF9A5E00, 0xFFECBF79),
                    onChanged: (val) =>
                        setState(() => _understandsConsequences = val ?? false),
                  ),
                  Expanded(
                    child: Text(
                      'I understand that my account and its data will be erased after 24 hours.',
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: const PassColor(0xFF9A5E00, 0xFFECBF79),
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 30),

            // Submit Button
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                onPressed: _understandsConsequences
                    ? _handleSubmitDeactivation
                    : null,
                style: ElevatedButton.styleFrom(
                  shadowColor: const Color(0x14000000),
                  backgroundColor: AppColors.action,
                  disabledBackgroundColor: AppColors.lightBg,
                  foregroundColor: AppColors.onAction,
                  disabledForegroundColor: AppColors.textMuted,
                  elevation: 4,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: Text(
                  'Delete My Account',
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
                  'Keep Account Active',
                  style: GoogleFonts.poppins(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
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

  Widget _buildBullet(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '•  ',
            style: TextStyle(
              color: AppColors.primary,
              fontSize: 14,
              fontWeight: FontWeight.bold,
            ),
          ),
          Expanded(
            child: Text(
              text,
              style: GoogleFonts.poppins(
                fontSize: 12,
                color: AppColors.textSecondary,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Asks for the code sent to the user's WhatsApp (or email) and deletes the
/// account only when it is right. Pops `true` once the account is deleted.
class DeleteAccountCodeSheet extends StatefulWidget {
  const DeleteAccountCodeSheet({super.key});

  @override
  State<DeleteAccountCodeSheet> createState() => _DeleteAccountCodeSheetState();
}

class _DeleteAccountCodeSheetState extends State<DeleteAccountCodeSheet> {
  final _code = TextEditingController();
  bool _sending = true;
  bool _deleting = false;
  String? _via;
  String? _to;
  String? _error;
  int _wait = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _send();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _code.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    setState(() {
      _sending = true;
      _error = null;
    });
    final r = await ApiService().sendDeleteAccountCode();
    if (!mounted) return;
    setState(() {
      _sending = false;
      if (r.ok) {
        _via = r.data['via']?.toString();
        _to = r.data['to']?.toString();
        final otp = r.data['otp']?.toString(); // local test server only
        if (otp != null && otp.length == 6) _code.text = otp;
        _wait = 60;
      } else {
        _error = r.error ?? 'Could not send the code. Please try again.';
      }
    });
    _timer?.cancel();
    if (r.ok) {
      _timer = Timer.periodic(const Duration(seconds: 1), (t) {
        if (!mounted) return t.cancel();
        setState(() => _wait = _wait > 0 ? _wait - 1 : 0);
        if (_wait == 0) t.cancel();
      });
    }
  }

  Future<void> _delete() async {
    final code = _code.text.trim();
    if (!RegExp(r'^\d{6}$').hasMatch(code)) {
      setState(() => _error = 'Enter the 6 digit code.');
      return;
    }
    setState(() {
      _deleting = true;
      _error = null;
    });
    final r = await ApiService().deleteAccount(code);
    if (!mounted) return;
    if (r.ok) {
      Navigator.of(context).pop(true);
      return;
    }
    setState(() {
      _deleting = false;
      _error = r.error ?? 'Could not delete the account.';
    });
  }

  @override
  Widget build(BuildContext context) {
    final isMail = _via == 'email';
    const red = PassColor(0xFFC2343C, 0xFFDF868B);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        22,
        12,
        22,
        22 + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.lightBg,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: const PassColor(0xFFFDEAEA, 0xFF391B1B),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  isMail ? Icons.mail_lock_rounded : Icons.lock_person_rounded,
                  color: red,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Confirm it is you',
                      style: GoogleFonts.poppins(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    Text(
                      _sending
                          ? 'Sending a code…'
                          : _to == null
                          ? 'We could not send the code.'
                          : 'Code sent on ${isMail ? 'email' : 'WhatsApp'} to $_to',
                      key: const Key('delete-code-sent-to'),
                      style: GoogleFonts.poppins(
                        fontSize: 12.5,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          TextField(
            key: const Key('delete-code-field'),
            controller: _code,
            enabled: !_deleting,
            keyboardType: TextInputType.number,
            maxLength: 6,
            textAlign: TextAlign.center,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            style: GoogleFonts.poppins(
              fontSize: 24,
              fontWeight: FontWeight.w700,
              letterSpacing: 10,
            ),
            decoration: InputDecoration(
              counterText: '',
              hintText: '••••••',
              filled: true,
              fillColor: AppColors.lightOrange,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none,
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(
                  color: AppColors.primary,
                  width: 1.5,
                ),
              ),
            ),
            onSubmitted: (_) => _delete(),
          ),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(
              _error!,
              key: const Key('delete-code-error'),
              style: GoogleFonts.poppins(fontSize: 12.5, color: red),
            ),
          ],
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: _sending || _wait > 0 ? null : _send,
              child: Text(
                _wait > 0 ? 'Resend code in ${_wait}s' : 'Resend code',
                style: GoogleFonts.poppins(fontSize: 12.5),
              ),
            ),
          ),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton(
              key: const Key('delete-code-confirm'),
              onPressed: _sending || _deleting ? null : _delete,
              style: ElevatedButton.styleFrom(
                shadowColor: const Color(0x14000000),
                backgroundColor: red,
                foregroundColor: AppColors.textPrimary,
                elevation: 4,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: _deleting
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.4,
                        color: AppColors.textPrimary,
                      ),
                    )
                  : Text(
                      'Delete my account',
                      style: GoogleFonts.poppins(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
            ),
          ),
          const SizedBox(height: 6),
          Center(
            child: TextButton(
              onPressed: _deleting
                  ? null
                  : () => Navigator.of(context).pop(false),
              child: Text(
                'Keep my account',
                style: GoogleFonts.poppins(
                  fontSize: 13,
                  color: AppColors.textSecondary,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
