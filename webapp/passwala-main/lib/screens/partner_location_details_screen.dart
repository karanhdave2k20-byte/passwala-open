import 'package:passwala/constants/app_colors.dart';
import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import '../i18n/app_i18n.dart';
import 'package:flutter/services.dart';
import 'package:passwala/theme/pass_fonts.dart';
import '../widgets/app_bottom_nav.dart';
import '../models/partner_application_model.dart';
import 'partner_application_review_screen.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Passwala – Screen 78: Business Location & Details
///
/// Features:
/// 1. Header: "Business Location" with back navigation
/// 2. Step indicator (Step 3 of 4)
/// 3. Manual address form fields:
///    - Address Line 1 (Required)
///    - Address Line 2 (Optional)
///    - Area / Locality (Required)
///    - City (Required)
///    - State (Required)
///    - PIN Code (Required, 6 digits)
///    - Website (Optional)
///    - Alternate Email (Optional)
///    - Operating Hours (Optional, for shops/services)
/// 4. No location permissions requested
/// 5. No fake GPS, map markers, or coordinates
/// 6. Preserves data and navigates to Screen 79
/// 7. Responsive desktop container wrapper
class PartnerLocationDetailsScreen extends StatefulWidget {
  final PartnerApplicationModel application;

  const PartnerLocationDetailsScreen({super.key, required this.application});

  @override
  State<PartnerLocationDetailsScreen> createState() =>
      _PartnerLocationDetailsScreenState();
}

