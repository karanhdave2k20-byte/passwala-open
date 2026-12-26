import 'package:passwala_vendor/core/theme/pass_theme.dart';
import 'package:passwala_vendor/core/widgets/web_photo.dart';
import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import '../../../../core/i18n/app_i18n.dart';
import 'package:flutter/services.dart';
import 'package:passwala_vendor/core/theme/pass_fonts.dart';

import '../../../../core/api/vendor_api.dart';
import '../../../../core/state/vendor_account.dart';
import '../../../../core/state/vendor_sync.dart';
import '../../../../core/theme/vendor_colors.dart';
import '../../../../core/utils/id_validators.dart';
import '../../../../core/widgets/awning.dart';
import '../../../../core/widgets/passwala_mark.dart';
import '../../../../core/widgets/photo_picker.dart';
import '../../../../core/widgets/verify_code_sheet.dart';
import '../../../account/data/vendor_account_store.dart';
import '../../../account/presentation/screens/vendor_edit_profile_screen.dart';
import '../../../onboarding/presentation/screens/vendor_welcome_screen.dart';
import 'aadhaar_qr_scan_screen.dart';
import 'vendor_approval_wait_screen.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Step 1 of opening a business account: fill the whole profile (100%) and
/// send it to Passwala. The dashboard opens after approval.
class VendorCompleteProfileScreen extends StatefulWidget {
  const VendorCompleteProfileScreen({super.key});

  @override
  State<VendorCompleteProfileScreen> createState() =>
      _VendorCompleteProfileScreenState();
}

class _Step {
  final String key;
  final IconData icon;
  final Color color;
  final String title;

  const _Step(this.key, this.icon, this.color, this.title);
}

const _steps = [
  _Step('owner', LucideIcons.user, VendorColors.primaryOrange, 'Owner details'),
  _Step(
    'business',
    LucideIcons.store,
    VendorColors.primaryOrange,
    'Business details',
  ),
  _Step(
    'address',
    LucideIcons.mapPin,
    PassColor(0xFF2A66B8, 0xFF82ABE3),
    'Business address',
  ),
  _Step(
    'identity',
    LucideIcons.idCard,
    PassColor(0xFF0A7480, 0xFF79E0EC),
    'Aadhaar',
  ),
  _Step(
    'email',
    LucideIcons.mailCheck,
    PassColor(0xFFB92E63, 0xFFE184A8),
    'Verified email',
  ),
  _Step(
    'photo',
    LucideIcons.imagePlus,
    PassColor(0xFF0B7F56, 0xFF79ECC3),
    'Business photo',
  ),
];

