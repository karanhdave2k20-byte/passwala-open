import 'package:passwala/theme/pass_theme.dart';
import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import '../i18n/app_i18n.dart';
import 'package:passwala/theme/pass_fonts.dart';
import '../constants/app_colors.dart';
import '../models/community_post_model.dart';
import '../widgets/app_bottom_nav.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Passwala – Screen 39: Community Profile Screen
///
/// Features:
/// 1. Profile Avatar & Guest State (Default guest state when no genuine user is signed in)
/// 2. User Name (Displays only when genuine user info exists; else "Community Resident")
/// 3. Location Indicator
/// 4. Community Introduction / Bio
/// 5. Three Segmented Tabs:
///    - My Posts (Honest empty state)
///    - My Comments (Honest empty state)
///    - Saved Posts (Honest empty state)
/// 6. Community Contribution Metrics (Only displayed when genuine data exists)
/// 7. Edit Profile UI (Frontend-only sheet to edit local bio & name)
/// 8. Responsive Desktop Wrapper (> 600px)
class CommunityProfileScreen extends StatefulWidget {
  final CommunityProfileModel? profile;
  final String location;

  const CommunityProfileScreen({
    super.key,
    this.profile,
    required this.location,
  });

  @override
  State<CommunityProfileScreen> createState() => _CommunityProfileScreenState();
}

class _CommunityProfileScreenState extends State<CommunityProfileScreen> {
  late CommunityProfileModel _profile;
  int _selectedTab = 0; // 0: Posts, 1: Comments, 2: Saved

  // Frontend memory lists for the active session (empty by default: no fake data)
  final List<CommunityPostModel> _myPosts = [];
  final List<CommunityCommentModel> _myComments = [];
  final List<CommunityPostModel> _savedPosts = [];

  @override
  void initState() {
    super.initState();
    _profile =
        widget.profile ??
        CommunityProfileModel(
          name: null, // Guest state
          bio:
              'Passwala verified resident. Passionate about neighbourhood safety and local initiatives.',
          location: widget.location,
        );
  }

  void _showEditProfileSheet() {
    final nameCtrl = TextEditingController(text: _profile.name ?? '');
    final bioCtrl = TextEditingController(text: _profile.bio ?? '');

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
          24,
          24,
          24,
          MediaQuery.of(ctx).viewInsets.bottom + 24,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Edit Community Profile',
                  style: GoogleFonts.poppins(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
                IconButton(
                  icon: const Icon(
                    LucideIcons.x,
                    color: AppColors.textSecondary,
                  ),
                  onPressed: () => Navigator.pop(ctx),
                ),
              ],
            ),
            const SizedBox(height: 16),
            TextField(
              controller: nameCtrl,
              decoration: InputDecoration(
                labelText: 'Display Name',
                labelStyle: GoogleFonts.poppins(
                  fontSize: 13,
                  color: AppColors.textSecondary,
                ),
                hintText: 'e.g. Resident / Your Name',
                filled: true,
                fillColor: AppColors.inputBg,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: bioCtrl,
              maxLines: 3,
              decoration: InputDecoration(
                labelText: 'Community Bio / Introduction',
                labelStyle: GoogleFonts.poppins(
                  fontSize: 13,
                  color: AppColors.textSecondary,
                ),
                hintText: 'Share a brief intro with your neighbours...',
                filled: true,
                fillColor: AppColors.inputBg,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton(
                onPressed: () {
                  setState(() {
                    _profile = _profile.copyWith(
                      name: nameCtrl.text.trim().isNotEmpty
                          ? nameCtrl.text.trim()
                          : null,
                      bio: bioCtrl.text.trim().isNotEmpty
                          ? bioCtrl.text.trim()
                          : null,
                    );
                  });
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        'Profile updated in frontend preview. Backend persistence pending.',
                        style: GoogleFonts.poppins(fontSize: 12.5),
                      ),
                      backgroundColor: AppColors.action,
                    ),
                  );
                },
                style: ElevatedButton.styleFrom(
                  shadowColor: const Color(0x14000000),
                  elevation: 4,
                  backgroundColor: AppColors.action,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: Text(
                  'Save Profile',
                  style: GoogleFonts.poppins(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppColors.onAction,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final mediaQuery = MediaQuery.of(context);
    final isDesktop = mediaQuery.size.width > 600;

    Widget body = Scaffold(
      bottomNavigationBar: const AppBottomNav(current: AppTab.profile),
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,

        title: Text(
          'Community Profile',
          style: GoogleFonts.poppins(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: AppColors.textPrimary,
            letterSpacing: -0.3,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(LucideIcons.pencil, color: AppColors.primary),
            tooltip: tr('Edit Profile'),
            onPressed: _showEditProfileSheet,
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildProfileCard(),
              const SizedBox(height: 16),
              if (!_profile.isGuest && _profile.postsCount != null) ...[
                _buildMetricsSection(),
                const SizedBox(height: 16),
              ],
              _buildSegmentedTabSelector(),
              const SizedBox(height: 16),
              _buildSelectedTabContent(),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );

    if (!isDesktop) return body;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Center(
        child: Container(
          width: 410,
          height: 870,
          margin: const EdgeInsets.symmetric(vertical: 24),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(38),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.08),
                blurRadius: 36,
                offset: const Offset(0, 16),
              ),
            ],
            border: Border.all(color: AppColors.border, width: 8),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(30),
            child: body,
          ),
        ),
      ),
    );
  }

