import 'package:passwala_vendor/core/widgets/scene_art.dart';
import 'package:passwala_vendor/core/theme/pass_theme.dart';
import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import '../../../../core/widgets/pic_banner.dart';
import 'package:flutter/services.dart';
import 'package:passwala_vendor/core/theme/pass_fonts.dart';

import '../../../../core/api/vendor_api.dart';
import '../../../../core/i18n/app_i18n.dart';
import '../../../../core/state/vendor_account.dart';
import '../../../../core/theme/vendor_colors.dart';
import '../../../../core/utils/id_validators.dart';
import '../../../../core/widgets/form_section.dart';
import '../../../../core/widgets/responsive_layout.dart';
import '../../../authentication/presentation/screens/vendor_otp_screen.dart';
import '../../../vendor_registration/data/models/vendor_registration_draft.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Checks for the rider form (the server checks them again).
class RiderValidators {
  RiderValidators._();

  /// GJ01AB1234 (spaces and dashes are ignored).
  static String? vehicleNumber(String? v) {
    final s = (v ?? '').toUpperCase().replaceAll(RegExp(r'[\s-]'), '');
    if (s.isEmpty) return 'Enter your vehicle number';
    if (!RegExp(r'^[A-Z]{2}\d{1,2}[A-Z]{0,3}\d{4}$').hasMatch(s)) {
      return 'Enter a valid number, for example GJ01AB1234';
    }
    return null;
  }

  /// Required for riders: 8 to 20 letters and digits, with a digit.
  static String? drivingLicence(String? v) {
    final s = (v ?? '').toUpperCase().replaceAll(RegExp(r'[\s-]'), '');
    if (s.isEmpty) return 'Enter your driving licence number';
    if (!RegExp(r'^[A-Z0-9]{8,20}$').hasMatch(s) ||
        !RegExp(r'\d').hasMatch(s)) {
      return 'Enter a valid licence number (8 to 20 letters and digits)';
    }
    return null;
  }
}

/// Bank detail checks shared by sign-up and "Change bank details".
class BankValidators {
  BankValidators._();

  static String? holder(String? v) {
    final s = (v ?? '').trim();
    if (s.length < 2) return 'Enter the account holder name, as in the bank';
    if (!RegExp(r"^[A-Za-z][A-Za-z .'-]*$").hasMatch(s)) {
      return 'Use letters only';
    }
    return null;
  }

  static String? account(String? v) {
    final s = (v ?? '').replaceAll(RegExp(r'\s'), '');
    if (s.isEmpty) return 'Enter your bank account number';
    if (!RegExp(r'^\d{9,18}$').hasMatch(s)) {
      return 'Account number is 9 to 18 digits';
    }
    if (RegExp(r'^(\d)\1+$').hasMatch(s)) return 'Enter a real account number';
    return null;
  }

  static String? ifsc(String? v) {
    final s = (v ?? '').trim().toUpperCase();
    if (s.isEmpty) return 'Enter the IFSC code';
    if (!RegExp(r'^[A-Z]{4}0[A-Z0-9]{6}$').hasMatch(s)) {
      return 'Enter a valid IFSC, for example SBIN0001234';
    }
    return null;
  }

  static String? optionalUpi(String? v) {
    final s = (v ?? '').trim().toLowerCase();
    if (s.isEmpty) return null;
    if (!RegExp(r'^[a-z0-9._-]{2,40}@[a-z][a-z0-9.-]{1,20}$').hasMatch(s)) {
      return 'Enter a valid UPI ID, for example name@bank';
    }
    return null;
  }
}

/// The bank form fields, used on sign-up and when the bank details change.
class BankFields extends StatelessWidget {
  const BankFields({
    super.key,
    required this.holder,
    required this.account,
    required this.confirm,
    required this.ifsc,
    required this.bankName,
    required this.upi,
  });

  final TextEditingController holder, account, confirm, ifsc, bankName, upi;

