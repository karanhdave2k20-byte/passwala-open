import 'package:passwala/theme/pass_theme.dart';
import 'package:passwala/constants/app_colors.dart';
import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import '../i18n/app_i18n.dart';
import 'package:passwala/theme/pass_fonts.dart';
import '../widgets/app_bottom_nav.dart';
import '../models/partner_application_model.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Passwala – Screen 84: Partner Business Profile & Timings
///
/// Features:
/// 1. Reuses data from PartnerApplicationModel
/// 2. Editable preview fields (Name, Description, Email, Mobile, Address, Website)
/// 3. Monday–Sunday operating hours with open/close time and closed toggle
/// 4. Store banner placeholder container
/// 5. Delivery options preview for shop partners
/// 6. Save Preview action returning updated PartnerApplicationModel
/// 7. Responsive desktop container wrapper
class PartnerStoreProfileScreen extends StatefulWidget {
  final PartnerApplicationModel? application;

  const PartnerStoreProfileScreen({super.key, this.application});

  @override
  State<PartnerStoreProfileScreen> createState() =>
      _PartnerStoreProfileScreenState();
}

class _PartnerStoreProfileScreenState extends State<PartnerStoreProfileScreen> {
  final _formKey = GlobalKey<FormState>();

  late TextEditingController _nameController;
  late TextEditingController _descController;
  late TextEditingController _emailController;
  late TextEditingController _phoneController;
  late TextEditingController _addressLine1Controller;
  late TextEditingController _areaController;
  late TextEditingController _cityController;
  late TextEditingController _stateController;
  late TextEditingController _pinController;
  late TextEditingController _websiteController;

  bool get _isShop =>
      (widget.application?.partnerType ?? 'Shop / Retail Business') ==
      'Shop / Retail Business';

  // Delivery options for shops
  bool _offersDelivery = true;
  double _deliveryRadiusKm = 5.0;

  // 7 Days Schedule
  final List<Map<String, dynamic>> _schedule = [
    {
      'day': 'Monday',
      'isOpen': true,
      'openTime': '09:00 AM',
      'closeTime': '09:00 PM',
    },
    {
      'day': 'Tuesday',
      'isOpen': true,
      'openTime': '09:00 AM',
      'closeTime': '09:00 PM',
    },
    {
      'day': 'Wednesday',
      'isOpen': true,
      'openTime': '09:00 AM',
      'closeTime': '09:00 PM',
    },
    {
      'day': 'Thursday',
      'isOpen': true,
      'openTime': '09:00 AM',
      'closeTime': '09:00 PM',
    },
    {
      'day': 'Friday',
      'isOpen': true,
      'openTime': '09:00 AM',
      'closeTime': '09:00 PM',
    },
    {
      'day': 'Saturday',
      'isOpen': true,
      'openTime': '09:00 AM',
      'closeTime': '09:00 PM',
    },
    {
      'day': 'Sunday',
      'isOpen': false,
      'openTime': '10:00 AM',
      'closeTime': '02:00 PM',
    },
  ];

  @override
  void initState() {
    super.initState();
    final app = widget.application ?? const PartnerApplicationModel();
    _nameController = TextEditingController(text: app.businessName);
    _descController = TextEditingController(text: app.businessDescription);
    _emailController = TextEditingController(text: app.businessEmail);
    _phoneController = TextEditingController(text: app.contactMobile);
    _addressLine1Controller = TextEditingController(text: app.addressLine1);
    _areaController = TextEditingController(text: app.areaLocality);
    _cityController = TextEditingController(text: app.city);
    _stateController = TextEditingController(text: app.state);
    _pinController = TextEditingController(text: app.pinCode);
    _websiteController = TextEditingController(text: app.website ?? '');
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _addressLine1Controller.dispose();
    _areaController.dispose();
    _cityController.dispose();
    _stateController.dispose();
    _pinController.dispose();
    _websiteController.dispose();
    super.dispose();
  }

  Future<void> _pickTime(int dayIndex, bool isOpenTime) async {
    final currentStr = isOpenTime
        ? _schedule[dayIndex]['openTime'] as String
        : _schedule[dayIndex]['closeTime'] as String;

    TimeOfDay initial = const TimeOfDay(hour: 9, minute: 0);
    try {
      final parts = currentStr.split(' ');
      final hm = parts[0].split(':');
      int h = int.parse(hm[0]);
      final int m = int.parse(hm[1]);
      if (parts.length > 1 && parts[1].toUpperCase() == 'PM' && h < 12) h += 12;
      if (parts.length > 1 && parts[1].toUpperCase() == 'AM' && h == 12) h = 0;
      initial = TimeOfDay(hour: h, minute: m);
    } catch (_) {}

    final picked = await showTimePicker(context: context, initialTime: initial);

    if (picked != null && mounted) {
      final formatted = picked.format(context);
      setState(() {
        if (isOpenTime) {
          _schedule[dayIndex]['openTime'] = formatted;
        } else {
          _schedule[dayIndex]['closeTime'] = formatted;
        }
      });
    }
  }