class _VendorCompleteProfileScreenState
    extends State<VendorCompleteProfileScreen> {
  final _api = VendorApi.instance;
  VendorProfile? _profile;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _profile = _api.profile;
    _refresh();
  }

  Future<void> _refresh() async {
    setState(() => _loading = true);
    try {
      final p = await _api.refreshProfile();
      if (!mounted) return;
      setState(() => _profile = p);
      // Approved or already sent (e.g. from another phone): move on.
      if ((p.isApproved || p.isWaiting) && p.profilePercent >= 100) {
        openDashboardFor(context, p);
      }
    } on VendorApiException catch (e) {
      if (mounted) showVendorMessage(context, e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  bool _done(String key) => !(_profile?.missingSteps.contains(key) ?? true);

  String _typeLabel(String t) =>
      {'shop': 'Shop', 'service': 'Services', 'event': 'Events'}[t] ?? t;

  String _subtitle(String key) {
    final p = _profile;
    if (p == null) return '';
    final done = _done(key);
    switch (key) {
      case 'owner':
        return done
            ? '${p.name} · +91 ${p.phone}'
            : 'Your full name and mobile';
      case 'business':
        return done
            ? '${p.businessName} · ${_typeLabel(p.vendorType)}'
            : 'Business name and type';
      case 'address':
        if (done) {
          return '${p.addressLine}, ${p.city}, ${p.state} ${p.pincode}';
        }
        return (p.addressLine ?? '').isEmpty
            ? 'Street, city, state and PIN code'
            : 'Add the state and PIN code';
      case 'identity':
        if (p.aadhaarVerified) {
          return 'Verified with Aadhaar QR · XXXX XXXX ${p.aadhaarLast4}';
        }
        return done
            ? 'XXXX XXXX ${p.aadhaarLast4} · Tap to verify with the QR'
            : 'Scan the QR on your Aadhaar, or type the number';
      case 'email':
        if (done) return p.email ?? '';
        return (p.email ?? '').isEmpty
            ? 'Add your email and verify it with a code'
            : 'Verify ${p.email} with a code';
      case 'photo':
        return done
            ? 'Customers see this photo'
            : 'Shop front, logo or a photo of your work';
    }
    return '';
  }

  Future<void> _open(String key) async {
    switch (key) {
      case 'owner':
      case 'business':
      case 'address':
        final p = _profile;
        if (p == null) return;
        await Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => VendorEditProfileScreen(
              draft: draftFromProfile(
                p,
                base: VendorAccountStore.instance.activeDraft,
              ),
            ),
          ),
        );
        break;
      case 'identity':
        await _askAadhaar();
        break;
      case 'email':
        await _verifyEmail();
        break;
      case 'photo':
        await _addPhoto();
        break;
    }
    if (mounted) await _refresh();
  }

  /// Scan the Aadhaar QR (verified by UIDAI's signature) or type the number.
  Future<void> _askAadhaar() async {
    final how = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: VendorColors.cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Text(
                  'Aadhaar',
                  style: GoogleFonts.poppins(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: VendorColors.primaryText,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              ListTile(
                key: const Key('aadhaar-scan'),
                leading: const Icon(
                  LucideIcons.scanQrCode,
                  color: VendorColors.success,
                ),
                title: Text(
                  'Scan Aadhaar QR (recommended)',
                  style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  'Checked with the UIDAI signature. Your profile gets a Verified tick.',
                  style: GoogleFonts.poppins(fontSize: 12),
                ),
                onTap: () => Navigator.of(ctx).pop('scan'),
              ),
              ListTile(
                key: const Key('aadhaar-type'),
                leading: const Icon(
                  LucideIcons.keyboard,
                  color: VendorColors.primaryOrange,
                ),
                title: Text(
                  'Type the Aadhaar number',
                  style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  'Only the format is checked.',
                  style: GoogleFonts.poppins(fontSize: 12),
                ),
                onTap: () => Navigator.of(ctx).pop('type'),
              ),
            ],
          ),
        ),
      ),
    );
    if (!mounted || how == null) return;
    if (how == 'scan') {
      await scanAndVerifyAadhaar(context);
      return;
    }
    final digits = await _askText(
      title: 'Aadhaar number',
      hint: '12 digit Aadhaar number',
      keyboard: TextInputType.number,
      formatters: [
        FilteringTextInputFormatter.digitsOnly,
        LengthLimitingTextInputFormatter(12),
      ],
      validate: IdValidators.aadhaar,
      note: 'Only the last 4 digits are saved.',
    );
    if (digits == null || !mounted) return;
    await runOnServer(
      context,
      () => _api.updateProfile({'aadhaarNumber': digits}),
    );
  }

  Future<void> _verifyEmail() async {
    var email = _profile?.email ?? '';
    if (email.isEmpty) {
      final typed = await _askText(
        title: 'Your email',
        hint: 'name@example.com',
        keyboard: TextInputType.emailAddress,
        validate: (v) =>
            RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]{2,}$').hasMatch(v?.trim() ?? '')
            ? null
            : 'Enter a valid email address',
        note: 'We send a 6 digit code to it.',
      );
      if (typed == null || !mounted) return;
      email = typed.trim().toLowerCase();
    }
    await verifyNewContact(context, target: email, isPhone: false);
  }

  Future<void> _addPhoto() async {
    final path = await pickVendorPhoto(context, title: 'Business photo');
    if (path == null || !mounted) return;
    await runOnServer(context, () async {
      final url = await _api.uploadPhoto(path);
      await _api.updateProfile({'photoUrl': url});
    });
  }

  Future<void> _submit() async {
    VendorProfile? sent;
    final ok = await runOnServer(context, () async {
      sent = await _api.submitProfile();
    });
    if (!ok || !mounted || sent == null) return;
    if (sent!.isApproved) {
      // Approved earlier: the profile is now complete, open Home.
      openDashboardFor(context, sent!);
      return;
    }
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const VendorApprovalWaitScreen()),
      (route) => false,
    );
  }

  Future<void> _logout() async {
    await _api.logout();
    VendorSync.instance.reset();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const VendorWelcomeScreen()),
      (route) => false,
    );
  }

  /// A small sheet with one text field. Returns the text, or null.
  Future<String?> _askText({
    required String title,
    required String hint,
    required TextInputType keyboard,
    required String? Function(String?) validate,
    List<TextInputFormatter>? formatters,
    String? note,
  }) {
    final controller = TextEditingController();
    final formKey = GlobalKey<FormState>();
    return showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: VendorColors.cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
          24,
          18,
          24,
          24 + MediaQuery.of(ctx).viewInsets.bottom,
        ),
        child: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: GoogleFonts.poppins(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: VendorColors.primaryText,
                ),
              ),
              if (note != null) ...[
                const SizedBox(height: 4),
                Text(
                  note,
                  style: GoogleFonts.poppins(
                    fontSize: 12.5,
                    color: VendorColors.secondaryText,
                  ),
                ),
              ],
              const SizedBox(height: 16),
              TextFormField(
                controller: controller,
                autofocus: true,
                keyboardType: keyboard,
                inputFormatters: formatters,
                validator: trError(validate),
                style: GoogleFonts.poppins(fontSize: 15),
                decoration: InputDecoration(
                  hintText: hint,
                  filled: true,
                  fillColor: VendorColors.surfaceSubtle,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(color: VendorColors.border),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: VendorColors.action,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  onPressed: () {
                    if (formKey.currentState!.validate()) {
                      Navigator.of(ctx).pop(
                        IdValidators.digitsOnly(controller.text).isNotEmpty &&
                                keyboard == TextInputType.number
                            ? IdValidators.digitsOnly(controller.text)
                            : controller.text.trim(),
                      );
                    }
                  },
                  child: Text(
                    'Continue',
                    style: GoogleFonts.poppins(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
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

  @override
  Widget build(BuildContext context) {
    final p = _profile;
    final percent = p?.profilePercent ?? 0;
    final left = p?.missingSteps.length ?? _steps.length;
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: RefreshIndicator(
        color: VendorColors.primaryOrange,
        onRefresh: _refresh,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(child: _header(percent)),
            SliverToBoxAdapter(child: _journey()),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
              sliver: SliverList.separated(
                itemCount: _steps.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (_, i) => _stepCard(i),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          decoration: const BoxDecoration(
            color: VendorColors.cardBg,
            border: Border(top: BorderSide(color: VendorColors.borderSubtle)),
          ),
          child: SizedBox(
            height: 54,
            child: FilledButton.icon(
              key: const Key('submit-profile'),
              style: FilledButton.styleFrom(
                backgroundColor: VendorColors.action,
                disabledBackgroundColor: VendorColors.accentOrange,
                disabledForegroundColor: VendorColors.primaryOrange,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              onPressed: p != null && left == 0 && !_loading ? _submit : null,
              icon: Icon(
                left == 0 ? LucideIcons.send : LucideIcons.lock,
                size: 20,
              ),
              label: Text(
                left == 0
                    ? 'Send for approval'
                    : 'Complete $left more step${left == 1 ? '' : 's'}',
                style: GoogleFonts.poppins(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _header(int percent) {
    return ClipPath(
      clipper: const ScallopClipper(scallop: 40, depth: 12),
      child: Container(
        decoration: const BoxDecoration(gradient: VendorColors.nightGradient),
        padding: EdgeInsets.fromLTRB(
          20,
          MediaQuery.of(context).padding.top + 12,
          12,
          36,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const PasswalaMark(size: 34, shadow: false, inverted: true),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Passwala Business',
                    style: GoogleFonts.poppins(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: VendorColors.primaryText,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: tr('Log out'),
                  onPressed: _logout,
                  icon: const Icon(
                    LucideIcons.logOut,
                    color: VendorColors.primaryText,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.22),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          'STEP 1 OF 2',
                          style: GoogleFonts.poppins(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1,
                            color: VendorColors.primaryText,
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'Complete your business profile',
                        style: GoogleFonts.poppins(
                          fontSize: 21,
                          height: 1.2,
                          fontWeight: FontWeight.w700,
                          color: VendorColors.primaryText,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Fill every step. Passwala checks it and opens your dashboard.',
                        style: GoogleFonts.poppins(
                          fontSize: 12.5,
                          height: 1.4,
                          color: VendorColors.secondaryText,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                SizedBox(
                  width: 92,
                  height: 92,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      TweenAnimationBuilder<double>(
                        tween: Tween(end: percent / 100),
                        duration: const Duration(milliseconds: 700),
                        curve: Curves.easeOutCubic,
                        builder: (_, v, _) => CircularProgressIndicator(
                          value: v,
                          strokeWidth: 9,
                          strokeCap: StrokeCap.round,
                          color: VendorColors.primaryText,
                          backgroundColor: Colors.white.withValues(alpha: 0.25),
                        ),
                      ),
                      Center(
                        child: Text(
                          '$percent%',
                          key: const Key('profile-percent'),
                          style: GoogleFonts.poppins(
                            fontSize: 21,
                            fontWeight: FontWeight.w800,
                            color: VendorColors.primaryText,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// Profile → Review → Start selling.
  Widget _journey() {
    Widget dot(String n, String label, bool on) => Expanded(
      child: Column(
        children: [
          Container(
            width: 28,
            height: 28,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: on ? VendorColors.glow : VendorColors.lightOrange,
            ),
            child: Text(
              n,
              style: GoogleFonts.poppins(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: on ? VendorColors.onPrimary : VendorColors.primaryOrange,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            textAlign: TextAlign.center,
            style: GoogleFonts.poppins(
              fontSize: 11,
              fontWeight: on ? FontWeight.w600 : FontWeight.w500,
              color: on ? VendorColors.primaryText : VendorColors.secondaryText,
            ),
          ),
        ],
      ),
    );
    Widget line() => Container(
      width: 28,
      height: 2,
      margin: const EdgeInsets.only(bottom: 18),
      color: VendorColors.accentOrange,
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 2, 20, 14),
      child: Row(
        children: [
          dot('1', 'Your profile', true),
          line(),
          dot('2', 'Passwala review', false),
          line(),
          dot('3', 'Start selling', false),
        ],
      ),
    );
  }

  Widget _stepCard(int i) {
    final s = _steps[i];
    final done = _done(s.key);
    final photo = s.key == 'photo' ? _profile?.photoUrl : null;
    return Material(
      color: VendorColors.cardBg,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        key: Key('step-${s.key}'),
        borderRadius: BorderRadius.circular(18),
        onTap: _profile == null || _loading ? null : () => _open(s.key),
        child: Ink(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: done
                  ? VendorColors.success.withValues(alpha: 0.35)
                  : VendorColors.border,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: s.color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(15),
                ),
                clipBehavior: Clip.antiAlias,
                child: photo != null
                    ? Image.network(
                        webPhotoUrl(photo),
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) =>
                            Icon(Icons.image_rounded, color: s.color, size: 24),
                      )
                    : Icon(s.icon, color: s.color, size: 24),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      s.title,
                      style: GoogleFonts.poppins(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                        color: VendorColors.primaryText,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _subtitle(s.key),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        height: 1.35,
                        color: VendorColors.secondaryText,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              done
                  ? Container(
                      width: 28,
                      height: 28,
                      decoration: const BoxDecoration(
                        color: VendorColors.success,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.check_rounded,
                        color: VendorColors.primaryText,
                        size: 18,
                      ),
                    )
                  : Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: VendorColors.lightOrange,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        'Add',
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
      ),
    );
  }
}