  InputDecoration _d(String label, String hint) => InputDecoration(
    labelText: label,
    hintText: hint,
    filled: true,
    fillColor: VendorColors.cardBg,
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: VendorColors.border),
    ),
  );

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: 12);
    return Column(
      children: [
        TextFormField(
          key: const Key('bank-holder'),
          controller: holder,
          textCapitalization: TextCapitalization.words,
          decoration: _d('Account holder name', 'As in the bank'),
          validator: trError(BankValidators.holder),
        ),
        gap,
        TextFormField(
          key: const Key('bank-account'),
          controller: account,
          keyboardType: TextInputType.number,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(18),
          ],
          decoration: _d('Account number', '9 to 18 digits'),
          validator: trError(BankValidators.account),
        ),
        gap,
        TextFormField(
          key: const Key('bank-confirm'),
          controller: confirm,
          keyboardType: TextInputType.number,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(18),
          ],
          decoration: _d('Confirm account number', 'Type it again'),
          validator: trError((v) => v != account.text
              ? 'The two account numbers are not the same'
              : null),
        ),
        gap,
        TextFormField(
          key: const Key('bank-ifsc'),
          controller: ifsc,
          textCapitalization: TextCapitalization.characters,
          inputFormatters: [LengthLimitingTextInputFormatter(11)],
          decoration: _d('IFSC code', 'SBIN0001234'),
          validator: trError(BankValidators.ifsc),
        ),
        gap,
        TextFormField(
          key: const Key('bank-name'),
          controller: bankName,
          textCapitalization: TextCapitalization.words,
          decoration: _d('Bank name (optional)', 'State Bank of India'),
        ),
        gap,
        TextFormField(
          key: const Key('bank-upi'),
          controller: upi,
          keyboardType: TextInputType.emailAddress,
          decoration: _d('UPI ID (optional)', 'name@bank'),
          validator: trError(BankValidators.optionalUpi),
        ),
      ],
    );
  }
}

/// Create a RIDER account. A rider account is only for riding: it cannot
/// open a shop, service or event, or add another business.
class RiderRegistrationScreen extends StatefulWidget {
  const RiderRegistrationScreen({super.key});

  @override
  State<RiderRegistrationScreen> createState() =>
      _RiderRegistrationScreenState();
}