  void _saveProfile() {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    final baseApp = widget.application ?? const PartnerApplicationModel();
    final updated = baseApp.copyWith(
      businessName: _nameController.text.trim(),
      businessDescription: _descController.text.trim(),
      businessEmail: _emailController.text.trim(),
      contactMobile: _phoneController.text.trim(),
      addressLine1: _addressLine1Controller.text.trim(),
      areaLocality: _areaController.text.trim(),
      city: _cityController.text.trim(),
      state: _stateController.text.trim(),
      pinCode: _pinController.text.trim(),
      website: _websiteController.text.trim().isNotEmpty
          ? _websiteController.text.trim()
          : null,
    );

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Profile preview updated in session memory.',
          style: GoogleFonts.poppins(fontSize: 13),
        ),
        backgroundColor: AppColors.action,
        duration: const Duration(seconds: 2),
      ),
    );

    Navigator.pop(context, updated);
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
          'Business Profile & Timings',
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
                height: 50,
                child: ElevatedButton(
                  onPressed: _saveProfile,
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
                    'Save Profile Preview',
                    style: GoogleFonts.poppins(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                    ),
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
              // Store Banner Placeholder
              Container(
                height: 130,
                width: double.infinity,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [PassColor(0xFFD3F4F4, 0xFF203636), PassColor(0xFFFBE6D6, 0xFF3A291C)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.15),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          LucideIcons.store,
                          color: AppColors.textPrimary,
                          size: 28,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Store Cover Banner Preview',
                        style: GoogleFonts.poppins(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      Text(
                        'Upload real storefront imagery upon live activation',
                        style: GoogleFonts.poppins(
                          fontSize: 11,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 24),

              // Section 1: Business Details
              _buildSectionTitle('General Information'),
              const SizedBox(height: 12),

              _buildFieldLabel('Business / Store Name *'),
              TextFormField(
                controller: _nameController,
                decoration: _inputDecoration('e.g. Metro Supermarket'),
                validator: trError((val) => val == null || val.trim().isEmpty
                    ? 'Please enter name'
                    : null),
              ),

              const SizedBox(height: 14),

              _buildFieldLabel('Business Description *'),
              TextFormField(
                controller: _descController,
                maxLines: 3,
                decoration: _inputDecoration(
                  'Describe your store, products, or service offerings...',
                ),
                validator: trError((val) => val == null || val.trim().isEmpty
                    ? 'Please enter description'
                    : null),
              ),

              const SizedBox(height: 14),

              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildFieldLabel('Contact Mobile *'),
                        TextFormField(
                          controller: _phoneController,
                          keyboardType: TextInputType.phone,
                          decoration: _inputDecoration('10-digit number'),
                          validator: trError((val) => val == null || val.trim().isEmpty
                              ? 'Required'
                              : null),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildFieldLabel('Business Email *'),
                        TextFormField(
                          controller: _emailController,
                          keyboardType: TextInputType.emailAddress,
                          decoration: _inputDecoration('email@domain.com'),
                          validator: trError((val) => val == null || val.trim().isEmpty
                              ? 'Required'
                              : null),
                        ),
                      ],
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 14),

              _buildFieldLabel('Website (Optional)'),
              TextFormField(
                controller: _websiteController,
                decoration: _inputDecoration('https://www.yourstore.com'),
              ),

              const SizedBox(height: 24),

              // Section 2: Address
              _buildSectionTitle('Store Location Address'),
              const SizedBox(height: 12),

              _buildFieldLabel('Address Line 1 *'),
              TextFormField(
                controller: _addressLine1Controller,
                decoration: _inputDecoration('Building / Shop No. & Street'),
                validator: trError((val) =>
                    val == null || val.trim().isEmpty ? 'Required' : null),
              ),

              const SizedBox(height: 14),

              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _areaController,
                      decoration: _inputDecoration('Area / Locality'),
                      validator: trError((val) =>
                          val == null || val.trim().isEmpty ? 'Required' : null),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextFormField(
                      controller: _cityController,
                      decoration: _inputDecoration('City'),
                      validator: trError((val) =>
                          val == null || val.trim().isEmpty ? 'Required' : null),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 10),

              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _stateController,
                      decoration: _inputDecoration('State'),
                      validator: trError((val) =>
                          val == null || val.trim().isEmpty ? 'Required' : null),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextFormField(
                      controller: _pinController,
                      decoration: _inputDecoration('PIN Code'),
                      validator: trError((val) =>
                          val == null || val.trim().isEmpty ? 'Required' : null),
                    ),
                  ),
                ],
              ),

              // Section 3: Delivery Options (Shop Only)
              if (_isShop) ...[
                const SizedBox(height: 24),
                _buildSectionTitle('Delivery Options (Shop Preview)'),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Offer Local Home Delivery',
                                  style: GoogleFonts.poppins(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  'Deliver directly to nearby neighborhood customers',
                                  style: GoogleFonts.poppins(
                                    fontSize: 11.5,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Switch.adaptive(
                            value: _offersDelivery,
                            activeTrackColor: AppColors.glow,
                            onChanged: (val) =>
                                setState(() => _offersDelivery = val),
                          ),
                        ],
                      ),
                      if (_offersDelivery) ...[
                        const Divider(height: 24, color: AppColors.border),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Delivery Radius',
                              style: GoogleFonts.poppins(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              '${_deliveryRadiusKm.toStringAsFixed(0)} km',
                              style: GoogleFonts.poppins(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: AppColors.primary,
                              ),
                            ),
                          ],
                        ),
                        Slider(
                          value: _deliveryRadiusKm,
                          min: 1.0,
                          max: 20.0,
                          divisions: 19,
                          activeColor: AppColors.primary,
                          inactiveColor: AppColors.primaryLight,
                          onChanged: (val) =>
                              setState(() => _deliveryRadiusKm = val),
                        ),
                      ],
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 24),

              // Section 4: Operating Hours (Monday–Sunday)
              _buildSectionTitle('Operating Hours'),
              const SizedBox(height: 6),
              Text(
                'Set your daily opening and closing hours for customers.',
                style: GoogleFonts.poppins(
                  fontSize: 12.5,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 12),

              Container(
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.border),
                ),
                child: ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: _schedule.length,
                  separatorBuilder: (_, _) => const Divider(
                    height: 1,
                    indent: 16,
                    color: AppColors.border,
                  ),
                  itemBuilder: (context, i) {
                    final item = _schedule[i];
                    final isOpen = item['isOpen'] as bool;

                    return Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 80,
                            child: Text(
                              item['day'] as String,
                              style: GoogleFonts.poppins(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: isOpen
                                    ? AppColors.textPrimary
                                    : AppColors.textMuted,
                              ),
                            ),
                          ),
                          Expanded(
                            child: isOpen
                                ? Wrap(
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    children: [
                                      InkWell(
                                        onTap: () => _pickTime(i, true),
                                        borderRadius: BorderRadius.circular(8),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 4,
                                          ),
                                          decoration: BoxDecoration(
                                            color: AppColors.lightBg,
                                            borderRadius: BorderRadius.circular(
                                              8,
                                            ),
                                          ),
                                          child: Text(
                                            item['openTime'] as String,
                                            style: GoogleFonts.poppins(
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                      ),
                                      const Padding(
                                        padding: EdgeInsets.symmetric(
                                          horizontal: 4,
                                        ),
                                        child: Text('–'),
                                      ),
                                      InkWell(
                                        onTap: () => _pickTime(i, false),
                                        borderRadius: BorderRadius.circular(8),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 4,
                                          ),
                                          decoration: BoxDecoration(
                                            color: AppColors.lightBg,
                                            borderRadius: BorderRadius.circular(
                                              8,
                                            ),
                                          ),
                                          child: Text(
                                            item['closeTime'] as String,
                                            style: GoogleFonts.poppins(
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  )
                                : Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const PassColor(0xFFFDEAEA, 0xFF391B1B),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      'Closed',
                                      style: GoogleFonts.poppins(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: const PassColor(0xFFC2343C, 0xFFDF868B),
                                      ),
                                    ),
                                  ),
                          ),
                          // Toggle open/closed
                          Transform.scale(
                            scale: 0.8,
                            child: Switch.adaptive(
                              value: isOpen,
                              activeTrackColor: AppColors.glow,
                              onChanged: (val) {
                                setState(() {
                                  _schedule[i]['isOpen'] = val;
                                });
                              },
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),

              const SizedBox(height: 28),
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

  Widget _buildSectionTitle(String title) {
    return Text(
      title,
      style: GoogleFonts.poppins(
        fontSize: 15,
        fontWeight: FontWeight.w800,
        color: AppColors.textPrimary,
      ),
    );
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
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
      ),
    );
  }
}