class _PartnerLocationDetailsScreenState
    extends State<PartnerLocationDetailsScreen> {
  final _formKey = GlobalKey<FormState>();

  late TextEditingController _addressLine1Controller;
  late TextEditingController _addressLine2Controller;
  late TextEditingController _areaController;
  late TextEditingController _cityController;
  late TextEditingController _stateController;
  late TextEditingController _pinCodeController;
  late TextEditingController _websiteController;
  late TextEditingController _altEmailController;
  late TextEditingController _openingHoursController;

  @override
  void initState() {
    super.initState();
    _addressLine1Controller = TextEditingController(
      text: widget.application.addressLine1,
    );
    _addressLine2Controller = TextEditingController(
      text: widget.application.addressLine2 ?? '',
    );
    _areaController = TextEditingController(
      text: widget.application.areaLocality,
    );
    _cityController = TextEditingController(text: widget.application.city);
    _stateController = TextEditingController(text: widget.application.state);
    _pinCodeController = TextEditingController(
      text: widget.application.pinCode,
    );
    _websiteController = TextEditingController(
      text: widget.application.website ?? '',
    );
    _altEmailController = TextEditingController(
      text: widget.application.alternateEmail ?? '',
    );
    _openingHoursController = TextEditingController(
      text: widget.application.openingHours ?? '',
    );
  }

  @override
  void dispose() {
    _addressLine1Controller.dispose();
    _addressLine2Controller.dispose();
    _areaController.dispose();
    _cityController.dispose();
    _stateController.dispose();
    _pinCodeController.dispose();
    _websiteController.dispose();
    _altEmailController.dispose();
    _openingHoursController.dispose();
    super.dispose();
  }

  bool get _showsOpeningHours =>
      widget.application.partnerType != 'Event Organizer';

  void _onContinue() {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    final updated = widget.application.copyWith(
      addressLine1: _addressLine1Controller.text.trim(),
      addressLine2: _addressLine2Controller.text.trim().isNotEmpty
          ? _addressLine2Controller.text.trim()
          : null,
      areaLocality: _areaController.text.trim(),
      city: _cityController.text.trim(),
      state: _stateController.text.trim(),
      pinCode: _pinCodeController.text.trim(),
      website: _websiteController.text.trim().isNotEmpty
          ? _websiteController.text.trim()
          : null,
      alternateEmail: _altEmailController.text.trim().isNotEmpty
          ? _altEmailController.text.trim()
          : null,
      openingHours: _openingHoursController.text.trim().isNotEmpty
          ? _openingHoursController.text.trim()
          : null,
    );

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PartnerApplicationReviewScreen(application: updated),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = MediaQuery.of(context).size.width > 600;

    final body = Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: Colors.transparent,
        elevation: 0,
        surfaceTintColor: Colors.transparent,

        title: Text(
          'Location & Contact',
          style: GoogleFonts.poppins(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: AppColors.textPrimary,
          ),
        ),
        centerTitle: true,
      ),
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
            decoration: BoxDecoration(
              color: AppColors.surface,
              border: const Border(top: BorderSide(color: AppColors.border)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.05),
                  blurRadius: 10,
                  offset: const Offset(0, -3),
                ),
              ],
            ),
            child: SafeArea(
              child: SizedBox(
                height: 52,
                child: ElevatedButton(
                  onPressed: _onContinue,
                  style: ElevatedButton.styleFrom(
                    shadowColor: const Color(0x14000000),
                    backgroundColor: AppColors.action,
                    foregroundColor: AppColors.onAction,
                    elevation: 4,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        'Review Application',
                        style: GoogleFonts.poppins(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Icon(LucideIcons.arrowRight, size: 18),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const AppBottomNav(current: AppTab.profile),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Step indicator
              _buildStepIndicator(),

              const SizedBox(height: 20),

              // Manual Entry Notice
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: AppColors.lightBg,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  children: [
                    const Icon(
                      LucideIcons.info,
                      size: 20,
                      color: AppColors.textSecondary,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Please enter your official business location address manually. GPS permissions are not required.',
                        style: GoogleFonts.poppins(
                          fontSize: 12.5,
                          color: AppColors.textSecondary,
                          height: 1.35,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 22),

              // 1. Address Line 1
              _buildFieldLabel(
                'Address Line 1 (Building / Shop No. & Street) *',
              ),
              TextFormField(
                controller: _addressLine1Controller,
                textCapitalization: TextCapitalization.words,
                decoration: _inputDecoration(
                  'e.g. Shop #12, Ground Floor, Royal Complex',
                ),
                validator: trError((val) {
                  if (val == null || val.trim().isEmpty) {
                    return 'Please enter address line 1';
                  }
                  return null;
                }),
              ),

              const SizedBox(height: 18),

              // 2. Address Line 2
              _buildFieldLabel('Address Line 2 (Landmark / Floor - Optional)'),
              TextFormField(
                controller: _addressLine2Controller,
                textCapitalization: TextCapitalization.words,
                decoration: _inputDecoration('e.g. Near City Bus Stand'),
              ),

              const SizedBox(height: 18),

              // 3. Area / Locality
              _buildFieldLabel('Area / Locality *'),
              TextFormField(
                controller: _areaController,
                textCapitalization: TextCapitalization.words,
                decoration: _inputDecoration('e.g. Navrangpura, Satellite'),
                validator: trError((val) {
                  if (val == null || val.trim().isEmpty) {
                    return 'Please enter area or locality';
                  }
                  return null;
                }),
              ),

              const SizedBox(height: 18),

              // 4. City and State in 2 columns
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildFieldLabel('City *'),
                        TextFormField(
                          controller: _cityController,
                          textCapitalization: TextCapitalization.words,
                          decoration: _inputDecoration('e.g. Ahmedabad'),
                          validator: trError((val) {
                            if (val == null || val.trim().isEmpty) {
                              return 'Enter city';
                            }
                            return null;
                          }),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildFieldLabel('State *'),
                        TextFormField(
                          controller: _stateController,
                          textCapitalization: TextCapitalization.words,
                          decoration: _inputDecoration('e.g. Gujarat'),
                          validator: trError((val) {
                            if (val == null || val.trim().isEmpty) {
                              return 'Enter state';
                            }
                            return null;
                          }),
                        ),
                      ],
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 18),

              // 5. PIN Code
              _buildFieldLabel('PIN Code *'),
              TextFormField(
                controller: _pinCodeController,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(6),
                ],
                decoration: _inputDecoration('6-digit PIN code'),
                validator: trError((val) {
                  if (val == null || val.trim().isEmpty) {
                    return 'Please enter 6-digit PIN code';
                  }
                  if (val.trim().length != 6) {
                    return 'PIN code must be exactly 6 digits';
                  }
                  return null;
                }),
              ),

              const SizedBox(height: 24),

              Text(
                'Additional Business Details',
                style: GoogleFonts.poppins(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 12),

              // 6. Website (Optional)
              _buildFieldLabel('Business Website (Optional)'),
              TextFormField(
                controller: _websiteController,
                keyboardType: TextInputType.url,
                decoration: _inputDecoration(
                  'e.g. https://www.yourbusiness.com',
                ),
              ),

              const SizedBox(height: 18),

              // 7. Alternate Email (Optional)
              _buildFieldLabel('Alternate Contact Email (Optional)'),
              TextFormField(
                controller: _altEmailController,
                keyboardType: TextInputType.emailAddress,
                decoration: _inputDecoration('e.g. support@business.com'),
              ),

              if (_showsOpeningHours) ...[
                const SizedBox(height: 18),

                // 8. Opening Hours (Optional)
                _buildFieldLabel('Opening Hours / Timings (Optional)'),
                TextFormField(
                  controller: _openingHoursController,
                  decoration: _inputDecoration(
                    'e.g. Mon–Sat: 9:00 AM – 9:00 PM, Sun: 10:00 AM – 2:00 PM',
                  ),
                ),
              ],

              const SizedBox(height: 24),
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
            child: body,
          ),
        ),
      );
    }

    return body;
  }

  Widget _buildFieldLabel(String label) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        label,
        style: GoogleFonts.poppins(
          fontSize: 13,
          fontWeight: FontWeight.w700,
          color: AppColors.textPrimary,
        ),
      ),
    );
  }

  InputDecoration _inputDecoration(String hint) {
    return InputDecoration(
      hintText: hint,
      hintStyle: GoogleFonts.poppins(
        fontSize: 13,
        color: AppColors.textMuted,
        fontWeight: FontWeight.w500,
      ),
      filled: true,
      fillColor: AppColors.surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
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
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Colors.redAccent),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Colors.redAccent, width: 1.5),
      ),
    );
  }

  Widget _buildStepIndicator() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Container(
                width: 24,
                height: 24,
                decoration: const BoxDecoration(
                  color: AppColors.glow,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: Text(
                  '3',
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: AppColors.onPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                'Step 3 of 4',
                style: GoogleFonts.poppins(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
          Text(
            'Location & Details',
            style: GoogleFonts.poppins(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppColors.primary,
            ),
          ),
        ],
      ),
    );
  }
}
