import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/api/vendor_api.dart';
import '../../../../core/i18n/app_i18n.dart';
import '../../../../core/state/vendor_account.dart';
import '../../../../core/state/vendor_session.dart';
import '../../../../core/theme/pass_fonts.dart';
import '../../../../core/theme/pass_theme.dart';
import '../../../../core/theme/vendor_colors.dart';
import '../../../../core/utils/id_validators.dart';
import '../../../../core/widgets/device_check.dart';
import '../../../../core/widgets/responsive_layout.dart';
import '../../../rider/presentation/screens/rider_registration_screen.dart';
import '../widgets/auth_field.dart';
import '../widgets/vendor_auth_header.dart';
import 'vendor_forgot_password_screen.dart';
import 'vendor_otp_screen.dart';
import 'vendor_registration_screen.dart';

/// SCREEN 06 – LOGIN
/// One page for both ways in: a WhatsApp code to the mobile number, or email
/// and password. The switch keeps what was typed on the other side.
class VendorLoginScreen extends StatefulWidget {
  const VendorLoginScreen({super.key, this.email = false});

  /// Open on the email side.
  final bool email;

  @override
  State<VendorLoginScreen> createState() => _VendorLoginScreenState();
}

class _VendorLoginScreenState extends State<VendorLoginScreen> {
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();

