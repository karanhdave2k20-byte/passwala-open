import 'package:passwala/constants/app_colors.dart';
import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import '../widgets/pass_toon.dart';
import '../i18n/app_i18n.dart';
import 'package:passwala/theme/pass_fonts.dart';
import '../models/saved_address_model.dart';
import '../services/api_service.dart';
import 'add_edit_address_screen.dart';
import '../widgets/app_bottom_nav.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
export '../models/saved_address_model.dart';

class SavedAddressesScreen extends StatefulWidget {
  final List<AddressItem>? initialAddresses;

  const SavedAddressesScreen({super.key, this.initialAddresses});

  @override
  State<SavedAddressesScreen> createState() => _SavedAddressesScreenState();
}

class _SavedAddressesScreenState extends State<SavedAddressesScreen> {
  // Empty by default: strictly no fabricated addresses
  late List<AddressItem> _addresses;
  String _selectedCategoryFilter = 'All';

  @override
  void initState() {
    super.initState();
    _addresses = List.from(widget.initialAddresses ?? []);
    if (widget.initialAddresses == null) _loadFromServer();
  }

  bool _online = false; // true when addresses are saved on the server

  bool _loading = false;

  Future<void> _loadFromServer() async {
    final api = ApiService();
    if (!await api.hasServerSession()) return;
    if (mounted && _addresses.isEmpty) setState(() => _loading = true);
    final r = await api.getAddresses();
    if (!mounted) return;
    setState(() => _loading = false);
    if (!r.ok) {
      _showError(r.error);
      return;
    }
    setState(() {
      _online = true;
      _addresses = (r.data['addresses'] as List? ?? [])
          .map((a) => AddressItem.fromServer(Map<String, dynamic>.from(a)))
          .toList();
    });
  }