  // 1. PROFILE HEADER CARD
  Widget _buildProfileCard() {
    final displayName = _profile.name ?? 'Neighbourhood Resident';
    final isGuest = _profile.isGuest;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.lightBg,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: const BoxDecoration(
                  color: AppColors.lightOrange,
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: Icon(
                    isGuest
                        ? LucideIcons.user
                        : LucideIcons.user,
                    color: AppColors.primary,
                    size: 34,
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            displayName,
                            style: GoogleFonts.poppins(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: isGuest
                                ? AppColors.indicatorInactive
                                : const PassColor(0xFFE2F5EC, 0xFF21332B),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            isGuest ? 'Guest' : 'Verified',
                            style: GoogleFonts.poppins(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: isGuest
                                  ? AppColors.textSecondary
                                  : const PassColor(0xFF0A7480, 0xFF79E0EC),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        const Icon(
                          LucideIcons.mapPin,
                          size: 14,
                          color: AppColors.primary,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          widget.location,
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (_profile.bio != null) ...[
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.border),
              ),
              child: Text(
                _profile.bio!,
                style: GoogleFonts.poppins(
                  fontSize: 12.5,
                  color: AppColors.textSecondary,
                  height: 1.4,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  // 2. METRICS SECTION (Only when genuine counts exist)
  Widget _buildMetricsSection() {
    return Row(
      children: [
        _buildMetricItem('Posts', '${_profile.postsCount ?? 0}'),
        const SizedBox(width: 10),
        _buildMetricItem('Comments', '${_profile.commentsCount ?? 0}'),
        const SizedBox(width: 10),
        _buildMetricItem('Helped', '${_profile.helpedCount ?? 0}'),
      ],
    );
  }

  Widget _buildMetricItem(String label, String value) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: GoogleFonts.poppins(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: GoogleFonts.poppins(
                fontSize: 11,
                color: AppColors.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // 3. SEGMENTED TAB SELECTOR
  Widget _buildSegmentedTabSelector() {
    final tabs = ['My Posts', 'My Comments', 'Saved Posts'];

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.lightBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: List.generate(tabs.length, (index) {
          final isSelected = _selectedTab == index;
          return Expanded(
            child: InkWell(
              onTap: () => setState(() => _selectedTab = index),
              borderRadius: BorderRadius.circular(12),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(
                  color: isSelected ? AppColors.surface : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: isSelected
                      ? [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.05),
                            blurRadius: 6,
                            offset: const Offset(0, 2),
                          ),
                        ]
                      : null,
                ),
                child: Center(
                  child: Text(
                    tabs[index],
                    style: GoogleFonts.poppins(
                      fontSize: 12.5,
                      fontWeight: isSelected
                          ? FontWeight.w700
                          : FontWeight.w500,
                      color: isSelected
                          ? AppColors.primary
                          : AppColors.textSecondary,
                    ),
                  ),
                ),
              ),
            ),
          );
        }),
      ),
    );
  }

  // 4. SELECTED TAB CONTENT
  Widget _buildSelectedTabContent() {
    if (_selectedTab == 0) {
      if (_myPosts.isEmpty) {
        return _buildSectionEmptyState(
          icon: Icons.post_add_rounded,
          title: 'No Posts Created',
          subtitle:
              'You haven\'t published any neighbourhood posts yet. Start a discussion or ask for recommendations!',
        );
      }
      return Column(
        children: _myPosts.map((p) => ListTile(title: Text(p.title))).toList(),
      );
    } else if (_selectedTab == 1) {
      if (_myComments.isEmpty) {
        return _buildSectionEmptyState(
          icon: LucideIcons.messageCircle,
          title: 'No Comments Made',
          subtitle:
              'You haven\'t commented on any community discussions yet. Join conversations happening near you!',
        );
      }
      return Column(
        children: _myComments
            .map((c) => ListTile(title: Text(c.content)))
            .toList(),
      );
    } else {
      if (_savedPosts.isEmpty) {
        return _buildSectionEmptyState(
          icon: Icons.bookmark_border_rounded,
          title: 'No Saved Posts',
          subtitle:
              'Save important community notices, vendor recommendations, or event posts for quick access later.',
        );
      }
      return Column(
        children: _savedPosts
            .map((p) => ListTile(title: Text(p.title)))
            .toList(),
      );
    }
  }

  Widget _buildSectionEmptyState({
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: const BoxDecoration(
              color: AppColors.lightOrange,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 28, color: AppColors.primary),
          ),
          const SizedBox(height: 14),
          Text(
            title,
            style: GoogleFonts.poppins(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: GoogleFonts.poppins(
              fontSize: 12,
              color: AppColors.textSecondary,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }
}
