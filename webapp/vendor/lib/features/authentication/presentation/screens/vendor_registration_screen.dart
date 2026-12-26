import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/api/vendor_api.dart';
import '../../../../core/i18n/app_i18n.dart';
import '../../../../core/state/vendor_account.dart';
import '../../../../core/state/vendor_session.dart';
import '../../../../core/theme/pass_fonts.dart';
import '../../../../core/theme/pass_theme.dart';
import '../../../../core/theme/vendor_colors.dart';
import '../../../../core/utils/id_validators.dart';
import '../../../../core/widgets/form_section.dart';
import '../../../../core/widgets/motion.dart';
import '../../../../core/widgets/responsive_layout.dart';
import '../../../../core/widgets/scene_art.dart';
import '../../../../core/widgets/vendor_category_card.dart';
import '../../../vendor_registration/data/models/vendor_registration_draft.dart';
import '../widgets/auth_field.dart';
import '../widgets/vendor_auth_header.dart';
import 'vendor_login_screen.dart';
import 'vendor_otp_screen.dart';

/// SCREEN 08 – CREATE ACCOUNT
/// Four short steps: the business, the owner, the address, then identity with
/// a last look at everything. Each step is checked before the next one opens,
/// and every number is checked against its real format before the OTP goes out.
class VendorRegistrationScreen extends StatefulWidget {
  const VendorRegistrationScreen({super.key});

  @override
  State<VendorRegistrationScreen> createState() =>
      _VendorRegistrationScreenState();
}

const _steps = [
  (LucideIcons.store, 'Business', 'Tell us about your business'),
  (LucideIcons.user, 'You', 'Who runs it?'),
  (LucideIcons.mapPin, 'Address', 'Where can customers find you?'),
  (LucideIcons.shieldCheck, 'Identity', 'Check and create'),
];

class _VendorRegistrationScreenState extends State<VendorRegistrationScreen> {
  final _formKeys = List.generate(_steps.length, (_) => GlobalKey<FormState>());
  final _scroll = ScrollController();
  int _step = 0;

  final _name = TextEditingController();
  final _mobile = TextEditingController();
  final _email = TextEditingController();
  final _business = TextEditingController();
  final _gst = TextEditingController();
  final _licence = TextEditingController();
  final _aadhaar = TextEditingController();
  final _address = TextEditingController();
  final _city = TextEditingController();
  final _state = TextEditingController(text: 'Gujarat');
  final _pincode = TextEditingController();

  late VendorCategoryType _type = VendorSession.instance.type;
  bool _agreed = false;
  bool _showAgreeError = false;
  bool _busy = false;

