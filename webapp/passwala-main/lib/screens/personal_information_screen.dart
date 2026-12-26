import 'package:passwala/theme/pass_theme.dart';
import 'package:passwala/constants/app_colors.dart';
import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import '../i18n/app_i18n.dart';
import 'package:passwala/theme/pass_fonts.dart';
import '../widgets/app_bottom_nav.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class PersonalInformationScreen extends StatefulWidget {
  final String? initialName;
  final String? initialEmail;
  final String? initialPhone;
  final String? initialDob;
  final String? initialGender;

  const PersonalInformationScreen({
    super.key,
    this.initialName,
    this.initialEmail,
    this.initialPhone,
    this.initialDob,
    this.initialGender,
  });

  @override
  State<PersonalInformationScreen> createState() =>
      _PersonalInformationScreenState();
}

class _PersonalInformationScreenState extends State<PersonalInformationScreen> {
  final _formKey = GlobalKey<FormState>();

  bool _isEditing = false;
  bool _hasChanges = false;

  late TextEditingController _nameController;
  late TextEditingController _emailController;
  late TextEditingController _phoneController;
  late TextEditingController _dobController;
  String _selectedGender = 'Not Specified';

  final List<String> _genderOptions = [
    'Not Specified',
    'Male',
    'Female',
    'Other',
  ];

  // Backup copies for reverting on cancel
  late String _backupName;
  late String _backupEmail;
  late String _backupPhone;
  late String _backupDob;
  late String _backupGender;

  @override
  void initState() {
    super.initState();
    _backupName = widget.initialName ?? '';
    _backupEmail = widget.initialEmail ?? '';
    _backupPhone = widget.initialPhone ?? '';
    _backupDob = widget.initialDob ?? '';
    _backupGender = widget.initialGender ?? 'Not Specified';

    _nameController = TextEditingController(text: _backupName);
    _emailController = TextEditingController(text: _backupEmail);
    _phoneController = TextEditingController(text: _backupPhone);
    _dobController = TextEditingController(text: _backupDob);
    _selectedGender = _genderOptions.contains(_backupGender)
        ? _backupGender
        : 'Not Specified';

    _nameController.addListener(_onFieldChanged);
    _emailController.addListener(_onFieldChanged);
    _phoneController.addListener(_onFieldChanged);
    _dobController.addListener(_onFieldChanged);
  }

  void _onFieldChanged() {
    if (!_isEditing) return;
    final changed =
        _nameController.text != _backupName ||
        _emailController.text != _backupEmail ||
        _phoneController.text != _backupPhone ||
        _dobController.text != _backupDob ||
        _selectedGender != _backupGender;
    if (changed != _hasChanges) {
      setState(() {
        _hasChanges = changed;
      });
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _dobController.dispose();
    super.dispose();
  }

  Future<void> _selectDate() async {
    if (!_isEditing) return;
    final now = DateTime.now();
    final initialDate = DateTime(now.year - 20, now.month, now.day);
    final picked = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: DateTime(1920),
      lastDate: now,
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: AppColors.primary,
              onPrimary: AppColors.onAction,
              onSurface: AppColors.textPrimary,
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      final formatted =
          '${picked.day.toString().padLeft(2, '0')}/${picked.month.toString().padLeft(2, '0')}/${picked.year}';
      setState(() {
        _dobController.text = formatted;
        _onFieldChanged();
      });
    }
  }

  void _startEditing() {
    setState(() {
      _isEditing = true;
      _hasChanges = false;
    });
  }

