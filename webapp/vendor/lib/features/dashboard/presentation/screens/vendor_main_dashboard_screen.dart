import 'package:passwala_vendor/core/state/vendor_account.dart';
import 'package:passwala_vendor/core/widgets/scene_art.dart';
import 'package:passwala_vendor/features/authentication/presentation/widgets/vendor_auth_header.dart';
import 'package:passwala_vendor/core/theme/pass_theme.dart';
import '../../../../core/widgets/depth3d.dart';
import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import '../../../../core/widgets/motion.dart';
import '../../../../core/i18n/app_i18n.dart';
import '../../../../core/widgets/awning.dart';
import '../../../../core/widgets/shop_mark_glyph.dart';
import 'package:passwala_vendor/core/theme/pass_fonts.dart';
import '../../../../core/state/vendor_session.dart';
import '../../../../core/theme/vendor_colors.dart';
import '../../../events/presentation/screens/vendor_create_event_screen.dart';
import '../../../services/presentation/screens/vendor_add_service_screen.dart';
import '../../../../core/api/vendor_api.dart';
import '../../../../core/state/vendor_sync.dart';
import '../../../accounts/presentation/widgets/vendor_accounts_strip.dart';
import '../../../appointments/presentation/screens/vendor_appointments_screen.dart';
import '../../../events/data/vendor_event_store.dart';
import '../../../inventory/presentation/screens/vendor_inventory_screen.dart';
import '../../../orders/presentation/screens/vendor_orders_screen.dart';
import '../../../product_catalog/data/vendor_catalog_store.dart';
import '../../../services/data/vendor_service_store.dart';
import '../../../services/presentation/screens/vendor_service_availability_screen.dart';
import '../../../shop_setup/vendor_shop_setup_screen.dart';
import '../../../ticket_orders/presentation/screens/vendor_ticket_orders_screen.dart';
import '../../../../core/widgets/passwala_mark.dart';
import '../../../../core/widgets/vendor_category_card.dart';
import '../../../../core/widgets/responsive_layout.dart';
import '../../../vendor_registration/data/models/vendor_registration_draft.dart';
import '../widgets/dashboard_empty_state.dart';
import '../widgets/vendor_bottom_navigation.dart';
import '../widgets/vendor_tab_router.dart';
import 'vendor_activity_screen.dart';
import '../../../ticket_orders/presentation/screens/vendor_ticket_scan_screen.dart';
import '../../../communications/presentation/screens/vendor_notification_center_screen.dart';
import '../../../finance/data/vendor_finance_store.dart';
import '../../../team/presentation/screens/vendor_team_members_screen.dart';
import '../../../account/data/vendor_account_store.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:passwala_vendor/core/widgets/web_frame.dart';

/// SCREEN 26 – MAIN VENDOR DASHBOARD
/// Central landing hub adapting dynamically to Shop, Service, and Event vendors in Read-Only Preview mode.
class VendorMainDashboardScreen extends StatefulWidget {
  final VendorRegistrationDraft draft;

  const VendorMainDashboardScreen({super.key, required this.draft});

  @override
  State<VendorMainDashboardScreen> createState() =>
      _VendorMainDashboardScreenState();
}

class _VendorMainDashboardScreenState extends State<VendorMainDashboardScreen> {
  late VendorRegistrationDraft _draft;

  @override
  void initState() {
    super.initState();
    _draft = widget.draft;
    // Account and other screens read the same details from the store.
    VendorAccountStore.instance.updateDraft(_draft);
    VendorSync.instance.addListener(_onSync);
    VendorSync.instance.loadAll();
    VendorApi.instance.addListener(_checkGate);
    _refreshProfile();
  }

  /// The app opens Home with the saved profile; the server has the last word.
  Future<void> _refreshProfile() async {
    if (!VendorApi.instance.isLoggedIn) return;
    try {
      await VendorApi.instance.refreshProfile(); // tells _checkGate
    } on VendorApiException catch (e) {
      // Logged out elsewhere: back to the first page.
      if (e.status == 401 && mounted) openHomeOrNextStep(context);
    }
  }