  void _showError(String? message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: const Color(0xFFC94F55),
        behavior: SnackBarBehavior.floating,
        content: Text(
          message ?? 'Something went wrong.',
          style: GoogleFonts.poppins(fontSize: 12.5, color: AppColors.onAction),
        ),
      ),
    );
  }

  Future<void> _setDefaultAddress(String id) async {
    if (_online || await ApiService().hasServerSession()) {
      final r = await ApiService().updateAddress(id, {'isDefault': true});
      if (!mounted) return;
      if (!r.ok) return _showError(r.error);
    }
    if (!mounted) return;
    setState(() {
      _addresses = _addresses.map((addr) {
        return addr.copyWith(isDefault: addr.id == id);
      }).toList();
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Default delivery address updated.',
          style: GoogleFonts.poppins(fontSize: 12.5),
        ),
        backgroundColor: AppColors.action,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _deleteAddress(String id) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          'Delete Address?',
          style: GoogleFonts.poppins(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
        ),
        content: Text(
          'Are you sure you want to remove this address from your session?',
          style: GoogleFonts.poppins(
            fontSize: 13,
            color: AppColors.textSecondary,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              'Cancel',
              style: GoogleFonts.poppins(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.textSecondary,
              ),
            ),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(ctx);
              if (_online || await ApiService().hasServerSession()) {
                final r = await ApiService().deleteAddress(id);
                if (!mounted) return;
                if (!r.ok) return _showError(r.error);
                await _loadFromServer();
                if (!mounted) return;
              } else {
                if (!mounted) return;
                setState(() {
                  _addresses.removeWhere((a) => a.id == id);
                });
              }
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    'Address deleted.',
                    style: GoogleFonts.poppins(fontSize: 12.5),
                  ),
                  backgroundColor: AppColors.action,
                ),
              );
            },
            style: ElevatedButton.styleFrom(
              shadowColor: const Color(0x14000000),
              backgroundColor: Colors.redAccent,
              foregroundColor: AppColors.textPrimary,
              elevation: 4,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: Text(
              'Delete',
              style: GoogleFonts.poppins(
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _showAddressFormModal({AddressItem? existingAddress}) async {
    final result = await Navigator.push<AddressItem>(
      context,
      MaterialPageRoute(
        builder: (_) => AddEditAddressScreen(existingAddress: existingAddress),
      ),
    );

    // Logged in: the form already saved it on the server. Show it at once,
    // then reload so the default flag on the other addresses is right too.
    if (result != null && mounted && await ApiService().hasServerSession()) {
      if (!mounted) return;
      setState(() {
        _online = true;
        final idx = _addresses.indexWhere((a) => a.id == result.id);
        if (result.isDefault) {
          _addresses = _addresses
              .map((a) => a.copyWith(isDefault: false))
              .toList();
        }
        if (idx != -1) {
          _addresses[idx] = result;
        } else {
          _addresses.insert(0, result);
        }
      });
      await _loadFromServer();
      return;
    }

    if (result != null && mounted) {
      setState(() {
        if (existingAddress != null) {
          final idx = _addresses.indexWhere((a) => a.id == existingAddress.id);
          if (idx != -1) {
            _addresses[idx] = result;
          }
        } else {
          if (_addresses.isEmpty) {
            _addresses.add(result.copyWith(isDefault: true));
          } else {
            if (result.isDefault) {
              _addresses = _addresses
                  .map((a) => a.copyWith(isDefault: false))
                  .toList();
            }
            _addresses.add(result);
          }
        }
      });
    }
  }

  List<AddressItem> get _filteredAddresses {
    if (_selectedCategoryFilter == 'All') return _addresses;
    return _addresses
        .where((a) => a.category == _selectedCategoryFilter)
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = MediaQuery.of(context).size.width > 600;

    Widget body = Scaffold(
      bottomNavigationBar: const AppBottomNav(current: AppTab.profile),
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        titleSpacing: 20,

        title: Text(
          'Saved Addresses',
          style: GoogleFonts.poppins(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(color: AppColors.lightBg, height: 1),
        ),
      ),
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 20.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Category Filter Row
              Row(
                children: ['All', 'Home', 'Work', 'Other'].map((cat) {
                  final isSelected = _selectedCategoryFilter == cat;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8.0),
                    child: FilterChip(
                      selected: isSelected,
                      label: Text(cat),
                      labelStyle: GoogleFonts.poppins(
                        fontSize: 12.5,
                        fontWeight: isSelected
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: isSelected
                            ? AppColors.onPrimary
                            : AppColors.textPrimary,
                      ),
                      backgroundColor: AppColors.surface,
                      selectedColor: AppColors.glow,
                      side: BorderSide(
                        color: isSelected
                            ? AppColors.primary
                            : AppColors.border,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      onSelected: (selected) {
                        setState(() {
                          _selectedCategoryFilter = cat;
                        });
                      },
                    ),
                  );
                }).toList(),
              ),

              const SizedBox(height: 16),

              // Add New Address Button
              SizedBox(
                width: double.infinity,
                height: 48,
                child: OutlinedButton.icon(
                  onPressed: () => _showAddressFormModal(),
                  icon: const Icon(
                    Icons.add_location_alt_outlined,
                    size: 18,
                    color: AppColors.primary,
                  ),
                  label: Text(
                    'Add New Address',
                    style: GoogleFonts.poppins(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primary,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: AppColors.primary),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 20),

              // Address List or Empty State
              if (_loading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 40),
                  child: Center(
                    child: CircularProgressIndicator(color: AppColors.primary),
                  ),
                )
              else if (_filteredAddresses.isEmpty)
                _buildEmptyState()
              else
                Column(
                  children: _filteredAddresses
                      .map((addr) => _buildAddressCard(addr))
                      .toList(),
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

  Widget _buildEmptyState() {
    final hasAny = _addresses.isNotEmpty;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(32),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          const PassToon(Toon.pinu, size: 124),
          const SizedBox(height: 16),
          Text(
            hasAny ? 'No Addresses In This Category' : 'No Saved Addresses',
            style: GoogleFonts.poppins(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            hasAny
                ? 'Choose "All" to see your other addresses.'
                : 'You have not added any delivery addresses yet. Tap "Add New Address" above.',
            textAlign: TextAlign.center,
            style: GoogleFonts.poppins(
              fontSize: 12.5,
              height: 1.4,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAddressCard(AddressItem addr) {
    IconData categoryIcon = LucideIcons.mapPin;
    if (addr.category == 'Home') categoryIcon = LucideIcons.house;
    if (addr.category == 'Work') categoryIcon = Icons.work_outline_rounded;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: addr.isDefault
              ? AppColors.primary
              : AppColors.border,
          width: addr.isDefault ? 1.5 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.lightOrange,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  categoryIcon,
                  size: 18,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(width: 10),
              Text(
                addr.label.isNotEmpty ? addr.label : addr.category,
                style: GoogleFonts.poppins(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(width: 8),
              if (addr.isDefault)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.glow,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    'Default',
                    style: GoogleFonts.poppins(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.onPrimary,
                    ),
                  ),
                ),
              const Spacer(),
              PopupMenuButton<String>(
                icon: const Icon(
                  LucideIcons.ellipsisVertical,
                  size: 20,
                  color: AppColors.textSecondary,
                ),
                onSelected: (val) {
                  if (val == 'edit') {
                    _showAddressFormModal(existingAddress: addr);
                  } else if (val == 'default') {
                    _setDefaultAddress(addr.id);
                  } else if (val == 'delete') {
                    _deleteAddress(addr.id);
                  }
                },
                itemBuilder: (context) => [
                  if (!addr.isDefault)
                    PopupMenuItem(
                      value: 'default',
                      child: Row(
                        children: [
                          const Icon(
                            Icons.check_circle_outline_rounded,
                            size: 18,
                            color: AppColors.primary,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Set as Default',
                            style: GoogleFonts.poppins(fontSize: 13),
                          ),
                        ],
                      ),
                    ),
                  PopupMenuItem(
                    value: 'edit',
                    child: Row(
                      children: [
                        const Icon(
                          LucideIcons.pencil,
                          size: 18,
                          color: AppColors.textSecondary,
                        ),
                        const SizedBox(width: 8),
                        Text('Edit', style: GoogleFonts.poppins(fontSize: 13)),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    value: 'delete',
                    child: Row(
                      children: [
                        const Icon(
                          LucideIcons.trash2,
                          size: 18,
                          color: Colors.redAccent,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Delete',
                          style: GoogleFonts.poppins(
                            fontSize: 13,
                            color: Colors.redAccent,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            addr.fullAddress,
            style: GoogleFonts.poppins(
              fontSize: 13,
              color: AppColors.textPrimary,
              height: 1.4,
            ),
          ),
          if (addr.landmark.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              'Landmark: ${addr.landmark}',
              style: GoogleFonts.poppins(
                fontSize: 12,
                color: AppColors.textSecondary,
              ),
            ),
          ],
          const SizedBox(height: 4),
          Text(
            '${addr.city}, ${addr.state} - ${addr.postalCode}',
            style: GoogleFonts.poppins(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _AddressFormSheet extends StatefulWidget {
  final AddressItem? existingAddress;
  final ValueChanged<AddressItem> onSave;

  const _AddressFormSheet({required this.onSave}) : existingAddress = null;

  @override
  State<_AddressFormSheet> createState() => _AddressFormSheetState();
}

class _AddressFormSheetState extends State<_AddressFormSheet> {
  final _formKey = GlobalKey<FormState>();

  late TextEditingController _labelController;
  late TextEditingController _addressController;
  late TextEditingController _landmarkController;
  late TextEditingController _cityController;
  late TextEditingController _stateController;
  late TextEditingController _pincodeController;

  String _category = 'Home';

  @override
  void initState() {
    super.initState();
    final a = widget.existingAddress;
    _category = a?.category ?? 'Home';
    _labelController = TextEditingController(text: a?.label ?? '');
    _addressController = TextEditingController(text: a?.fullAddress ?? '');
    _landmarkController = TextEditingController(text: a?.landmark ?? '');
    _cityController = TextEditingController(text: a?.city ?? '');
    _stateController = TextEditingController(text: a?.state ?? '');
    _pincodeController = TextEditingController(text: a?.postalCode ?? '');
  }

  @override
  void dispose() {
    _labelController.dispose();
    _addressController.dispose();
    _landmarkController.dispose();
    _cityController.dispose();
    _stateController.dispose();
    _pincodeController.dispose();
    super.dispose();
  }

  void _submit() {
    if (_formKey.currentState!.validate()) {
      final item = AddressItem(
        id:
            widget.existingAddress?.id ??
            DateTime.now().millisecondsSinceEpoch.toString(),
        label: _labelController.text.trim().isNotEmpty
            ? _labelController.text.trim()
            : _category,
        category: _category,
        fullAddress: _addressController.text.trim(),
        landmark: _landmarkController.text.trim(),
        city: _cityController.text.trim(),
        state: _stateController.text.trim(),
        postalCode: _pincodeController.text.trim(),
        isDefault: widget.existingAddress?.isDefault ?? false,
      );
      widget.onSave(item);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    widget.existingAddress != null
                        ? 'Edit Address'
                        : 'Add New Address',
                    style: GoogleFonts.poppins(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(
                      LucideIcons.x,
                      size: 20,
                      color: AppColors.textSecondary,
                    ),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Category Selector
              Text(
                'Address Type',
                style: GoogleFonts.poppins(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 6),
              Row(
                children: ['Home', 'Work', 'Other'].map((cat) {
                  final isSelected = _category == cat;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8.0),
                    child: ChoiceChip(
                      label: Text(cat),
                      selected: isSelected,
                      labelStyle: GoogleFonts.poppins(
                        fontSize: 12.5,
                        fontWeight: isSelected
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: isSelected
                            ? AppColors.onPrimary
                            : AppColors.textPrimary,
                      ),
                      selectedColor: AppColors.glow,
                      backgroundColor: AppColors.lightBg,
                      side: BorderSide(
                        color: isSelected
                            ? AppColors.primary
                            : AppColors.border,
                      ),
                      onSelected: (selected) {
                        if (selected) setState(() => _category = cat);
                      },
                    ),
                  );
                }).toList(),
              ),

              const SizedBox(height: 14),

              // Label
              _buildFieldLabel('Address Label (Optional)'),
              TextFormField(
                controller: _labelController,
                decoration: _sheetInputDecoration(
                  hint: 'e.g. My Apartment, Branch Office',
                ),
              ),
              const SizedBox(height: 12),

              // Full Address
              _buildFieldLabel('Full Address *'),
              TextFormField(
                controller: _addressController,
                maxLines: 2,
                decoration: _sheetInputDecoration(
                  hint: 'House/Flat No., Building name, Street address',
                ),
                validator: trError((val) {
                  if (val == null || val.trim().isEmpty) {
                    return 'Address cannot be empty';
                  }
                  return null;
                }),
              ),
              const SizedBox(height: 12),

              // Landmark
              _buildFieldLabel('Landmark'),
              TextFormField(
                controller: _landmarkController,
                decoration: _sheetInputDecoration(
                  hint: 'e.g. Near City Garden, Behind Metro Station',
                ),
              ),
              const SizedBox(height: 12),

              // City & State
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildFieldLabel('City *'),
                        TextFormField(
                          controller: _cityController,
                          decoration: _sheetInputDecoration(hint: 'City'),
                          validator: trError((val) => val == null || val.trim().isEmpty
                              ? 'Enter city'
                              : null),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildFieldLabel('State *'),
                        TextFormField(
                          controller: _stateController,
                          decoration: _sheetInputDecoration(hint: 'State'),
                          validator: trError((val) => val == null || val.trim().isEmpty
                              ? 'Enter state'
                              : null),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Postal Code
              _buildFieldLabel('Postal Code / PIN *'),
              TextFormField(
                controller: _pincodeController,
                keyboardType: TextInputType.number,
                decoration: _sheetInputDecoration(hint: '6-digit PIN code'),
                validator: trError((val) {
                  if (val == null || val.trim().isEmpty) {
                    return 'Enter postal code';
                  }
                  if (val.trim().length < 4) {
                    return 'Enter valid postal code';
                  }
                  return null;
                }),
              ),

              const SizedBox(height: 24),

              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  onPressed: _submit,
                  style: ElevatedButton.styleFrom(
                    shadowColor: const Color(0x14000000),
                    backgroundColor: AppColors.action,
                    foregroundColor: AppColors.onAction,
                    elevation: 4,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: Text(
                    widget.existingAddress != null
                        ? 'Update Address'
                        : 'Save Address',
                    style: GoogleFonts.poppins(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFieldLabel(String label) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4.0),
      child: Text(
        label,
        style: GoogleFonts.poppins(
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
          color: AppColors.textPrimary,
        ),
      ),
    );
  }

  InputDecoration _sheetInputDecoration({required String hint}) {
    return InputDecoration(
      hintText: hint,
      hintStyle: GoogleFonts.poppins(
        color: AppColors.textMuted,
        fontSize: 13,
      ),
      filled: true,
      fillColor: AppColors.surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Colors.redAccent),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Colors.redAccent, width: 1.5),
      ),
    );
  }
}