  @override
  void dispose() {
    _scroll.dispose();
    for (final c in [
      _name,
      _mobile,
      _email,
      _business,
      _gst,
      _licence,
      _aadhaar,
      _address,
      _city,
      _state,
      _pincode,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  void _go(int step) {
    FocusScope.of(context).unfocus();
    setState(() => _step = step);
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  void _next() {
    if (!_formKeys[_step].currentState!.validate()) return;
    if (_step < _steps.length - 1) {
      _go(_step + 1);
    } else {
      _submit();
    }
  }

  Future<void> _submit() async {
    if (_busy) return;
    setState(() => _showAgreeError = !_agreed);
    if (!_agreed) return;

    VendorSession.instance.selectedType = _type;
    final mobile = IdValidators.digitsOnly(_mobile.text);
    final aadhaar = IdValidators.digitsOnly(_aadhaar.text);
    final draft = VendorRegistrationDraft(
      vendorType: _type,
      ownerLegalName: _name.text.trim(),
      ownerMobile: mobile,
      ownerEmail: _email.text.trim(),
      businessName: _business.text.trim(),
      businessContactMobile: mobile,
      businessContactEmail: _email.text.trim(),
      gstNumber: _gst.text.trim().isEmpty
          ? null
          : _gst.text.trim().toUpperCase(),
      licenceNumber: _licence.text.trim().isEmpty ? null : _licence.text.trim(),
      aadhaarLast4: aadhaar.substring(aadhaar.length - 4),
      streetRoad: _address.text.trim(),
      city: _city.text.trim(),
      state: _state.text.trim(),
      pinCode: IdValidators.digitsOnly(_pincode.text),
    );

    // Sent with the OTP so the server checks it before the code goes out;
    // the full Aadhaar number goes only to the server, which keeps the last 4.
    final registration = <String, dynamic>{
      'fullName': draft.ownerLegalName,
      'businessName': draft.businessName,
      'vendorType': vendorTypeToServer(_type),
      'email': draft.ownerEmail.isEmpty ? null : draft.ownerEmail,
      'gstNumber': draft.gstNumber,
      'licenceNumber': draft.licenceNumber,
      'aadhaarNumber': aadhaar,
      'address': {
        'addressLine': draft.streetRoad,
        'city': draft.city,
        'state': draft.state.isEmpty ? null : draft.state,
        'pincode': draft.pinCode,
      },
      'acceptedTerms': true,
    };

    setState(() => _busy = true);
    try {
      await VendorApi.instance.sendOtp(
        mobile,
        purpose: 'register',
        registration: registration,
      );
      if (!mounted) return;
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (context) => VendorOtpScreen(
            flow: VendorOtpFlow.registration,
            mobileNumber: mobile,
            vendorName: draft.ownerLegalName,
            email: draft.ownerEmail,
            selectedCategory: _type,
            draft: draft,
            registration: registration,
          ),
        ),
      );
    } on VendorApiException catch (e) {
      if (mounted) showVendorMessage(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final last = _step == _steps.length - 1;
    return PopScope(
      canPop: _step == 0,
      // Back goes one step back; nothing that was typed is lost.
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _go(_step - 1);
      },
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          title: Text(
            'Create account',
            style: GoogleFonts.poppins(fontWeight: FontWeight.w700),
          ),
        ),
        body: ResponsiveLayout(
          padding: EdgeInsets.zero,
          scrollable: false,
          child: Column(
            children: [
              _Progress(step: _step, onTap: (i) => i < _step ? _go(i) : null),
              Expanded(
                child: SingleChildScrollView(
                  controller: _scroll,
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                  child: FadeSlideIn(
                    key: ValueKey(_step),
                    child: Form(
                      key: _formKeys[_step],
                      autovalidateMode: AutovalidateMode.onUserInteraction,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _StepScene(
                            scene: switch (_step) {
                              0 => sceneOf(_type),
                              1 => Scene.login,
                              2 => Scene.rides,
                              _ => Scene.growth,
                            },
                            title: _steps[_step].$3,
                          ),
                          const SizedBox(height: 14),
                          ...switch (_step) {
                            0 => _businessStep(),
                            1 => _ownerStep(),
                            2 => _addressStep(),
                            _ => _identityStep(),
                          },
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        bottomNavigationBar: FormBottomBar(
          primaryLabel: _busy
              ? 'Sending OTP...'
              : (last ? 'Create account' : 'Continue'),
          primaryIcon: last ? LucideIcons.check : LucideIcons.arrowRight,
          onPrimary: _busy ? null : _next,
          secondaryLabel: _step == 0 ? null : 'Back',
          secondaryIcon: LucideIcons.arrowLeft,
          onSecondary: _busy ? null : () => _go(_step - 1),
        ),
      ),
    );
  }

  List<Widget> _businessStep() => [
    for (final t in VendorCategoryType.values)
      _TypeOption(
        type: t,
        selected: _type == t,
        onTap: () => setState(() => _type = t),
      ),
    const SizedBox(height: 4),
    _card([
      AuthField(
        label: _type.businessNameLabel,
        controller: _business,
        hint: _type.businessNameHint,
        icon: LucideIcons.store,
        validator: trError(IdValidators.businessName),
        capitalization: TextCapitalization.words,
        formatters: [LengthLimitingTextInputFormatter(60)],
      ),
      AuthField(
        label: 'GST number',
        optional: true,
        controller: _gst,
        hint: '15 characters, e.g. 24ABCDE1234F1Z5',
        icon: LucideIcons.receipt,
        validator: trError(IdValidators.optionalGst),
        capitalization: TextCapitalization.characters,
        formatters: [
          FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9]')),
          UpperCaseInputFormatter(),
          LengthLimitingTextInputFormatter(15),
        ],
        counter: 15,
      ),
      AuthField(
        label: _type.licenceLabel,
        optional: true,
        controller: _licence,
        hint: 'e.g. PII/AHM/2024/12345',
        icon: LucideIcons.crown,
        validator: trError(IdValidators.optionalLicence),
        capitalization: TextCapitalization.characters,
        formatters: [
          FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9/\-]')),
          LengthLimitingTextInputFormatter(25),
        ],
        last: true,
      ),
    ]),
    Center(
      child: TextButton(
        onPressed: () => Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const VendorLoginScreen()),
        ),
        child: Text.rich(
          TextSpan(
            text: 'Already have an account? ',
            style: GoogleFonts.poppins(
              color: VendorColors.secondaryText,
              fontWeight: FontWeight.w500,
            ),
            children: [
              TextSpan(
                text: 'Login',
                style: GoogleFonts.poppins(
                  color: VendorColors.primaryOrange,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          style: GoogleFonts.poppins(fontSize: 13.5),
        ),
      ),
    ),
  ];

  List<Widget> _ownerStep() => [
    _card([
      AuthField(
        label: 'Full name',
        controller: _name,
        hint: 'As on your Aadhaar',
        icon: LucideIcons.idCard,
        validator: trError(IdValidators.name),
        capitalization: TextCapitalization.words,
        formatters: [
          FilteringTextInputFormatter.allow(RegExp(r"[A-Za-z .']")),
          LengthLimitingTextInputFormatter(50),
        ],
      ),
      AuthField(
        label: 'Mobile number',
        controller: _mobile,
        hint: '10-digit mobile number',
        prefixText: '+91  ',
        icon: LucideIcons.smartphone,
        keyboard: TextInputType.phone,
        validator: trError(IdValidators.mobile),
        formatters: [
          FilteringTextInputFormatter.digitsOnly,
          LengthLimitingTextInputFormatter(10),
        ],
      ),
      AuthField(
        label: 'Email',
        optional: true,
        controller: _email,
        hint: 'For receipts and account help',
        icon: LucideIcons.atSign,
        keyboard: TextInputType.emailAddress,
        validator: trError(IdValidators.optionalEmail),
        last: true,
      ),
    ]),
    const _Note(
      LucideIcons.messageCircle,
      'We send a 6-digit code to this number on WhatsApp.',
    ),
  ];

  List<Widget> _addressStep() => [
    _card([
      AuthField(
        label: 'Shop no., building, street',
        controller: _address,
        hint: 'e.g. Shop 4, Sahjanand Complex, CG Road',
        icon: Icons.home_work_outlined,
        validator: trError(IdValidators.addressLine),
        capitalization: TextCapitalization.words,
        formatters: [LengthLimitingTextInputFormatter(200)],
      ),
      AuthField(
        label: 'City',
        controller: _city,
        hint: 'e.g. Ahmedabad',
        icon: LucideIcons.building2,
        validator: trError(IdValidators.city),
        capitalization: TextCapitalization.words,
        formatters: [
          FilteringTextInputFormatter.allow(RegExp(r"[A-Za-z .'-]")),
          LengthLimitingTextInputFormatter(60),
        ],
      ),
      AuthField(
        label: 'State',
        optional: true,
        controller: _state,
        hint: 'e.g. Gujarat',
        icon: LucideIcons.map,
        validator: trError(IdValidators.optionalState),
        capitalization: TextCapitalization.words,
        formatters: [
          FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z .&-]')),
          LengthLimitingTextInputFormatter(60),
        ],
      ),
      AuthField(
        label: 'PIN code',
        controller: _pincode,
        hint: '6-digit PIN code',
        icon: LucideIcons.mapPinned,
        keyboard: TextInputType.number,
        validator: trError(IdValidators.pincode),
        formatters: [
          FilteringTextInputFormatter.digitsOnly,
          LengthLimitingTextInputFormatter(6),
        ],
        counter: 6,
        last: true,
      ),
    ]),
  ];

  List<Widget> _identityStep() => [
    _Summary(
      rows: [
        (_type.icon, _business.text.trim(), _type.shortName, 0),
        (
          LucideIcons.user,
          _name.text.trim(),
          '+91 ${IdValidators.digitsOnly(_mobile.text)}',
          1,
        ),
        (
          LucideIcons.mapPin,
          _address.text.trim(),
          '${_city.text.trim()} ${_pincode.text.trim()}',
          2,
        ),
      ],
      onEdit: _go,
    ),
    const SizedBox(height: 12),
    _card([
      AuthField(
        label: 'Aadhaar number',
        controller: _aadhaar,
        hint: '1234 5678 9012',
        icon: LucideIcons.creditCard,
        keyboard: TextInputType.number,
        validator: trError(IdValidators.aadhaar),
        formatters: [AadhaarInputFormatter()],
        obscure: true,
        counter: 12,
        last: true,
      ),
    ]),
    const _Note(
      LucideIcons.lock,
      'We check the number and keep only the last 4 digits.',
    ),
    const SizedBox(height: 12),
    _AgreeBox(
      value: _agreed,
      showError: _showAgreeError,
      onChanged: (v) => setState(() {
        _agreed = v;
        if (v) _showAgreeError = false;
      }),
    ),
  ];

  Widget _card(List<Widget> fields) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: VendorColors.cardBg,
      borderRadius: BorderRadius.circular(22),
      border: Border.all(color: VendorColors.borderSubtle),
    ),
    child: Column(children: fields),
  );
}

/// The four steps on top: done, now, next. Tapping a done step goes back to it.
class _Progress extends StatelessWidget {
  const _Progress({required this.step, required this.onTap});

  final int step;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 2, 16, 12),
    child: Row(
      children: [
        for (var i = 0; i < _steps.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: GestureDetector(
              key: Key('register-step-${i + 1}'),
              behavior: HitTestBehavior.opaque,
              onTap: () => onTap(i),
              child: Column(
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    height: 6,
                    decoration: BoxDecoration(
                      color: i <= step
                          ? VendorColors.glow
                          : VendorColors.border,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        i < step ? LucideIcons.circleCheck : _steps[i].$1,
                        size: 13,
                        color: i <= step
                            ? VendorColors.primaryOrange
                            : VendorColors.secondaryText,
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          _steps[i].$2,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.poppins(
                            fontSize: 11,
                            fontWeight: i == step
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: i <= step
                                ? VendorColors.primaryText
                                : VendorColors.secondaryText,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    ),
  );
}

/// The picture and question of a step.
class _StepScene extends StatelessWidget {
  const _StepScene({required this.scene, required this.title});

  final Scene scene;
  final String title;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: SizedBox(
          key: const Key('register-banner'),
          height: 124,
          width: double.infinity,
          child: SceneArt(scene),
        ),
      ),
      const SizedBox(height: 14),
      Text(
        title,
        style: GoogleFonts.poppins(
          fontSize: 21,
          height: 1.25,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.4,
          color: VendorColors.primaryText,
        ),
      ),
    ],
  );
}

class _Note extends StatelessWidget {
  const _Note(this.icon, this.text);

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 10, 4, 0),
    child: Row(
      children: [
        Icon(icon, size: 15, color: VendorColors.secondaryText),
        const SizedBox(width: 7),
        Expanded(
          child: Text(
            text,
            style: GoogleFonts.poppins(
              fontSize: 12,
              color: VendorColors.secondaryText,
            ),
          ),
        ),
      ],
    ),
  );
}

/// One kind of business, with its own small picture.
class _TypeOption extends StatelessWidget {
  const _TypeOption({
    required this.type,
    required this.selected,
    required this.onTap,
  });

  final VendorCategoryType type;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? VendorColors.lightOrange : VendorColors.cardBg,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          key: Key('register-type-${type.name}'),
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: selected
                    ? VendorColors.primaryOrange
                    : VendorColors.borderSubtle,
                width: selected ? 1.8 : 1,
              ),
            ),
            child: Row(
              children: [
                Icon(
                  type.icon,
                  size: 22,
                  color: selected
                      ? VendorColors.primaryOrange
                      : VendorColors.secondaryText,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        type.shortName,
                        style: GoogleFonts.poppins(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                          color: VendorColors.primaryText,
                        ),
                      ),
                      Text(
                        type.tagline,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.poppins(
                          fontSize: 11.5,
                          color: VendorColors.secondaryText,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  selected ? LucideIcons.circleCheck : LucideIcons.circle,
                  size: 20,
                  color: selected
                      ? VendorColors.primaryOrange
                      : VendorColors.border,
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

/// What was filled in the earlier steps; a tap on a line edits it.
class _Summary extends StatelessWidget {
  const _Summary({required this.rows, required this.onEdit});

  final List<(IconData, String, String, int)> rows;
  final ValueChanged<int> onEdit;

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: VendorColors.cardBg,
      borderRadius: BorderRadius.circular(22),
      border: Border.all(color: VendorColors.borderSubtle),
    ),
    child: Column(
      children: [
        for (final (icon, title, sub, step) in rows)
          InkWell(
            borderRadius: BorderRadius.circular(22),
            onTap: () => onEdit(step),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
              child: Row(
                children: [
                  Icon(icon, size: 19, color: VendorColors.primaryOrange),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.poppins(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: VendorColors.primaryText,
                          ),
                        ),
                        Text(
                          sub,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            color: VendorColors.secondaryText,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(
                    LucideIcons.pencil,
                    size: 16,
                    color: VendorColors.secondaryText,
                  ),
                ],
              ),
            ),
          ),
      ],
    ),
  );
}

class _AgreeBox extends StatelessWidget {
  final bool value;
  final bool showError;
  final ValueChanged<bool> onChanged;

  const _AgreeBox({
    required this.value,
    required this.showError,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => onChanged(!value),
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.fromLTRB(6, 6, 12, 6),
        decoration: BoxDecoration(
          color: VendorColors.cardBg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: showError
                ? const PassColor(0xFFC2343C, 0xFFD6666C)
                : const PassColor(0xFFCDEBEC, 0xFF385152),
          ),
        ),
        child: Row(
          children: [
            Checkbox(value: value, onChanged: (v) => onChanged(v ?? false)),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'I confirm these details are mine and agree to the Passwala '
                    'terms and privacy policy. My Aadhaar number is used only '
                    'to check my identity; Passwala keeps only its last 4 digits.',
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      height: 1.4,
                      color: showError
                          ? const PassColor(0xFFC2343C, 0xFFDF868B)
                          : VendorColors.primaryText,
                    ),
                  ),
                  TextButton(
                    key: const Key('open-privacy-policy'),
                    onPressed: () => launchUrl(
                      Uri.parse(
                        'https://passwala-vendor-api.onrender.com/privacy',
                      ),
                      mode: LaunchMode.externalApplication,
                    ),
                    style: TextButton.styleFrom(
                      padding: EdgeInsets.zero,
                      minimumSize: const Size(0, 32),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: Text(
                      'Read the privacy policy',
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: VendorColors.primaryOrange,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
