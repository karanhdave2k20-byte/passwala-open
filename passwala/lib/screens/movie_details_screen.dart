import '../widgets/depth3d.dart';
import '../widgets/motion.dart';
import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import '../i18n/app_i18n.dart';
import 'package:passwala/theme/pass_fonts.dart';
import '../constants/app_colors.dart';
import '../controllers/saved_items_controller.dart';
import '../models/movie_model.dart';
import 'movie_showtimes_screen.dart';
import '../widgets/app_bottom_nav.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Passwala – Screen 48: Movie Details Screen
///
/// Features:
/// 1. Movie Poster / Branded Vector Placeholder
/// 2. Title, Genre Badge & Language details
/// 3. Synopsis & Overview
/// 4. Release Date, Duration, and Certification (Rendered strictly when genuine)
/// 5. Cast & Director Information (Rendered strictly when genuine; else pending notice)
/// 6. Favourite & Share Preview Actions
/// 7. Report Movie Option (Bottom sheet modal)
/// 8. CTA: "Find Theatres & Showtimes" navigates to Screen 49 (MovieShowtimesScreen)
/// 9. Responsive Desktop Wrapper (> 600px)
class MovieDetailsScreen extends StatefulWidget {
  final MovieModel movie;
  final String location;

  const MovieDetailsScreen({
    super.key,
    required this.movie,
    required this.location,
  });

  @override
  State<MovieDetailsScreen> createState() => _MovieDetailsScreenState();
}

class _MovieDetailsScreenState extends State<MovieDetailsScreen> {
  late bool _isFavourite;

  @override
  void initState() {
    super.initState();
    _isFavourite =
        SavedItemsController.instance.isMovieSaved(widget.movie.id) ||
        widget.movie.isFavourite;
  }