class _RiderRegistrationScreenState extends State<RiderRegistrationScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _mobile = TextEditingController();
  final _email = TextEditingController();
  final _vehicleNumber = TextEditingController();
  final _licence = TextEditingController();
  final _aadhaar = TextEditingController();
  final _address = TextEditingController();
  final _city = TextEditingController();
  final _pincode = TextEditingController();
  final _bankHolder = TextEditingController();
  final _bankAccount = TextEditingController();
  final _bankConfirm = TextEditingController();
  final _bankIfsc = TextEditingController();
  final _bankName = TextEditingController();
  final _bankUpi = TextEditingController();

  String _vehicle = 'bike';
  bool _agreed = false;
  bool _showAgreeError = false;
  bool _busy = false;

  @override
  void dispose() {
    for (final c in [
      _name,
      _mobile,
      _email,
      _vehicleNumber,
      _licence,
      _aadhaar,
      _address,
      _city,
      _pincode,
      _bankHolder,
      _bankAccount,
      _bankConfirm,
      _bankIfsc,
      _bankName,
      _bankUpi,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  InputDecoration _dec(String label, String hint, {String? prefix}) =>
      InputDecoration(
        labelText: label,
        hintText: hint,
        prefixText: prefix,
        filled: true,
        fillColor: VendorColors.cardBg,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: VendorColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: VendorColors.border),
        ),
      );

  Widget _gap() => const SizedBox(height: 12);

  Future<void> _submit() async {
    if (_busy) return;
    final ok = _formKey.currentState!.validate();
    setState(() => _showAgreeError = !_agreed);
    if (!ok || !_agreed) return;

    final mobile = IdValidators.digitsOnly(_mobile.text);
    final aadhaar = IdValidators.digitsOnly(_aadhaar.text);
    final registration = <String, dynamic>{
      'fullName': _name.text.trim(),
      'vendorType': 'rider',
      'email': _email.text.trim().isEmpty ? null : _email.text.trim(),
      'vehicleType': _vehicle,
      'vehicleNumber': _vehicleNumber.text.trim(),
      'licenceNumber': _licence.text.trim(),
      'aadhaarNumber': aadhaar,
      'bank': {
        'holderName': _bankHolder.text.trim(),
        'accountNumber': _bankAccount.text.trim(),
        'ifsc': _bankIfsc.text.trim().toUpperCase(),
        'bankName': _bankName.text.trim(),
        'upiId': _bankUpi.text.trim(),
      },
      'address': {
        'addressLine': _address.text.trim(),
        'city': _city.text.trim(),
        'pincode': IdValidators.digitsOnly(_pincode.text),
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
          builder: (_) => VendorOtpScreen(
            flow: VendorOtpFlow.registration,
            mobileNumber: mobile,
            vendorName: _name.text.trim(),
            email: _email.text.trim(),
            registration: registration,
            draft: VendorRegistrationDraft(
              ownerLegalName: _name.text.trim(),
              ownerMobile: mobile,
            ),
          ),
        ),
      );
    } on VendorApiException catch (e) {
      if (mounted) showVendorMessage(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _vehicleChip(String id, String label, IconData icon) {
    final selected = _vehicle == id;
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.only(right: 8),
        child: InkWell(
          key: Key('rider-vehicle-$id'),
          borderRadius: BorderRadius.circular(14),
          onTap: () => setState(() => _vehicle = id),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(
              color: selected ? VendorColors.lightOrange : VendorColors.cardBg,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: selected
                    ? VendorColors.primaryOrange
                    : VendorColors.border,
                width: selected ? 1.8 : 1,
              ),
            ),
            child: Column(
              children: [
                Icon(
                  icon,
                  color: selected
                      ? VendorColors.primaryOrange
                      : VendorColors.secondaryText,
                ),
                Text(
                  label,
                  style: GoogleFonts.poppins(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: Text(
          'Join as a Rider',
          style: GoogleFonts.poppins(fontWeight: FontWeight.w700),
        ),
      ),
      body: ResponsiveLayout(
        padding: EdgeInsets.zero,
        scrollable: false,
        child: Form(
          key: _formKey,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          // A plain column (not a lazy list), so "Create rider account" checks
          // every field, also the ones scrolled out of sight.
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const PicBanner(
                  scene: Scene.rides,
                  title: 'Ride with Passwala',
                  subtitle:
                      'A rider account is only for riding. It cannot open a shop, service or event.',
                ),
                const SizedBox(height: 14),
                FormSectionCard(
                  icon: LucideIcons.user,
                  title: 'Your details',
                  children: [
                    TextFormField(
                      key: const Key('rider-name'),
                      controller: _name,
                      textCapitalization: TextCapitalization.words,
                      decoration: _dec('Full name', 'As on your licence'),
                      validator: trError(IdValidators.name),
                    ),
                    _gap(),
                    TextFormField(
                      key: const Key('rider-mobile'),
                      controller: _mobile,
                      keyboardType: TextInputType.phone,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(10),
                      ],
                      decoration: _dec(
                        'Mobile number',
                        '10-digit mobile number',
                        prefix: '+91 ',
                      ),
                      validator: trError(IdValidators.mobile),
                    ),
                    _gap(),
                    TextFormField(
                      key: const Key('rider-email'),
                      controller: _email,
                      keyboardType: TextInputType.emailAddress,
                      decoration: _dec('Email (optional)', 'name@example.com'),
                      validator: trError(IdValidators.optionalEmail),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                FormSectionCard(
                  icon: LucideIcons.bike,
                  title: 'Your vehicle',
                  children: [
                    Row(
                      children: [
                        _vehicleChip('bike', 'Bike', LucideIcons.bike),
                        _vehicleChip('auto', 'Auto', LucideIcons.car),
                        _vehicleChip('car', 'Car', LucideIcons.car),
                      ],
                    ),
                    _gap(),
                    TextFormField(
                      key: const Key('rider-vehicle-number'),
                      controller: _vehicleNumber,
                      textCapitalization: TextCapitalization.characters,
                      inputFormatters: [LengthLimitingTextInputFormatter(14)],
                      decoration: _dec('Vehicle number', 'GJ01AB1234'),
                      validator: trError(RiderValidators.vehicleNumber),
                    ),
                    _gap(),
                    TextFormField(
                      key: const Key('rider-licence'),
                      controller: _licence,
                      textCapitalization: TextCapitalization.characters,
                      inputFormatters: [LengthLimitingTextInputFormatter(24)],
                      decoration: _dec(
                        'Driving licence number',
                        'GJ0120200012345',
                      ),
                      validator: trError(RiderValidators.drivingLicence),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                FormSectionCard(
                  icon: LucideIcons.landmark,
                  title: 'Bank details',
                  subtitle:
                      'Passwala sends your earnings to this account. It is kept safe and shown only to Passwala.',
                  children: [
                    BankFields(
                      holder: _bankHolder,
                      account: _bankAccount,
                      confirm: _bankConfirm,
                      ifsc: _bankIfsc,
                      bankName: _bankName,
                      upi: _bankUpi,
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                FormSectionCard(
                  icon: LucideIcons.idCard,
                  title: 'Identity and address',
                  subtitle:
                      'The full Aadhaar number is never stored. Only the last 4 digits are kept.',
                  children: [
                    TextFormField(
                      key: const Key('rider-aadhaar'),
                      controller: _aadhaar,
                      keyboardType: TextInputType.number,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(12),
                      ],
                      decoration: _dec('Aadhaar number', '12-digit Aadhaar'),
                      validator: trError(IdValidators.aadhaar),
                    ),
                    _gap(),
                    TextFormField(
                      key: const Key('rider-address'),
                      controller: _address,
                      decoration: _dec('Address', 'House, street, area'),
                      validator: trError(IdValidators.addressLine),
                    ),
                    _gap(),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            key: const Key('rider-city'),
                            controller: _city,
                            textCapitalization: TextCapitalization.words,
                            decoration: _dec('City', 'Ahmedabad'),
                            validator: trError(IdValidators.city),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextFormField(
                            key: const Key('rider-pincode'),
                            controller: _pincode,
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                              LengthLimitingTextInputFormatter(6),
                            ],
                            decoration: _dec('PIN code', '6 digits'),
                            validator: trError(IdValidators.pincode),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                InkWell(
                  key: const Key('rider-agree'),
                  onTap: () => setState(() {
                    _agreed = !_agreed;
                    _showAgreeError = false;
                  }),
                  child: Row(
                    children: [
                      Checkbox(
                        value: _agreed,
                        onChanged: (v) => setState(() {
                          _agreed = v ?? false;
                          _showAgreeError = false;
                        }),
                      ),
                      Expanded(
                        child: Text(
                          'I agree to the Passwala Terms and Privacy Policy, and my details are true.',
                          style: GoogleFonts.poppins(
                            fontSize: 12.5,
                            color: _showAgreeError
                                ? const PassColor(0xFFC2343C, 0xFFDF868B)
                                : VendorColors.primaryText,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 90),
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: FormBottomBar(
        primaryLabel: _busy ? 'Sending OTP...' : 'Create rider account',
        primaryIcon: LucideIcons.arrowRight,
        onPrimary: _busy ? null : _submit,
      ),
    );
  }
}
