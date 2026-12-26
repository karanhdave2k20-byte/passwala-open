import 'package:passwala_vendor/core/theme/pass_theme.dart';
import 'package:passwala_vendor/core/widgets/web_photo.dart';
import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import '../../core/i18n/app_i18n.dart';
import 'package:flutter/services.dart';
import 'package:passwala_vendor/core/theme/pass_fonts.dart';

import '../../core/api/vendor_api.dart';
import '../../core/state/vendor_account.dart';
import '../../core/state/vendor_sync.dart';
import '../../core/theme/vendor_colors.dart';
import '../../core/utils/id_validators.dart';
import '../../core/widgets/form_section.dart';
import '../../core/widgets/photo_picker.dart';
import '../account/data/vendor_account_store.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../dashboard/presentation/widgets/vendor_tab_router.dart';

/// Add or edit the vendor's shop. Saved on the Passwala server, so the shop
/// shows up in the customer app (Shops near you) as soon as it is open.
class VendorShopSetupScreen extends StatefulWidget {
  const VendorShopSetupScreen({super.key});

  @override
  State<VendorShopSetupScreen> createState() => _VendorShopSetupScreenState();
}

class _VendorShopSetupScreenState extends State<VendorShopSetupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _description = TextEditingController();
  final _phone = TextEditingController();
  final _address = TextEditingController();
  final _city = TextEditingController();
  final _deliveryFee = TextEditingController();

  List<Map<String, dynamic>> _categories = const [];
  String? _categoryId;
  String? _photo;
  TimeOfDay? _opens;
  TimeOfDay? _closes;
  bool _isOpen = true;
  bool _loadingCategories = true;
  String? _categoryError;
  bool _saving = false;

  bool get _isEdit => VendorSync.instance.hasShop;

  @override
  void initState() {
    super.initState();
    final shop = VendorSync.instance.shop;
    final profile = VendorApi.instance.profile;
    if (shop != null) {
      _name.text = '${shop['name'] ?? ''}';
      _description.text = '${shop['description'] ?? ''}';
      _phone.text = '${shop['phone'] ?? ''}';
      _address.text = '${shop['address'] ?? ''}';
      _city.text = '${shop['city'] ?? ''}';
      final fee = shop['delivery_fee'];
      if (fee != null && '$fee' != '0' && '$fee' != '0.00') {
        _deliveryFee.text = '$fee'.replaceAll(RegExp(r'\.0+$'), '');
      }
      _categoryId = shop['category_id'] as String?;
      _photo = shop['image_url'] as String?;
      _opens = _parse(shop['opens_at']);
      _closes = _parse(shop['closes_at']);
      _isOpen = shop['is_active'] != false;
    } else if (profile != null) {
      _name.text = profile.businessName;
      _phone.text = profile.phone;
      _address.text = profile.addressLine ?? '';
      _city.text = profile.city ?? '';
    }
    _loadCategories();
  }

  @override
  void dispose() {
    for (final c in [
      _name,
      _description,
      _phone,
      _address,
      _city,
      _deliveryFee,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _loadCategories() async {
    setState(() {
      _loadingCategories = true;
      _categoryError = null;
    });
    try {
      final rows = await VendorSync.instance.categories('shop');
      if (!mounted) return;
      setState(() {
        _categories = rows;
        _loadingCategories = false;
      });
    } on VendorApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingCategories = false;
        _categoryError = e.message;
      });
    }
  }

  static TimeOfDay? _parse(dynamic v) {
    final m = RegExp(r'^(\d{1,2}):(\d{2})').firstMatch('${v ?? ''}');
    if (m == null) return null;
    return TimeOfDay(
      hour: int.parse(m.group(1)!),
      minute: int.parse(m.group(2)!),
    );
  }

  static String _server(TimeOfDay t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  Future<void> _pickTime(bool opening) async {
    final picked = await showTimePicker(
      context: context,
      initialTime:
          (opening ? _opens : _closes) ??
          TimeOfDay(hour: opening ? 9 : 21, minute: 0),
    );
    if (picked != null) {
      setState(() => opening ? _opens = picked : _closes = picked);
    }
  }

  Future<void> _pickPhoto() async {
    final path = await pickVendorPhoto(context, title: 'Shop photo');
    if (path != null) setState(() => _photo = path);
  }

  Future<void> _save() async {
    if (_saving) return;
    final ok = _formKey.currentState!.validate();
    if (_categoryId == null) {
      showVendorMessage(context, 'Choose what kind of shop it is.');
      return;
    }
    if (!ok) return;
    setState(() => _saving = true);
    try {
      final fee = double.tryParse(_deliveryFee.text.trim());
      // The pin the vendor confirmed on the map goes with the shop, so customers
      // see how far it is. Without a confirmed pin nothing is sent (an old pin stays).
      final pin = VendorAccountStore.instance.activeDraft;
      await VendorSync.instance.saveShop({
        if (pin.mapLocationConfirmed) ...{
          'latitude': pin.mapLatitude,
          'longitude': pin.mapLongitude,
        },
        'name': _name.text.trim(),
        'description': _description.text.trim().isEmpty
            ? null
            : _description.text.trim(),
        'categoryId': _categoryId,
        'phone': IdValidators.digitsOnly(_phone.text),
        'address': _address.text.trim(),
        'city': _city.text.trim(),
        'opensAt': _opens == null ? null : _server(_opens!),
        'closesAt': _closes == null ? null : _server(_closes!),
        'deliveryFee': fee ?? 0,
        'imageUrl': _photo,
        'isActive': _isOpen,
      });
      if (!mounted) return;
      showVendorMessage(
        context,
        _isOpen
            ? 'Shop saved. Customers can now see it on Passwala.'
            : 'Shop saved. It is closed, so customers will not see it.',
        error: false,
      );
      Navigator.of(context).pop(true);
    } on VendorApiException catch (e) {
      if (mounted) showVendorMessage(context, e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: Text(
          _isEdit ? 'Your shop' : 'Add your shop',
          style: GoogleFonts.poppins(fontWeight: FontWeight.w700),
        ),
      ),
      body: Form(
        key: _formKey,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        child: ListView(
          // Keep every field built so the form check sees all of them.
          cacheExtent: 100000,
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          children: [
            _PhotoBox(path: _photo, onTap: _pickPhoto),
            const SizedBox(height: 14),
            FormSectionCard(
              step: 1,
              icon: LucideIcons.layoutGrid,
              title: 'What do you sell?',
              subtitle: 'Customers find you under this category',
              children: [_categoryPicker()],
            ),
            FormSectionCard(
              step: 2,
              icon: LucideIcons.store,
              title: 'Shop details',
              children: [
                _field(
                  'Shop name',
                  _name,
                  hint: 'Name on your board',
                  icon: LucideIcons.store,
                  validator: trError(IdValidators.businessName),
                  caps: TextCapitalization.words,
                  max: 80,
                ),
                _field(
                  'About the shop',
                  _description,
                  hint: 'What you sell, brands, specials (optional)',
                  icon: LucideIcons.fileText,
                  lines: 3,
                  max: 1000,
                ),
                _field(
                  'Shop phone',
                  _phone,
                  hint: '10-digit mobile number',
                  icon: LucideIcons.phone,
                  keyboard: TextInputType.phone,
                  validator: trError(IdValidators.mobile),
                  formatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(10),
                  ],
                  last: true,
                ),
              ],
            ),
            FormSectionCard(
              step: 3,
              icon: LucideIcons.mapPin,
              title: 'Where is it?',
              subtitle: 'Shown to customers so they can reach you',
              children: [
                _field(
                  'Full address',
                  _address,
                  hint: 'Shop no., building, street, area',
                  icon: Icons.home_work_outlined,
                  lines: 2,
                  max: 300,
                  validator: trError((v) => (v ?? '').trim().length < 5
                      ? 'Enter the full shop address'
                      : null),
                ),
                _field(
                  'City',
                  _city,
                  hint: 'e.g. Ahmedabad',
                  icon: LucideIcons.building2,
                  caps: TextCapitalization.words,
                  max: 60,
                  validator: trError((v) =>
                      (v ?? '').trim().length < 2 ? 'Enter the city' : null),
                  last: true,
                ),
              ],
            ),
            FormSectionCard(
              step: 4,
              icon: LucideIcons.clock,
              title: 'Timings & delivery',
              children: [
                Row(
                  children: [
                    Expanded(
                      child: _TimeTile(
                        label: 'Opens',
                        time: _opens,
                        onTap: () => _pickTime(true),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _TimeTile(
                        label: 'Closes',
                        time: _closes,
                        onTap: () => _pickTime(false),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                _field(
                  'Delivery fee (₹)',
                  _deliveryFee,
                  hint: 'Leave empty for free delivery',
                  icon: LucideIcons.bike,
                  keyboard: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  formatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                    LengthLimitingTextInputFormatter(6),
                  ],
                  validator: trError((v) {
                    final t = (v ?? '').trim();
                    if (t.isEmpty) return null;
                    final n = double.tryParse(t);
                    if (n == null || n < 0 || n > 1000) {
                      return 'Enter an amount from 0 to 1000';
                    }
                    return null;
                  }),
                  last: true,
                ),
              ],
            ),
            Container(
              decoration: BoxDecoration(
                color: VendorColors.cardBg,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: const PassColor(0xFFCDEBEC, 0xFF385152),
                ),
              ),
              child: SwitchListTile(
                value: _isOpen,
                onChanged: (v) => setState(() => _isOpen = v),
                title: Text(
                  'Open for customers',
                  style: GoogleFonts.poppins(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                subtitle: Text(
                  _isOpen
                      ? 'Your shop shows in the Passwala app'
                      : 'Hidden from customers until you open it',
                  style: GoogleFonts.poppins(fontSize: 11.5),
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: VendorNav(
        1,
        form: true,
        above: FormBottomBar(
          primaryLabel: _saving
              ? 'Saving...'
              : (_isEdit ? 'Save changes' : 'Add shop'),
          loading: _saving,
          onPrimary: _save,
        ),
      ),
    );
  }

  Widget _categoryPicker() {
    if (_loadingCategories) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 12),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (_categoryError != null) {
      return Row(
        children: [
          Expanded(
            child: Text(
              _categoryError!,
              style: GoogleFonts.poppins(
                fontSize: 12.5,
                color: const PassColor(0xFFC2343C, 0xFFDF868B),
              ),
            ),
          ),
          TextButton(onPressed: _loadCategories, child: const Text('Retry')),
        ],
      );
    }
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final c in _categories)
          ChoiceChip(
            label: Text('${c['name']}'),
            selected: _categoryId == c['id'],
            onSelected: (_) => setState(() => _categoryId = '${c['id']}'),
            selectedColor: VendorColors.lightOrange,
            side: BorderSide(
              color: _categoryId == c['id']
                  ? VendorColors.primaryOrange
                  : VendorColors.border,
            ),
            labelStyle: GoogleFonts.poppins(
              fontSize: 12.5,
              fontWeight: _categoryId == c['id']
                  ? FontWeight.w700
                  : FontWeight.w500,
              color: _categoryId == c['id']
                  ? VendorColors.primaryOrange
                  : VendorColors.primaryText,
            ),
          ),
      ],
    );
  }

  Widget _field(
    String label,
    TextEditingController c, {
    required String hint,
    required IconData icon,
    String? Function(String?)? validator,
    TextInputType keyboard = TextInputType.text,
    TextCapitalization caps = TextCapitalization.sentences,
    List<TextInputFormatter>? formatters,
    int lines = 1,
    int? max,
    bool last = false,
  }) {
    return Padding(
      padding: EdgeInsets.only(bottom: last ? 0 : 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: GoogleFonts.poppins(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: VendorColors.primaryText,
            ),
          ),
          const SizedBox(height: 6),
          TextFormField(
            controller: c,
            validator: trError(validator),
            keyboardType: lines > 1 ? TextInputType.multiline : keyboard,
            textCapitalization: caps,
            minLines: lines,
            maxLines: lines,
            inputFormatters: [
              ...?formatters,
              if (max != null) LengthLimitingTextInputFormatter(max),
            ],
            style: GoogleFonts.poppins(fontSize: 14.5),
            decoration: InputDecoration(
              hintText: hint,
              prefixIcon: lines > 1 ? null : Icon(icon, size: 20),
              filled: true,
              fillColor: VendorColors.surfaceSubtle,
            ),
          ),
        ],
      ),
    );
  }
}

class _PhotoBox extends StatelessWidget {
  final String? path;
  final VoidCallback onTap;

  const _PhotoBox({required this.path, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final has = path != null && path!.isNotEmpty;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(22),
      child: Container(
        height: 170,
        decoration: BoxDecoration(
          color: VendorColors.cardBg,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: const PassColor(0xFFCDEBEC, 0xFF385152)),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (has)
              path!.startsWith('http')
                  ? Image.network(
                      webPhotoUrl(path!),
                      fit: BoxFit.cover,
                      cacheWidth: 900,
                      errorBuilder: (_, _, _) => const SizedBox(),
                    )
                  : LocalPhoto(path: path!)
            else
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: const BoxDecoration(
                        color: VendorColors.lightOrange,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        LucideIcons.imagePlus,
                        color: VendorColors.primaryOrange,
                        size: 28,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Add a photo of your shop',
                      style: GoogleFonts.poppins(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: VendorColors.primaryOrange,
                      ),
                    ),
                    Text(
                      'Shop front or counter works best',
                      style: GoogleFonts.poppins(
                        fontSize: 11.5,
                        color: VendorColors.secondaryText,
                      ),
                    ),
                  ],
                ),
              ),
            if (has)
              Positioned(
                right: 10,
                bottom: 10,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: VendorColors.cardBg.withValues(alpha: 0.9),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    'Change photo',
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: VendorColors.primaryText,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _TimeTile extends StatelessWidget {
  final String label;
  final TimeOfDay? time;
  final VoidCallback onTap;

  const _TimeTile({
    required this.label,
    required this.time,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: formPageColor,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: VendorColors.border),
        ),
        child: Row(
          children: [
            const Icon(
              LucideIcons.clock,
              size: 18,
              color: VendorColors.primaryOrange,
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: GoogleFonts.poppins(
                    fontSize: 11,
                    color: VendorColors.secondaryText,
                  ),
                ),
                Text(
                  time == null ? 'Set time' : time!.format(context),
                  style: GoogleFonts.poppins(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: VendorColors.primaryText,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