  void _toggleFavourite() {
    SavedItemsController.instance.toggleMovie(widget.movie);
    setState(
      () => _isFavourite = SavedItemsController.instance.isMovieSaved(
        widget.movie.id,
      ),
    );
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          _isFavourite
              ? 'Movie added to watchlist.'
              : 'Movie removed from watchlist.',
          style: GoogleFonts.poppins(fontSize: 12.5),
        ),
        backgroundColor: AppColors.action,
        duration: const Duration(seconds: 1),
      ),
    );
  }

  void _shareMovie() {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Movie link copied to clipboard. (Frontend share preview)',
          style: GoogleFonts.poppins(fontSize: 12.5),
        ),
        backgroundColor: AppColors.action,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _showReportSheet() {
    final reasons = [
      'Incorrect release date or details',
      'Inappropriate synopsis or imagery',
      'Misleading certification rating',
      'Movie no longer screening in theatres',
      'Duplicate listing',
    ];
    String? selectedReason;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (context, setSheetState) {
          return Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Report Movie Listing',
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
                Text(
                  'Help maintain verified and accurate entertainment details on Passwala.',
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 16),
                ...reasons.map((r) {
                  final isChosen = selectedReason == r;
                  return InkWell(
                    onTap: () => setSheetState(() => selectedReason = r),
                    borderRadius: BorderRadius.circular(10),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Row(
                        children: [
                          Icon(
                            isChosen
                                ? Icons.radio_button_checked_rounded
                                : Icons.radio_button_off_rounded,
                            size: 20,
                            color: isChosen
                                ? AppColors.primary
                                : AppColors.textMuted,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              r,
                              style: GoogleFonts.poppins(
                                fontSize: 13.5,
                                fontWeight: isChosen
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    onPressed: selectedReason == null
                        ? null
                        : () {
                            Navigator.pop(ctx);
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  'Report submitted in preview mode. Content moderation will activate after backend integration.',
                                  style: GoogleFonts.poppins(fontSize: 12.5),
                                ),
                                backgroundColor: AppColors.action,
                                duration: const Duration(seconds: 3),
                              ),
                            );
                          },
                    style: ElevatedButton.styleFrom(
                      shadowColor: const Color(0x14000000),
                      elevation: 4,
                      backgroundColor: AppColors.error,
                      disabledBackgroundColor: AppColors.border,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: Text(
                      'Submit Report',
                      style: GoogleFonts.poppins(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  void _navigateToShowtimes() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => MovieShowtimesScreen(
          movie: widget.movie,
          location: widget.location,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final mediaQuery = MediaQuery.of(context);
    final isDesktop = mediaQuery.size.width > 600;

    Widget body = Scaffold(
      bottomNavigationBar: const AppBottomNav(current: AppTab.explore, followOrigin: true),
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,

        title: Text(
          'Movie Details',
          style: GoogleFonts.poppins(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: AppColors.textPrimary,
            letterSpacing: -0.3,
          ),
        ),
        actions: [
          IconButton(
            icon: HeartBurst(active: _isFavourite, child: Icon(
              _isFavourite
                  ? Icons.favorite_rounded
                  : Icons.favorite_border_rounded,
              color: _isFavourite ? AppColors.primary : AppColors.textPrimary,
            )),
            tooltip: tr('Watchlist'),
            onPressed: _toggleFavourite,
          ),
          IconButton(
            icon: const Icon(
              LucideIcons.share2,
              color: AppColors.textPrimary,
            ),
            tooltip: tr('Share'),
            onPressed: _shareMovie,
          ),
          IconButton(
            icon: const Icon(
              LucideIcons.flag,
              color: AppColors.textSecondary,
            ),
            tooltip: tr('Report'),
            onPressed: _showReportSheet,
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 12,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildCoverPosterSection(),
                    const SizedBox(height: 16),
                    _buildTitleAndBadgeSection(),
                    const SizedBox(height: 16),
                    _buildSpecsRow(),
                    const SizedBox(height: 16),
                    _buildSynopsisSection(),
                    const SizedBox(height: 16),
                    _buildCastAndCrewSection(),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
            _buildBottomActionBar(),
          ],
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

  // 1. COVER POSTER
  Widget _buildCoverPosterSection() {
    return ClipRRect(
      borderRadius: BorderRadius.circular(22),
      child: Container(
        height: 220,
        width: double.infinity,
        color: AppColors.lightBg,
        child: widget.movie.bannerUrl != null || widget.movie.posterUrl != null
            ? PassNetImage(
                widget.movie.bannerUrl ?? widget.movie.posterUrl!,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) =>
                    _buildPosterPlaceholder(),
              )
            : _buildPosterPlaceholder(),
      ),
    );
  }

  Widget _buildPosterPlaceholder() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: const BoxDecoration(
              color: AppColors.lightOrange,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              LucideIcons.clapperboard,
              size: 40,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            widget.movie.genre,
            style: GoogleFonts.poppins(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: AppColors.primary,
            ),
          ),
        ],
      ),
    );
  }

  // 2. TITLE & BADGE
  Widget _buildTitleAndBadgeSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.lightOrange,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                widget.movie.genre,
                style: GoogleFonts.poppins(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primary,
                ),
              ),
            ),
            if (widget.movie.language != null) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.lightBg,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppColors.border),
                ),
                child: Text(
                  widget.movie.language!,
                  style: GoogleFonts.poppins(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            ],
            const Spacer(),
            if (widget.movie.rating != null) ...[
              const Icon(
                Icons.star_rounded,
                size: 18,
                color: Color(0xFFF2A516),
              ),
              const SizedBox(width: 4),
              Text(
                widget.movie.rating!.toStringAsFixed(1),
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 10),
        Text(
          widget.movie.title,
          style: GoogleFonts.poppins(
            fontSize: 22,
            fontWeight: FontWeight.w800,
            color: AppColors.textPrimary,
            height: 1.25,
          ),
        ),
      ],
    );
  }

  // 3. SPECS ROW (Certification, Duration, Release Date)
  Widget _buildSpecsRow() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.lightBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _buildSpecItem(
            'Certification',
            widget.movie.certification ?? 'To be certified',
            LucideIcons.shieldCheck,
          ),
          Container(width: 1, height: 28, color: AppColors.border),
          _buildSpecItem(
            'Duration',
            widget.movie.duration ?? 'Runtime TBD',
            LucideIcons.clock,
          ),
          Container(width: 1, height: 28, color: AppColors.border),
          _buildSpecItem(
            'Release',
            widget.movie.releaseDate != null
                ? '${widget.movie.releaseDate!.day}/${widget.movie.releaseDate!.month}/${widget.movie.releaseDate!.year}'
                : 'Schedule TBD',
            LucideIcons.calendar,
          ),
        ],
      ),
    );
  }

  Widget _buildSpecItem(String label, String value, IconData icon) {
    return Column(
      children: [
        Icon(icon, size: 16, color: AppColors.primary),
        const SizedBox(height: 4),
        Text(
          value,
          style: GoogleFonts.poppins(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
        ),
        Text(
          label,
          style: GoogleFonts.poppins(
            fontSize: 10,
            color: AppColors.textSecondary,
          ),
        ),
      ],
    );
  }

  // 4. SYNOPSIS
  Widget _buildSynopsisSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Synopsis',
          style: GoogleFonts.poppins(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          widget.movie.description,
          style: GoogleFonts.poppins(
            fontSize: 14,
            color: AppColors.textPrimary,
            height: 1.5,
          ),
        ),
      ],
    );
  }

  // 5. CAST & CREW
  Widget _buildCastAndCrewSection() {
    final hasCast = widget.movie.cast.isNotEmpty;
    final hasDirector =
        widget.movie.director != null && widget.movie.director!.isNotEmpty;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Cast & Crew',
            style: GoogleFonts.poppins(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 10),
          if (hasDirector) ...[
            Row(
              children: [
                Text(
                  'Director: ',
                  style: GoogleFonts.poppins(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                Text(
                  widget.movie.director!,
                  style: GoogleFonts.poppins(
                    fontSize: 12.5,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
          ],
          if (hasCast) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Starring: ',
                  style: GoogleFonts.poppins(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                Expanded(
                  child: Text(
                    widget.movie.cast.join(', '),
                    style: GoogleFonts.poppins(
                      fontSize: 12.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ] else if (!hasDirector) ...[
            Text(
              'Cast and director information will appear when provided by cinema distributors.',
              style: GoogleFonts.poppins(
                fontSize: 12,
                color: AppColors.textSecondary,
                height: 1.35,
              ),
            ),
          ],
        ],
      ),
    );
  }

  // 6. BOTTOM ACTION BAR
  Widget _buildBottomActionBar() {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(
          top: BorderSide(color: AppColors.borderLight, width: 1.2),
        ),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          width: double.infinity,
          height: 52,
          child: ElevatedButton(
            onPressed: _navigateToShowtimes,
            style: ElevatedButton.styleFrom(
              shadowColor: const Color(0x14000000),
              backgroundColor: AppColors.action,
              elevation: 4,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  'Find Theatres & Showtimes',
                  style: GoogleFonts.poppins(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: AppColors.onAction,
                  ),
                ),
                const SizedBox(width: 8),
                const Icon(
                  LucideIcons.arrowRight,
                  size: 18,
                  color: AppColors.onAction,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