  void _cancelEditing() {
    if (_hasChanges) {
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: Text(
            'Discard Changes?',
            style: GoogleFonts.poppins(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          content: Text(
            'You have unsaved edits. Are you sure you want to discard them?',
            style: GoogleFonts.poppins(
              fontSize: 13,
              color: AppColors.textSecondary,
              height: 1.4,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(
                'Keep Editing',
                style: GoogleFonts.poppins(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textSecondary,
                ),
              ),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(ctx);
                _revertChanges();
              },
              style: ElevatedButton.styleFrom(
                shadowColor: const Color(0x14000000),
                backgroundColor: AppColors.action,
                foregroundColor: AppColors.onAction,
                elevation: 4,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: Text(
                'Discard',
                style: GoogleFonts.poppins(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      );
    } else {
      setState(() {
        _isEditing = false;
      });
    }
  }

  void _revertChanges() {
    setState(() {
      _nameController.text = _backupName;
      _emailController.text = _backupEmail;
      _phoneController.text = _backupPhone;
      _dobController.text = _backupDob;
      _selectedGender = _backupGender;
      _isEditing = false;
      _hasChanges = false;
    });
  }

  void _saveChanges() {
    if (_formKey.currentState!.validate()) {
      setState(() {
        _backupName = _nameController.text.trim();
        _backupEmail = _emailController.text.trim();
        _backupPhone = _phoneController.text.trim();
        _backupDob = _dobController.text.trim();
        _backupGender = _selectedGender;
        _isEditing = false;
        _hasChanges = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Profile updated in frontend preview memory.',
            style: GoogleFonts.poppins(fontSize: 12.5),
          ),
          backgroundColor: AppColors.action,
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  Future<bool> _handleWillPop() async {
    if (_isEditing && _hasChanges) {
      final shouldDiscard = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: Text(
            'Unsaved Changes',
            style: GoogleFonts.poppins(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          content: Text(
            'You have unsaved profile changes. Do you want to discard them and leave?',
            style: GoogleFonts.poppins(
              fontSize: 13,
              color: AppColors.textSecondary,
              height: 1.4,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(
                'Stay',
                style: GoogleFonts.poppins(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textSecondary,
                ),
              ),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: ElevatedButton.styleFrom(
                shadowColor: const Color(0x14000000),
                backgroundColor: AppColors.action,
                foregroundColor: AppColors.onAction,
                elevation: 4,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: Text(
                'Discard & Leave',
                style: GoogleFonts.poppins(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      );
      return shouldDiscard ?? false;
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = MediaQuery.of(context).size.width > 600;

    Widget body = PopScope(
      canPop: !_isEditing || !_hasChanges,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        final shouldPop = await _handleWillPop();
        if (shouldPop && context.mounted) {
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        bottomNavigationBar: const AppBottomNav(current: AppTab.profile),
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          automaticallyImplyLeading: false,
          backgroundColor: Colors.transparent,
          elevation: 0,
          centerTitle: false,
          titleSpacing: 20,

          title: Text(
            'Personal Information',
            style: GoogleFonts.poppins(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          actions: [
            if (!_isEditing)
              TextButton.icon(
                onPressed: _startEditing,
                icon: const Icon(
                  LucideIcons.pencil,
                  size: 16,
                  color: AppColors.primary,
                ),
                label: Text(
                  'Edit',
                  style: GoogleFonts.poppins(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primary,
                  ),
                ),
              )
            else
              TextButton(
                onPressed: _cancelEditing,
                child: Text(
                  'Cancel',
                  style: GoogleFonts.poppins(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            const SizedBox(width: 8),
          ],
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(1),
            child: Container(color: AppColors.lightBg, height: 1),
          ),
        ),
        body: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: 20.0,
              vertical: 20.0,
            ),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Notice Banner
                  Container(
                    width: double.infinity,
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
                          LucideIcons.info,
                          color: AppColors.primary,
                          size: 20,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Profile changes are currently preview-only and are not saved to an account.',
                            style: GoogleFonts.poppins(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w500,
                              height: 1.4,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 24),

                  // Avatar Placeholder Section
                  Center(
                    child: Stack(
                      children: [
                        Container(
                          width: 84,
                          height: 84,
                          decoration: BoxDecoration(
                            color: AppColors.lightOrange,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: const PassColor(0xFFCDEBEC, 0xFF385152),
                              width: 2,
                            ),
                          ),
                          child: const Icon(
                            LucideIcons.user,
                            size: 44,
                            color: AppColors.primary,
                          ),
                        ),
                        if (_isEditing)
                          Positioned(
                            bottom: 0,
                            right: 0,
                            child: InkWell(
                              onTap: () {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      'Avatar upload will be available after cloud storage integration.',
                                      style: GoogleFonts.poppins(
                                        fontSize: 12.5,
                                      ),
                                    ),
                                    backgroundColor: AppColors.action,
                                  ),
                                );
                              },
                              child: Container(
                                padding: const EdgeInsets.all(6),
                                decoration: const BoxDecoration(
                                  color: AppColors.glow,
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  LucideIcons.camera,
                                  color: AppColors.onPrimary,
                                  size: 14,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 24),

                  // Full Name
                  _buildLabel('Full Name'),
                  TextFormField(
                    controller: _nameController,
                    enabled: _isEditing,
                    decoration: _inputDecoration(
                      hint: 'Enter your full name',
                      icon: LucideIcons.idCard,
                      isEditing: _isEditing,
                    ),
                    validator: trError((val) {
                      if (_isEditing && (val == null || val.trim().isEmpty)) {
                        return 'Full name cannot be empty';
                      }
                      return null;
                    }),
                  ),

                  const SizedBox(height: 16),

                  // Email Address
                  _buildLabel('Email Address'),
                  TextFormField(
                    controller: _emailController,
                    enabled: _isEditing,
                    keyboardType: TextInputType.emailAddress,
                    decoration: _inputDecoration(
                      hint: 'name@example.com',
                      icon: LucideIcons.mail,
                      isEditing: _isEditing,
                    ),
                    validator: trError((val) {
                      if (_isEditing && val != null && val.trim().isNotEmpty) {
                        if (!val.contains('@') || !val.contains('.')) {
                          return 'Please enter a valid email address';
                        }
                      }
                      return null;
                    }),
                  ),

                  const SizedBox(height: 16),

                  // Mobile Number
                  _buildLabel('Mobile Number'),
                  TextFormField(
                    controller: _phoneController,
                    enabled: _isEditing,
                    keyboardType: TextInputType.phone,
                    decoration: _inputDecoration(
                      hint: '10-digit mobile number',
                      icon: LucideIcons.phone,
                      isEditing: _isEditing,
                    ),
                    validator: trError((val) {
                      if (_isEditing && (val == null || val.trim().isEmpty)) {
                        return 'Mobile number is required for account authentication';
                      }
                      return null;
                    }),
                  ),

                  const SizedBox(height: 16),

                  // Date of Birth
                  _buildLabel('Date of Birth'),
                  InkWell(
                    onTap: _isEditing ? _selectDate : null,
                    borderRadius: BorderRadius.circular(14),
                    child: IgnorePointer(
                      ignoring: true,
                      child: TextFormField(
                        controller: _dobController,
                        enabled: _isEditing,
                        decoration: _inputDecoration(
                          hint: 'DD/MM/YYYY',
                          icon: LucideIcons.calendar,
                          isEditing: _isEditing,
                          suffixIcon: LucideIcons.chevronDown,
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 16),

                  // Gender
                  _buildLabel('Gender'),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      color: _isEditing
                          ? AppColors.surface
                          : AppColors.lightBg,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: _isEditing
                            ? AppColors.border
                            : AppColors.border,
                      ),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: _selectedGender,
                        isExpanded: true,
                        icon: const Icon(
                          LucideIcons.chevronDown,
                          color: AppColors.textSecondary,
                        ),
                        items: _genderOptions.map((g) {
                          return DropdownMenuItem<String>(
                            value: g,
                            child: Text(
                              g,
                              style: GoogleFonts.poppins(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w500,
                                color: _isEditing
                                    ? AppColors.textPrimary
                                    : AppColors.textSecondary,
                              ),
                            ),
                          );
                        }).toList(),
                        onChanged: _isEditing
                            ? (val) {
                                if (val != null) {
                                  setState(() {
                                    _selectedGender = val;
                                    _onFieldChanged();
                                  });
                                }
                              }
                            : null,
                      ),
                    ),
                  ),

                  const SizedBox(height: 32),

                  // Save Changes Button (Visible when editing)
                  if (_isEditing)
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton(
                        onPressed: _saveChanges,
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
                          'Save Changes',
                          style: GoogleFonts.poppins(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),

                  const SizedBox(height: 24),
                ],
              ),
            ),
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

  Widget _buildLabel(String label) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6.0),
      child: Text(
        label,
        style: GoogleFonts.poppins(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: AppColors.textPrimary,
        ),
      ),
    );
  }

  InputDecoration _inputDecoration({
    required String hint,
    required IconData icon,
    required bool isEditing,
    IconData? suffixIcon,
  }) {
    return InputDecoration(
      hintText: hint,
      hintStyle: GoogleFonts.poppins(
        color: AppColors.textMuted,
        fontSize: 13.5,
      ),
      filled: true,
      fillColor: isEditing ? AppColors.surface : AppColors.lightBg,
      prefixIcon: Icon(icon, color: AppColors.textSecondary, size: 18),
      suffixIcon: suffixIcon != null
          ? Icon(suffixIcon, color: AppColors.textSecondary, size: 20)
          : null,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(
          color: isEditing ? AppColors.border : AppColors.border,
        ),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
      ),
      disabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.border),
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
}
