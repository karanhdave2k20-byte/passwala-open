import 'package:passwala_vendor/core/theme/pass_theme.dart';
import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import '../../../../core/i18n/app_i18n.dart';
import 'package:passwala_vendor/core/theme/pass_fonts.dart';
import '../../../../core/api/vendor_api.dart';
import '../../../../core/state/vendor_account.dart';
import '../../../../core/state/vendor_sync.dart';
import '../../../../core/theme/vendor_colors.dart';
import '../../../../core/widgets/recover_account.dart';
import '../screens/vendor_add_business_screen.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:passwala_vendor/core/widgets/web_frame.dart';

/// Swipe through your businesses (for example an event account and a shop),
/// tap one to open it, or add another one. Sits at the top of Home.
class VendorAccountsStrip extends StatefulWidget {
  const VendorAccountsStrip({super.key});

  @override
  State<VendorAccountsStrip> createState() => _VendorAccountsStripState();
}

class _VendorAccountsStripState extends State<VendorAccountsStrip> {
  List<VendorAccountInfo>? _accounts;
  final int _max = 5;
  late final PageController _pages = PageController(viewportFraction: 0.86);

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final list = await VendorApi.instance.accounts();
      if (!mounted) return;
      setState(() => _accounts = list);
    } catch (_) {
      // Not available (older server): the strip simply stays hidden.
    }
  }

  Future<void> _open(VendorAccountInfo a) async {
    if (a.isCurrent) return;
    if (a.recoverUntil != null) {
      final until = a.recoverUntil!.toIso8601String();
      if (!await askRecoverAccount(context, until) || !mounted) return;
      final done = await runOnServer(
        context,
        () => VendorApi.instance.recoverBusiness(a.id),
      );
      if (done) _load();
      return;
    }
    VendorProfile? profile;
    final ok = await runOnServer(context, () async {
      profile = await VendorApi.instance.switchAccount(a.id);
    });
    if (!ok || profile == null || !mounted) return;
    VendorSync.instance.reset(); // the other business has its own data
    openDashboardFor(context, profile!);
  }

  Future<void> _add() async {
    final added = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => const VendorAddBusinessScreen()),
    );
    if (added == true) _load();
  }

  @override
  Widget build(BuildContext context) {
    final accounts = _accounts;
    if (accounts == null) return const SizedBox.shrink();
    final canAdd =
        accounts.where((a) => a.recoverUntil == null).length < _max;
    final count = accounts.length + (canAdd ? 1 : 0);
    final current = accounts.indexWhere((a) => a.isCurrent);
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'My businesses',
                style: GoogleFonts.poppins(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: VendorColors.primaryText,
                ),
              ),
              const Spacer(),
              if (count > 1 && !isSite(context))
                Text(
                  'Swipe →',
                  style: GoogleFonts.poppins(
                    fontSize: 11.5,
                    color: VendorColors.secondaryText,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          if (isSite(context))
            SiteGrid(
              min: 300,
              gap: 12,
              children: [
                for (final a in accounts)
                  SizedBox(
                    height: 92,
                    child: _AccountCard(info: a, onTap: () => _open(a)),
                  ),
                if (canAdd) SizedBox(height: 92, child: _AddCard(onTap: _add)),
              ],
            )
          else
          SizedBox(
            height: 92,
            child: PageView.builder(
              controller: _pages,
              padEnds: false,
              itemCount: count,
              itemBuilder: (context, i) => Padding(
                padding: const EdgeInsets.only(right: 10),
                child: i < accounts.length
                    ? _AccountCard(
                        info: accounts[i],
                        onTap: () => _open(accounts[i]),
                      )
                    : _AddCard(onTap: _add),
              ),
            ),
          ),
          if (count > 1 && current >= 0) const SizedBox(height: 2),
        ],
      ),
    );
  }
}

IconData _typeIcon(String t) => switch (t) {
  'service' => LucideIcons.hammer,
  'event' => LucideIcons.ticket,
  _ => LucideIcons.store,
};

String _typeName(String t) => switch (t) {
  'service' => 'Service',
  'event' => 'Event',
  _ => 'Shop',
};

class _AccountCard extends StatelessWidget {
  final VendorAccountInfo info;
  final VoidCallback onTap;

  const _AccountCard({required this.info, required this.onTap});

  (String, Color) get _status {
    if (info.recoverUntil != null) {
      return (
        'Deleted · Tap to recover',
        const PassColor(0xFFC2343C, 0xFFDF868B),
      );
    }
    switch (info.approval) {
      case 'approved':
        return ('Live', const PassColor(0xFF0B7F56, 0xFF79ECC3));
      case 'pending':
        final at = info.autoApproveAt;
        final t = at == null
            ? ''
            : ' · by ${TimeOfDay.fromDateTime(at).hour % 12 == 0 ? 12 : TimeOfDay.fromDateTime(at).hour % 12}:${at.minute.toString().padLeft(2, '0')} ${at.hour >= 12 ? 'PM' : 'AM'}';
        return ('Verifying$t', const PassColor(0xFF9A5E00, 0xFFECBF79));
      default:
        return ('Finish profile', VendorColors.primaryOrange);
    }
  }

  @override
  Widget build(BuildContext context) {
    final (label, color) = _status;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: info.isCurrent
              ? VendorColors.lightOrange
              : VendorColors.cardBg,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: info.isCurrent
                ? VendorColors.primaryOrange
                : VendorColors.border,
            width: info.isCurrent ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: VendorColors.cardBg,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: VendorColors.border),
              ),
              child: Icon(
                _typeIcon(info.vendorType),
                color: VendorColors.primaryOrange,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    info.businessName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.poppins(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: VendorColors.primaryText,
                    ),
                  ),
                  Text(
                    [
                      _typeName(info.vendorType),
                      if ((info.city ?? '').isNotEmpty) info.city!,
                    ].join(' • '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.poppins(
                      fontSize: 11.5,
                      color: VendorColors.secondaryText,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(
                          color: color,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 5),
                      Flexible(
                        child: Text(
                          info.isCurrent ? '$label · Open now' : label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.poppins(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: color,
                          ),
                        ),
                      ),
                    ],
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

class _AddCard extends StatelessWidget {
  final VoidCallback onTap;

  const _AddCard({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: VendorColors.cardBg,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: VendorColors.primaryOrange, width: 1.2),
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: VendorColors.lightOrange,
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Icon(
                LucideIcons.plus,
                color: VendorColors.primaryOrange,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Add another business',
                    style: GoogleFonts.poppins(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: VendorColors.primaryOrange,
                    ),
                  ),
                  Text(
                    'Shop, service or event · opens after a quick check',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.poppins(
                      fontSize: 11,
                      color: VendorColors.secondaryText,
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
