import 'package:passwala/theme/pass_theme.dart';
import 'package:passwala/constants/app_colors.dart';
import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import '../i18n/app_i18n.dart';
import 'package:flutter/services.dart';
import 'package:passwala/theme/pass_fonts.dart';
import '../widgets/app_bottom_nav.dart';
import '../models/partner_application_model.dart';
import 'partner_location_details_screen.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Passwala – Screen 77: Business Information
///
/// Features:
/// 1. Header: "Business Information" with back navigation
/// 2. Step indicator (Step 2 of 4)
/// 3. Displays selected partner type
/// 4. Form fields:
///    - Business / Brand Name
///    - Owner / Contact Person Name
///    - Business Description (with character limit)
///    - Business Category (tailored to selected type)
///    - Business Email
///    - Contact Mobile (+91 prefix)
/// 5. Frontend form validation
/// 6. Preserves data and navigates to Screen 78
/// 7. Responsive desktop container wrapper
class PartnerBusinessInformationScreen extends StatefulWidget {
  final PartnerApplicationModel application;

  const PartnerBusinessInformationScreen({
    super.key,
    required this.application,
  });

  @override
  State<PartnerBusinessInformationScreen> createState() =>
      _PartnerBusinessInformationScreenState();
}

class _PartnerBusinessInformationScreenState
    extends State<PartnerBusinessInformationScreen> {
  final _formKey = GlobalKey<FormState>();

  late TextEditingController _businessNameController;
  late TextEditingController _ownerNameController;
  late TextEditingController _descriptionController;
  late TextEditingController _emailController;
  late TextEditingController _phoneController;

  String? _selectedCategory;
  static const int _maxDescriptionLength = 500;

  @override
  void initState() {
    super.initState();
    _businessNameController = TextEditingController(
      text: widget.application.businessName,
    );
    _ownerNameController = TextEditingController(
      text: widget.application.ownerName,
    );
    _descriptionController = TextEditingController(
      text: widget.application.businessDescription,
    );
    _emailController = TextEditingController(
      text: widget.application.businessEmail,
    );
    _phoneController = TextEditingController(
      text: widget.application.contactMobile,
    );
    // The partner type may have been changed since: keep the category only if
    // the new type has it (the dropdown crashes on an unknown value).
    final saved = widget.application.businessCategory;
    _selectedCategory = _categoriesForType.contains(saved) ? saved : null;
  }

  @override
  void dispose() {
    _businessNameController.dispose();
    _ownerNameController.dispose();
    _descriptionController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  List<String> get _categoriesForType {
    switch (widget.application.partnerType) {
      case 'Shop / Retail Business':
        return [
          'Grocery & Essentials',
          'Supermarket & Mart',
          'Fruits & Vegetables',
          'Pharmacy & Health',
          'Clothing & Apparel',
          'Electronics & Accessories',
          'Hardware & Electricals',
          'Bakery & Confectionery',
          'Stationery & Books',
          'Other Retail',
        ];
      case 'Home / Local Service Provider':
        return [
          'Plumbing & Sanitation',
          'Electrician & Wiring',
          'AC & Appliance Repair',
          'Carpentry & Furniture',
          'Home Cleaning & Sanitization',
          'Painting & Waterproofing',
          'Salon & Grooming (Home Service)',
          'Pest Control',
          'Other Services',
        ];
      case 'Event Organizer':
        return [
          'Live Music & Concerts',
          'Food & Culinary Festivals',
          'Sports Leagues & Tournaments',
          'Workshops & Masterclasses',
          'Art, Theatre & Cultural',
          'Standup Comedy & Open Mics',
          'Conferences & Seminars',
          'Kids & Family Carnivals',
          'Other Events',
        ];
      default:
        return [
          'General Business',
          'Local Store',
          'Professional Services',
          'Event Curator',
        ];
    }
  }

  void _onContinue() {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    final updated = widget.application.copyWith(
      businessName: _businessNameController.text.trim(),
      ownerName: _ownerNameController.text.trim(),
      businessDescription: _descriptionController.text.trim(),
      businessCategory: _selectedCategory ?? '',
      businessEmail: _emailController.text.trim(),
      contactMobile: _phoneController.text.trim(),
    );

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PartnerLocationDetailsScreen(application: updated),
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
          'Business Information',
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
                        'Continue to Location',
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

              // Selected Partner Type Badge
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: AppColors.lightOrange,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const PassColor(0xFFCDEBEC, 0xFF385152)),
                ),
                child: Row(
                  children: [
                    const Icon(
                      LucideIcons.badgeCheck,
                      size: 18,
                      color: AppColors.primary,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'PARTNER CATEGORY',
                            style: GoogleFonts.poppins(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: AppColors.primary,
                            ),
                          ),
                          Text(
                            widget.application.partnerType.isNotEmpty
                                ? widget.application.partnerType
                                : 'Partner Application',
                            style: GoogleFonts.poppins(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 22),

              // 1. Business / Brand Name
              _buildFieldLabel('Business / Brand Name *'),
              TextFormField(
                controller: _businessNameController,
                textCapitalization: TextCapitalization.words,
                decoration: _inputDecoration(
                  'e.g. Metro Supermarket, Sharma Electronics',
                ),
                validator: trError((val) {
                  if (val == null || val.trim().isEmpty) {
                    return 'Please enter your business or brand name';
                  }
                  if (val.trim().length < 2) {
                    return 'Business name must be at least 2 characters';
                  }
                  return null;
                }),
              ),

              const SizedBox(height: 18),

              // 2. Owner / Contact Person Name
              _buildFieldLabel('Owner / Contact Person Name *'),
              TextFormField(
                controller: _ownerNameController,
                textCapitalization: TextCapitalization.words,
                decoration: _inputDecoration('e.g. Ramesh Sharma'),
                validator: trError((val) {
                  if (val == null || val.trim().isEmpty) {
                    return 'Please enter the contact person name';
                  }
                  return null;
                }),
              ),

              const SizedBox(height: 18),

              // 3. Business Category Dropdown
              _buildFieldLabel('Business Category *'),
              DropdownButtonFormField<String>(
                initialValue: _selectedCategory,
                decoration: _inputDecoration('Select category'),
                items: _categoriesForType.map((cat) {
                  return DropdownMenuItem(
                    value: cat,
                    child: Text(
                      cat,
                      style: GoogleFonts.poppins(fontSize: 13.5),
                    ),
                  );
                }).toList(),
                onChanged: (val) {
                  setState(() {
                    _selectedCategory = val;
                  });
                },
                validator: trError((val) {
                  if (val == null || val.isEmpty) {
                    return 'Please select a business category';
                  }
                  return null;
                }),
              ),

              const SizedBox(height: 18),

              // 4. Business Email
              _buildFieldLabel('Business Email *'),
              TextFormField(
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                decoration: _inputDecoration('e.g. contact@business.com'),
                validator: trError((val) {
                  if (val == null || val.trim().isEmpty) {
                    return 'Please enter your business email';
                  }
                  final emailRegex = RegExp(r'^[^@]+@[^@]+\.[^@]+');
                  if (!emailRegex.hasMatch(val.trim())) {
                    return 'Please enter a valid email address';
                  }
                  return null;
                }),
              ),

              const SizedBox(height: 18),

              // 5. Contact Mobile Number
              _buildFieldLabel('Contact Mobile Number *'),
              TextFormField(
                controller: _phoneController,
                keyboardType: TextInputType.phone,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(10),
                ],
                decoration: _inputDecoration('10-digit mobile number').copyWith(
                  prefixIcon: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 14,
                    ),
                    child: Text(
                      '+91',
                      style: GoogleFonts.poppins(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                ),
                validator: trError((val) {
                  if (val == null || val.trim().isEmpty) {
                    return 'Please enter your contact mobile number';
                  }
                  if (val.trim().length != 10) {
                    return 'Please enter a valid 10-digit mobile number';
                  }
                  return null;
                }),
              ),

              const SizedBox(height: 18),

              // 6. Business Description
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _buildFieldLabel('Business Description *'),
                  ValueListenableBuilder<TextEditingValue>(
                    valueListenable: _descriptionController,
                    builder: (context, value, _) {
                      return Text(
                        '${value.text.length}/$_maxDescriptionLength',
                        style: GoogleFonts.poppins(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: value.text.length > _maxDescriptionLength
                              ? Colors.redAccent
                              : AppColors.textSecondary,
                        ),
                      );
                    },
                  ),
                ],
              ),
              TextFormField(
                controller: _descriptionController,
                maxLines: 4,
                maxLength: _maxDescriptionLength,
                buildCounter:
                    (
                      _, {
                      required currentLength,
                      required isFocused,
                      maxLength,
                    }) => null,
                decoration: _inputDecoration(
                  'Describe your products, specialty, experience, and what makes your business unique...',
                ),
                validator: trError((val) {
                  if (val == null || val.trim().isEmpty) {
                    return 'Please enter a brief description of your business';
                  }
                  if (val.trim().length < 20) {
                    return 'Description must be at least 20 characters';
                  }
                  return null;
                }),
              ),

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
                  '2',
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: AppColors.onPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                'Step 2 of 4',
                style: GoogleFonts.poppins(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
          Text(
            'Business Details',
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