  /// Leaves Home when the profile is no longer 100% and approved.
  void _checkGate() {
    final p = VendorApi.instance.profile;
    if (!mounted || p == null || p.canOpenHome) return;
    VendorApi.instance.removeListener(_checkGate);
    openDashboardFor(context, p);
  }

  @override
  void dispose() {
    VendorApi.instance.removeListener(_checkGate);
    VendorSync.instance.removeListener(_onSync);
    super.dispose();
  }

  void _onSync() {
    if (!mounted) return;
    final shop = VendorSync.instance.shop;
    final city = '${shop?['city'] ?? ''}';
    final cat = '${(shop?['category'] as Map?)?['name'] ?? ''}';
    setState(() {
      if (city.isNotEmpty && city != _draft.city) {
        _draft = _draft.copyWith(city: city);
      }
      if (cat.isNotEmpty && cat != _draft.businessCategory) {
        _draft = _draft.copyWith(businessCategory: cat);
      }
    });
  }

  Future<void> _refresh() => VendorSync.instance.loadAll();

  void _open(Widget page) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
    if (mounted) setState(() {});
  }

  void _navigateToCategoryDashboard() {
    openVendorTab(context, 1, _draft);
  }

  void _navigateToAccountScreen() async {
    openVendorTab(context, 4, _draft);
  }

  @override
  Widget build(BuildContext context) {
    final businessTitle = _draft.businessName.isNotEmpty
        ? _draft.businessName
        : 'Your Business';
    final categoryLabel =
        _draft.customBusinessCategory ?? _draft.businessCategory;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: ResponsiveLayout(
        padding: EdgeInsets.zero,
        scrollable: false,
        child: RefreshIndicator(
          onRefresh: _refresh,
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverToBoxAdapter(
                child: Column(
                  children: [
                    Padding(
                      padding: EdgeInsets.zero,
                      child: _DashboardHeader(
                        businessTitle: businessTitle,
                        subtitle: categoryLabel.isNotEmpty
                            ? [
                                categoryLabel,
                                _draft.city,
                              ].where((s) => s.isNotEmpty).join(' • ')
                            : [
                                _draft.vendorType.title,
                                _draft.city,
                              ].where((s) => s.isNotEmpty).join(' • '),
                        statusLabel: _statusLabel,
                        vendorIcon: _draft.vendorType.icon,
                        itemsLabel: _itemsLabel,
                        ordersToday:
                            '${VendorSync.instance.stats['ordersToday'] ?? 0}',
                        earnedToday: _rupees(
                          VendorSync.instance.stats['earnedToday'],
                        ),
                        itemsCount: '$_itemsCount',
                        onBell: () =>
                            _open(const VendorNotificationCenterScreen()),
                        onAvatar: _navigateToAccountScreen,
                      ),
                    ),
                  ],
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
                sliver: SliverList.list(
                  children: [
                    const VendorAccountsStrip(),
                    if (VendorSync.instance.lastError != null) ...[
                      _SyncProblem(
                        message: VendorSync.instance.lastError!,
                        onRetry: _refresh,
                      ),
                      const SizedBox(height: 14),
                    ],
                    _AddMainCard(
                      type: _draft.vendorType,
                      onTap: _openMainAdd,
                      done:
                          _draft.vendorType == VendorCategoryType.retailShop &&
                          VendorSync.instance.hasShop,
                    ),
                    const SizedBox(height: 14),
                    _PayCard(onTap: _openPay),
                    const SizedBox(height: 22),
                    Row(
                      children: [
                        Text(
                          'Manage',
                          style: GoogleFonts.poppins(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: VendorColors.primaryText,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Align(
                            alignment: Alignment.centerRight,
                            child: TextButton.icon(
                            onPressed: _navigateToCategoryDashboard,
                            iconAlignment: IconAlignment.end,
                            icon: const Icon(LucideIcons.arrowRight, size: 16),
                            label: Text(
                              '${_draft.vendorType.title} hub',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    _buildCategoryModules(),
                    const SizedBox(height: 24),
                    Text(
                      'Recent activity',
                      style: GoogleFonts.poppins(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: VendorColors.primaryText,
                      ),
                    ),
                    const SizedBox(height: 10),
                    ..._recentActivity(),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: VendorBottomNavigation(
        currentIndex: 0,
        onTabSelected: (index) async {
          await openVendorTab(context, index, _draft);
          if (mounted) {
            setState(() => _draft = VendorAccountStore.instance.activeDraft);
          }
        },
      ),
    );
  }

  String get _statusLabel {
    final s = VendorApi.instance.profile?.status;
    if (s == 'suspended') return 'Suspended';
    if (VendorSync.instance.loading) return 'Syncing...';
    return 'Live';
  }

  int get _itemsCount {
    switch (_draft.vendorType) {
      case VendorCategoryType.retailShop:
        return VendorCatalogStore.instance.totalCount;
      case VendorCategoryType.localServices:
        return VendorServiceStore.instance.totalCount;
      case VendorCategoryType.eventOrganizer:
        return VendorEventStore.instance.totalEventsCount;
    }
  }

  static String _rupees(dynamic v) {
    final n = v is num ? v : num.tryParse('${v ?? 0}') ?? 0;
    return n == n.roundToDouble()
        ? '₹${n.toInt()}'
        : '₹${n.toStringAsFixed(2)}';
  }

  /// Latest customer orders and bookings (any kind), newest first.
  List<Widget> _recentActivity() {
    final rows = vendorActivities(_draft);
    if (rows.isEmpty) {
      return const [
        DashboardEmptyState(
          icon: LucideIcons.chartNoAxesCombined,
          title: 'No activity yet',
          message: 'New orders and bookings from customers will show up here.',
        ),
      ];
    }
    return [
      for (final r in rows.take(5))
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Material(
            color: VendorColors.cardBg,
            borderRadius: BorderRadius.circular(16),
            child: ListTile(
              onTap: () => _open(r.page()),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: const BorderSide(color: VendorColors.border),
              ),
              leading: Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: VendorColors.lightOrange,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  r.icon,
                  color: VendorColors.primaryOrange,
                  size: 20,
                ),
              ),
              title: Text(
                r.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.poppins(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              subtitle: Text(
                [r.sub, r.amount].where((s) => s.isNotEmpty).join(' • '),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.poppins(
                  fontSize: 11.5,
                  color: VendorColors.secondaryText,
                ),
              ),
              trailing: const Icon(LucideIcons.chevronRight),
            ),
          ),
        ),
    ];
  }

  void _openMainAdd() async {
    final Widget page;
    switch (_draft.vendorType) {
      case VendorCategoryType.retailShop:
        page = const VendorShopSetupScreen();
      case VendorCategoryType.localServices:
        page = VendorAddServiceScreen(draft: _draft);
      case VendorCategoryType.eventOrganizer:
        page = VendorCreateEventScreen(draft: _draft);
    }
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
    if (mounted) setState(() {});
  }

  String get _itemsLabel {
    switch (_draft.vendorType) {
      case VendorCategoryType.retailShop:
        return 'Products';
      case VendorCategoryType.localServices:
        return 'Services';
      case VendorCategoryType.eventOrganizer:
        return 'Events';
    }
  }

  void _openPay() => openVendorTab(context, 2, _draft);

  Widget _buildCategoryModules() {
    final List<_Module> modules;
    switch (_draft.vendorType) {
      case VendorCategoryType.retailShop:
        modules = [
          _Module(
            'Products',
            'Catalog & prices',
            LucideIcons.shoppingBasket,
            _navigateToCategoryDashboard,
          ),
          _Module(
            'Stock',
            'What is in store',
            Icons.inventory_rounded,
            () => _open(VendorInventoryScreen(draft: _draft)),
          ),
          _Module(
            'Orders',
            'Pickup & delivery',
            LucideIcons.receipt,
            () => _open(VendorOrdersScreen(draft: _draft)),
          ),
          _Module(
            'Team',
            'Your staff',
            LucideIcons.users,
            () => _open(const VendorTeamMembersScreen()),
          ),
        ];
      case VendorCategoryType.localServices:
        modules = [
          _Module(
            'Services',
            'Packages & rates',
            LucideIcons.hammer,
            _navigateToCategoryDashboard,
          ),
          _Module(
            'Bookings',
            'Customer visits',
            LucideIcons.calendarCheck,
            () => _open(VendorAppointmentsScreen(draft: _draft)),
          ),
          _Module(
            'Time slots',
            'When you work',
            LucideIcons.clock,
            () => _open(VendorServiceAvailabilityScreen(draft: _draft)),
          ),
          _Module(
            'Team',
            'Your staff',
            LucideIcons.users,
            () => _open(const VendorTeamMembersScreen()),
          ),
        ];
      case VendorCategoryType.eventOrganizer:
        modules = [
          _Module(
            'Events',
            'Your listings',
            LucideIcons.partyPopper,
            _navigateToCategoryDashboard,
          ),
          _Module(
            'Tickets',
            'Who booked',
            LucideIcons.ticket,
            () => _open(VendorTicketOrdersScreen(draft: _draft)),
          ),
          _Module(
            'Scan tickets',
            'Entry by QR code',
            LucideIcons.scanLine,
            () => _open(const VendorTicketScanScreen()),
          ),
          _Module(
            'Team',
            'Your staff',
            LucideIcons.users,
            () => _open(const VendorTeamMembersScreen()),
          ),
        ];
    }
    Widget pair(int a) => SizedBox(
      height: 132,
      child: Row(
        children: [
          Expanded(
            child: FadeSlideIn(
              index: a,
              child: Tilt3D(
                child: _ModuleTile(module: modules[a], highlight: a == 0),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: FadeSlideIn(
              index: a + 1,
              child: Tilt3D(child: _ModuleTile(module: modules[a + 1])),
            ),
          ),
        ],
      ),
    );
    if (isSite(context)) {
      return Row(
        children: [
          Expanded(child: pair(0)),
          const SizedBox(width: 12),
          Expanded(child: pair(2)),
        ],
      );
    }
    return Column(
      children: [
        pair(0),
        const SizedBox(height: 12),
        pair(2),
      ],
    );
  }
}

class _Module {
  final String title;
  final String subtitle;
  final IconData icon;
  final VoidCallback onTap;

  const _Module(this.title, this.subtitle, this.icon, this.onTap);
}

class _ModuleTile extends StatelessWidget {
  final _Module module;
  final bool highlight;

  const _ModuleTile({required this.module, this.highlight = false});

  @override
  Widget build(BuildContext context) {
    const fg = VendorColors.primaryText;
    return Material(
      color: highlight ? null : VendorColors.cardBg,
      borderRadius: BorderRadius.circular(20),
      child: Ink(
        decoration: BoxDecoration(
          gradient: highlight ? VendorColors.primaryGradient : null,
          borderRadius: BorderRadius.circular(20),
          border: highlight ? null : Border.all(color: VendorColors.border),
        ),
        child: InkWell(
          onTap: module.onTap,
          borderRadius: BorderRadius.circular(20),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Glossy3DIcon(
                  icon: module.icon,
                  size: 40,
                  float: true,
                  colors: highlight
                      ? const [
                          VendorColors.secondaryOrange,
                          VendorColors.primaryOrange,
                        ]
                      : const [
                          VendorColors.primaryOrange,
                          VendorColors.primaryOrange,
                        ],
                  iconColor: VendorColors.onAction,
                ),
                const Spacer(),
                Text(
                  module.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.poppins(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: fg,
                  ),
                ),
                Text(
                  module.subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.poppins(
                    fontSize: 11.5,
                    color: highlight
                        ? VendorColors.secondaryText
                        : VendorColors.secondaryText,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Orange header: brand, greeting, business, status and today's numbers.
class _DashboardHeader extends StatelessWidget {
  final String businessTitle;
  final String subtitle;
  final String statusLabel;
  final IconData vendorIcon;
  final String itemsLabel;
  final String ordersToday;
  final String earnedToday;
  final String itemsCount;
  final VoidCallback onBell;
  final VoidCallback onAvatar;

  const _DashboardHeader({
    required this.businessTitle,
    required this.subtitle,
    required this.statusLabel,
    required this.vendorIcon,
    required this.itemsLabel,
    required this.ordersToday,
    required this.earnedToday,
    required this.itemsCount,
    required this.onBell,
    required this.onAvatar,
  });

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.of(context).padding.top;
    return ClipPath(
      clipper: const ScallopClipper(scallop: 40, depth: 14),
      child: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [VendorColors.violetSoft, VendorColors.violetDeep],
          ),
        ),
        child: Stack(
          children: [
            // Big faint "P" mark for a branded, unique look.
            Positioned(
              right: -40,
              top: top + 10,
              child: Opacity(opacity: 0.10, child: ShopMarkGlyph(size: 210)),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(20, top + 12, 12, 34),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      if (!isSite(context)) const PasswalaMark(
                        size: 38,
                        inverted: true,
                        shadow: false,
                      ),
                      const SizedBox(width: 10),
                      if (!isSite(context)) const Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: PasswalaWordmark(
                            fontSize: 17,
                            onOrange: true,
                            stacked: false,
                          ),
                        ),
                      ),
                      const Spacer(),
                      _HeaderButton(icon: LucideIcons.bell, onTap: onBell),
                      _HeaderButton(icon: LucideIcons.user, onTap: onAvatar),
                    ],
                  ),
                  const SizedBox(height: 22),
                  Text(
                    'Namaste,',
                    style: GoogleFonts.poppins(
                      fontSize: 13.5,
                      color: VendorColors.secondaryText,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: Text(
                      businessTitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.poppins(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        height: 1.2,
                        color: VendorColors.primaryText,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Icon(
                        vendorIcon,
                        size: 14,
                        color: VendorColors.primaryText,
                      ),
                      const SizedBox(width: 5),
                      Flexible(
                        child: Text(
                          subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            color: VendorColors.secondaryText,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: VendorColors.cardBg,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          statusLabel,
                          style: GoogleFonts.poppins(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: VendorColors.primaryOrange,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: Row(
                      children: [
                        _Stat(
                          icon: LucideIcons.shoppingBag,
                          value: ordersToday,
                          label: 'Orders today',
                        ),
                        const SizedBox(width: 10),
                        _Stat(
                          icon: LucideIcons.indianRupee,
                          value: earnedToday,
                          label: 'Earned today',
                        ),
                        const SizedBox(width: 10),
                        _Stat(
                          icon: LucideIcons.layoutGrid,
                          value: itemsCount,
                          label: itemsLabel,
                        ),
                      ],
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

class _HeaderButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;

  const _HeaderButton({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 6),
      child: Material(
        color: Colors.white.withValues(alpha: 0.18),
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Icon(icon, color: VendorColors.primaryText, size: 21),
          ),
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  final IconData icon;
  final String value;
  final String label;

  const _Stat({required this.icon, required this.value, required this.label});

  /// A whole number (maybe with a rupee sign) counts up; anything else shows as is.
  Widget _statValue(BuildContext context) {
    final style = GoogleFonts.poppins(
      fontSize: 17,
      fontWeight: FontWeight.w800,
      color: VendorColors.primaryText,
    );
    final m = RegExp(r'^(\D*)([\d,]+)(\D*)$').firstMatch(value);
    if (m == null) return Text(value, style: style);
    final target = double.tryParse(m.group(2)!.replaceAll(',', ''));
    if (target == null) return Text(value, style: style);
    final grouped = m.group(2)!.contains(',');
    return CountUp(
      value: target,
      builder: (context, v) {
        var digits = v.round().toString();
        if (grouped) {
          digits = digits.replaceAllMapped(
            RegExp(r'\B(?=(\d{3})+(?!\d))'),
            (_) => ',',
          );
        }
        return Text('${m.group(1)}$digits${m.group(3)}', style: style);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.16),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 16, color: VendorColors.primaryText),
            const SizedBox(height: 6),
            _statValue(context),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.poppins(
                fontSize: 10.5,
                color: VendorColors.secondaryText,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Big "Add your shop / Add a service / Create an event" card.
class _AddMainCard extends StatelessWidget {
  final VendorCategoryType type;
  final VoidCallback onTap;

  /// The shop is already added: the card edits it instead.
  final bool done;

  const _AddMainCard({
    required this.type,
    required this.onTap,
    this.done = false,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: VendorColors.raised,
      borderRadius: BorderRadius.circular(22),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Stack(
          children: [
            Positioned(
              right: 0,
              top: 0,
              bottom: 0,
              width: 92, // stays clear of the text
              child: ShaderMask(
                blendMode: BlendMode.dstIn,
                shaderCallback: (r) => const LinearGradient(
                  colors: [Colors.transparent, Colors.black],
                  stops: [0.4, 1],
                ).createShader(r),
                child: SceneArt(sceneOf(type)),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Container(
                    width: 54,
                    height: 54,
                    decoration: BoxDecoration(
                      gradient: VendorColors.primaryGradient,
                      borderRadius: BorderRadius.circular(17),
                    ),
                    child: Icon(
                      done ? LucideIcons.store : LucideIcons.plus,
                      color: VendorColors.primaryText,
                      size: 30,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          done ? 'Your shop' : type.addLabel,
                          style: GoogleFonts.poppins(
                            fontSize: 16.5,
                            fontWeight: FontWeight.w700,
                            color: VendorColors.primaryText,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          done
                              ? 'Edit details, timings and photo. Then add products.'
                              : type.addHint,
                          style: GoogleFonts.poppins(
                            fontSize: 11.5,
                            height: 1.35,
                            color: VendorColors.secondaryText,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    width: 34,
                    height: 34,
                    decoration: const BoxDecoration(
                      color: VendorColors.glow,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      LucideIcons.arrowRight,
                      size: 18,
                      color: VendorColors.onPrimary,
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

/// Passwala Pay on Home: the balance and a way in.
class _PayCard extends StatelessWidget {
  final VoidCallback onTap;
  const _PayCard({required this.onTap});

  @override
  Widget build(BuildContext context) {
    final balance = VendorFinanceStore.instance.serverBalance;
    return Material(
      key: const Key('home-pay'),
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(22),
      clipBehavior: Clip.antiAlias,
      child: Ink(
        decoration: const BoxDecoration(gradient: VendorColors.payGradient),
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                const Icon(
                  LucideIcons.wallet,
                  color: VendorColors.primaryOrange,
                  size: 28,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Passwala Pay',
                        style: GoogleFonts.poppins(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: VendorColors.secondaryText,
                        ),
                      ),
                      Text(
                        balance == null
                            ? '₹ --'
                            : '₹${balance.toStringAsFixed(2)}',
                        style: GoogleFonts.poppins(
                          fontSize: 21,
                          fontWeight: FontWeight.w800,
                          color: VendorColors.primaryText,
                        ),
                      ),
                    ],
                  ),
                ),
                Text(
                  'View',
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: VendorColors.primaryOrange,
                  ),
                ),
                const Icon(
                  LucideIcons.chevronRight,
                  size: 18,
                  color: VendorColors.primaryOrange,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Shown when the server could not be reached.
class _SyncProblem extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _SyncProblem({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
      decoration: BoxDecoration(
        color: const PassColor(0xFFFDEAEA, 0xFF391B1B),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const PassColor(0xFFF2C4C6, 0xFF573234)),
      ),
      child: Row(
        children: [
          const Icon(
            LucideIcons.cloudOff,
            color: PassColor(0xFFC2343C, 0xFFDF868B),
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: GoogleFonts.poppins(
                fontSize: 12,
                color: const PassColor(0xFFC2343C, 0xFFDF868B),
              ),
            ),
          ),
          TextButton(onPressed: onRetry, child: const Text('Retry')),
        ],
      ),
    );
  }
}