  late bool _byEmail = widget.email;
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _phone.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _sendOtp() async {
    final phone = _phone.text.trim();
    final session = VendorSession.instance;
    await VendorApi.instance.sendOtp(
      phone,
      vendorType: session.riderFlow
          ? 'rider'
          : (session.selectedType == null
                ? null
                : vendorTypeToServer(session.selectedType!)),
    );
    if (!mounted) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) =>
            VendorOtpScreen(flow: VendorOtpFlow.login, mobileNumber: phone),
      ),
    );
  }

  Future<void> _loginWithEmail() async {
    final profile = await loginWithDeviceCheck(
      context,
      ({required replaceOtherDevice, required recover}) => VendorApi.instance.loginWithEmail(
        _email.text.trim().toLowerCase(),
        _password.text,
        replaceOtherDevice: replaceOtherDevice,
        recover: recover,
      ),
    );
    if (!mounted) return;
    await openAfterLogin(context, profile);
  }

  String? _problem() {
    if (!_byEmail) return IdValidators.mobile(_phone.text.trim());
    final email = _email.text.trim();
    if (email.isEmpty) return 'Please enter your email address';
    if (!email.contains('@') || !email.contains('.')) {
      return 'Please enter a valid email address';
    }
    return _password.text.isEmpty ? 'Please enter your password' : null;
  }

  Future<void> _submit() async {
    if (_busy) return;
    final problem = _problem();
    setState(() => _error = problem);
    if (problem != null) return;
    FocusScope.of(context).unfocus();
    setState(() => _busy = true);
    try {
      await (_byEmail ? _loginWithEmail() : _sendOtp());
    } on VendorApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _createAccount() => Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => VendorSession.instance.riderFlow
          ? const RiderRegistrationScreen()
          : const VendorRegistrationScreen(),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final session = VendorSession.instance;
    final account = session.riderFlow ? 'Rider' : session.type.shortName;
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: ResponsiveLayout(
        padding: EdgeInsets.zero,
        scrollable: false,
        child: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AuthSceneHeader(
                scene: sceneOf(session.type, rider: session.riderFlow),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Welcome back',
                      style: GoogleFonts.poppins(
                        fontSize: 27,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.6,
                        height: 1.2,
                        color: VendorColors.primaryText,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '$account account',
                      key: const Key('login-account-type'),
                      style: GoogleFonts.poppins(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: VendorColors.primaryOrange,
                      ),
                    ),
                    const SizedBox(height: 18),
                    _WaySwitch(
                      byEmail: _byEmail,
                      onChanged: (v) => setState(() {
                        _byEmail = v;
                        _error = null;
                      }),
                    ),
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
                      decoration: BoxDecoration(
                        color: VendorColors.cardBg,
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(color: VendorColors.borderSubtle),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          ..._byEmail ? _emailFields() : _phoneFields(),
                          if (_error != null) ...[
                            const SizedBox(height: 10),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Icon(
                                  LucideIcons.circleAlert,
                                  size: 16,
                                  color: PassColor(0xFFC2343C, 0xFFFF8F94),
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    _error!,
                                    key: const Key('login-error'),
                                    style: GoogleFonts.poppins(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                      color: const PassColor(
                                        0xFFC2343C,
                                        0xFFFF8F94,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                          const SizedBox(height: 18),
                          SizedBox(
                            height: 54,
                            child: ElevatedButton(
                              key: const Key('login-submit'),
                              onPressed: _busy ? null : _submit,
                              child: _busy
                                  ? const SizedBox(
                                      width: 22,
                                      height: 22,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2.4,
                                        color: VendorColors.primaryOrange,
                                      ),
                                    )
                                  : Text(
                                      _byEmail ? 'Login' : 'Send OTP',
                                      style: GoogleFonts.poppins(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    _NewHere(onTap: _createAccount),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _phoneFields() => [
    AuthField(
      key: const Key('login-phone'),
      label: 'Mobile number',
      controller: _phone,
      hint: '10-digit mobile number',
      prefixText: '+91',
      icon: LucideIcons.smartphone,
      keyboard: TextInputType.phone,
      formatters: [
        FilteringTextInputFormatter.digitsOnly,
        LengthLimitingTextInputFormatter(10),
      ],
      counter: 10,
      last: true,
      onDone: _submit,
    ),
    const SizedBox(height: 8),
    Row(
      children: [
        const Icon(
          LucideIcons.messageCircle,
          size: 15,
          color: PassColor(0xFF0B7F56, 0xFF79ECC3),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            'We send a 6-digit code on WhatsApp.',
            style: GoogleFonts.poppins(
              fontSize: 12,
              color: VendorColors.secondaryText,
            ),
          ),
        ),
      ],
    ),
  ];

  List<Widget> _emailFields() => [
    AuthField(
      key: const Key('login-email'),
      label: 'Email',
      controller: _email,
      hint: 'Your email address',
      icon: LucideIcons.mail,
      keyboard: TextInputType.emailAddress,
    ),
    AuthField(
      key: const Key('login-password'),
      label: 'Password',
      controller: _password,
      hint: 'Enter your password',
      icon: LucideIcons.lock,
      obscure: true,
      last: true,
      onDone: _submit,
    ),
    Align(
      alignment: Alignment.centerRight,
      child: TextButton(
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const VendorForgotPasswordScreen()),
        ),
        child: Text(
          'Forgot Password?',
          style: GoogleFonts.poppins(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: VendorColors.primaryOrange,
          ),
        ),
      ),
    ),
    Text(
      'Works after you verify your email and set a password in Account.',
      style: GoogleFonts.poppins(
        fontSize: 12,
        height: 1.4,
        color: VendorColors.secondaryText,
      ),
    ),
  ];
}

/// Phone | Email.
class _WaySwitch extends StatelessWidget {
  const _WaySwitch({required this.byEmail, required this.onChanged});

  final bool byEmail;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(5),
    decoration: BoxDecoration(
      color: VendorColors.lightOrange,
      borderRadius: BorderRadius.circular(18),
    ),
    child: Row(
      children: [
        Expanded(child: _side(false, LucideIcons.smartphone, 'Phone')),
        const SizedBox(width: 4),
        Expanded(child: _side(true, LucideIcons.atSign, 'Email')),
      ],
    ),
  );

  Widget _side(bool email, IconData icon, String label) {
    final on = email == byEmail;
    final color = on ? VendorColors.onAction : VendorColors.primaryText;
    return Semantics(
      button: true,
      selected: on,
      child: GestureDetector(
        key: Key(email ? 'login-way-email' : 'login-way-phone'),
        behavior: HitTestBehavior.opaque,
        onTap: () => onChanged(email),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          height: 46,
          decoration: BoxDecoration(
            color: on ? VendorColors.action : Colors.transparent,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 18, color: color),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.poppins(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: color,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// "New to Passwala? Create account" card under the login form.
class _NewHere extends StatelessWidget {
  const _NewHere({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: VendorColors.violetSoft,
    borderRadius: BorderRadius.circular(18),
    child: InkWell(
      key: const Key('login-create'),
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 13, 14, 13),
        child: Row(
          children: [
            const Icon(
              LucideIcons.userPlus,
              size: 20,
              color: VendorColors.primaryText,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'New to Passwala?',
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      color: VendorColors.primaryText,
                    ),
                  ),
                  Text(
                    'Create account',
                    style: GoogleFonts.poppins(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: VendorColors.primaryText,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              LucideIcons.arrowRight,
              size: 18,
              color: VendorColors.primaryText,
            ),
          ],
        ),
      ),
    ),
  );
}
