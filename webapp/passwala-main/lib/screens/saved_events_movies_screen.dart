import 'package:passwala/theme/pass_theme.dart';
import 'package:passwala/constants/app_colors.dart';
import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import '../widgets/pass_toon.dart';
import '../i18n/app_i18n.dart';
import 'package:passwala/theme/pass_fonts.dart';
import '../constants/feature_flags.dart';
import '../controllers/saved_items_controller.dart';
import '../models/event_model.dart';
import '../models/movie_model.dart';
import 'event_details_screen.dart';
import 'events_home_screen.dart';
import 'movie_details_screen.dart';
import 'movies_home_screen.dart';
import '../widgets/app_bottom_nav.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class SavedEventsMoviesScreen extends StatefulWidget {
  final int initialTabIndex; // 0: Events, 1: Movies
  final List<EventModel>? initialEvents;
  final List<MovieModel>? initialMovies;

  const SavedEventsMoviesScreen({
    super.key,
    this.initialTabIndex = 0,
    this.initialEvents,
    this.initialMovies,
  });

  @override
  State<SavedEventsMoviesScreen> createState() =>
      _SavedEventsMoviesScreenState();
}

class _SavedEventsMoviesScreenState extends State<SavedEventsMoviesScreen> {
  late int _selectedTab; // 0 = Events, 1 = Movies
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  String _sortBy = 'Recently Saved'; // 'Recently Saved', 'Name A–Z'

  late List<EventModel> _localEvents;
  late List<MovieModel> _localMovies;

  @override
  void initState() {
    super.initState();
    _selectedTab = FeatureFlags.showMovies ? widget.initialTabIndex : 0;
    if (widget.initialEvents != null) {
      _localEvents = List.from(widget.initialEvents!);
    } else {
      _localEvents = List.from(SavedItemsController.instance.savedEvents);
    }
    if (widget.initialMovies != null) {
      _localMovies = List.from(widget.initialMovies!);
    } else {
      _localMovies = List.from(SavedItemsController.instance.savedMovies);
    }
    SavedItemsController.instance.addListener(_onControllerUpdated);
  }

  void _onControllerUpdated() {
    if (mounted) {
      setState(() {
        if (widget.initialEvents == null) {
          _localEvents = List.from(SavedItemsController.instance.savedEvents);
        }
        if (widget.initialMovies == null) {
          _localMovies = List.from(SavedItemsController.instance.savedMovies);
        }
      });
    }
  }

  @override
  void dispose() {
    SavedItemsController.instance.removeListener(_onControllerUpdated);
    _searchController.dispose();
    super.dispose();
  }

  void _removeEvent(EventModel event) {
    if (event.id == null) return;
    setState(() {
      _localEvents.removeWhere((e) => e.id == event.id);
    });
    SavedItemsController.instance.removeEvent(event.id!);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Removed "${event.title}" from saved events.',
          style: GoogleFonts.poppins(fontSize: 12.5),
        ),
        backgroundColor: AppColors.action,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _removeMovie(MovieModel movie) {
    if (movie.id == null) return;
    setState(() {
      _localMovies.removeWhere((m) => m.id == movie.id);
    });
    SavedItemsController.instance.removeMovie(movie.id!);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Removed "${movie.title}" from saved movies.',
          style: GoogleFonts.poppins(fontSize: 12.5),
        ),
        backgroundColor: AppColors.action,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _confirmClearCurrentSection() {
    final sectionName = _selectedTab == 0 ? 'Events' : 'Movies';
    final hasItems = _selectedTab == 0
        ? _localEvents.isNotEmpty
        : _localMovies.isNotEmpty;
    if (!hasItems) return;

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          'Clear Saved $sectionName?',
          style: GoogleFonts.poppins(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
        ),
        content: Text(
          'Are you sure you want to remove all saved $sectionName?',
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
            onPressed: () {
              Navigator.pop(ctx);
              setState(() {
                if (_selectedTab == 0) {
                  _localEvents.clear();
                  SavedItemsController.instance.clearSection('events');
                } else {
                  _localMovies.clear();
                  SavedItemsController.instance.clearSection('movies');
                }
              });
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    'Saved $sectionName cleared from session.',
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
              'Clear All',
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

  List<EventModel> get _filteredEvents {
    var list = _localEvents.where((e) {
      final q = _searchQuery.trim().toLowerCase();
      if (q.isEmpty) return true;
      return e.title.toLowerCase().contains(q) ||
          e.category.toLowerCase().contains(q) ||
          (e.venue != null && e.venue!.toLowerCase().contains(q));
    }).toList();

    if (_sortBy == 'Name A–Z') {
      list.sort(
        (a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
      );
    }
    return list;
  }

  List<MovieModel> get _filteredMovies {
    var list = _localMovies.where((m) {
      final q = _searchQuery.trim().toLowerCase();
      if (q.isEmpty) return true;
      return m.title.toLowerCase().contains(q) ||
          m.genre.toLowerCase().contains(q) ||
          (m.language != null && m.language!.toLowerCase().contains(q));
    }).toList();

    if (_sortBy == 'Name A–Z') {
      list.sort(
        (a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
      );
    }
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = MediaQuery.of(context).size.width > 600;

    final hasCurrentSectionItems = _selectedTab == 0
        ? _localEvents.isNotEmpty
        : _localMovies.isNotEmpty;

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
          FeatureFlags.showMovies ? 'Saved Events & Movies' : 'Saved Events',
          style: GoogleFonts.poppins(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
        ),
        actions: [
          if (hasCurrentSectionItems)
            IconButton(
              icon: const Icon(
                Icons.delete_sweep_outlined,
                color: AppColors.textSecondary,
              ),
              tooltip: tr('Clear section'),
              onPressed: _confirmClearCurrentSection,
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
          padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 20.0),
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
                        'Saved items are kept in your Passwala account.',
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

              const SizedBox(height: 16),

              // Segmented Control (Events / Movies) with dynamic counts
              if (FeatureFlags.showMovies)
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: InkWell(
                          onTap: () => setState(() {
                            _selectedTab = 0;
                            _searchQuery = '';
                            _searchController.clear();
                          }),
                          borderRadius: BorderRadius.circular(10),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            decoration: BoxDecoration(
                              color: _selectedTab == 0
                                  ? AppColors.glow
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Center(
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    LucideIcons.partyPopper,
                                    size: 16,
                                    color: _selectedTab == 0
                                        ? AppColors.onPrimary
                                        : AppColors.textSecondary,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    'Events (${_localEvents.length})',
                                    style: GoogleFonts.poppins(
                                      fontSize: 13,
                                      fontWeight: _selectedTab == 0
                                          ? FontWeight.w700
                                          : FontWeight.w600,
                                      color: _selectedTab == 0
                                          ? AppColors.onPrimary
                                          : AppColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      Expanded(
                        child: InkWell(
                          onTap: () => setState(() {
                            _selectedTab = 1;
                            _searchQuery = '';
                            _searchController.clear();
                          }),
                          borderRadius: BorderRadius.circular(10),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            decoration: BoxDecoration(
                              color: _selectedTab == 1
                                  ? AppColors.glow
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Center(
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    LucideIcons.clapperboard,
                                    size: 16,
                                    color: _selectedTab == 1
                                        ? AppColors.onPrimary
                                        : AppColors.textSecondary,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    'Movies (${_localMovies.length})',
                                    style: GoogleFonts.poppins(
                                      fontSize: 13,
                                      fontWeight: _selectedTab == 1
                                          ? FontWeight.w700
                                          : FontWeight.w600,
                                      color: _selectedTab == 1
                                          ? AppColors.onPrimary
                                          : AppColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

              const SizedBox(height: 16),

              // Search & Sorting controls if current section has items
              if (hasCurrentSectionItems) ...[
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _searchController,
                        onChanged: (val) => setState(() => _searchQuery = val),
                        decoration: InputDecoration(
                          hintText: _selectedTab == 0
                              ? 'Search saved events...'
                              : 'Search saved movies...',
                          hintStyle: GoogleFonts.poppins(
                            fontSize: 13,
                            color: AppColors.textMuted,
                          ),
                          prefixIcon: const Icon(
                            LucideIcons.search,
                            size: 20,
                            color: AppColors.primary,
                          ),
                          filled: true,
                          fillColor: AppColors.surface,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(
                              color: AppColors.border,
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(
                              color: AppColors.primary,
                              width: 1.5,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          value: _sortBy,
                          icon: const Icon(
                            LucideIcons.arrowUpDown,
                            color: AppColors.primary,
                            size: 18,
                          ),
                          items: ['Recently Saved', 'Name A–Z'].map((s) {
                            return DropdownMenuItem<String>(
                              value: s,
                              child: Text(
                                s,
                                style: GoogleFonts.poppins(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                            );
                          }).toList(),
                          onChanged: (val) {
                            if (val != null) setState(() => _sortBy = val);
                          },
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
              ],

              // Content based on selected tab
              if (_selectedTab == 0)
                _buildEventsSection()
              else
                _buildMoviesSection(),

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

  Widget _buildEventsSection() {
    if (_filteredEvents.isEmpty) {
      final hasQuery = _searchQuery.trim().isNotEmpty;
      return _buildEmptyContainer(
        icon: LucideIcons.partyPopper,
        title: hasQuery ? 'No Matching Saved Events' : 'No Saved Events Yet',
        description: hasQuery
            ? 'Try searching with different event keywords.'
            : 'Discover music, sports, food festivals, and community shows, then tap the heart icon to save events.',
        ctaText: 'Explore Events',
        onCta: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => const EventsHomeScreen()),
          );
        },
      );
    }

    return Column(
      children: _filteredEvents.map((event) {
        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.border),
          ),
          child: InkWell(
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => EventDetailsScreen(
                    event: event,
                    location: event.city ?? 'Local',
                  ),
                ),
              );
            },
            borderRadius: BorderRadius.circular(16),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: AppColors.lightOrange,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      LucideIcons.partyPopper,
                      color: AppColors.primary,
                      size: 26,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          event.title,
                          style: GoogleFonts.poppins(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          event.category,
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppColors.primary,
                          ),
                        ),
                        if (event.venue != null && event.venue!.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            event.venue!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.poppins(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(
                      Icons.favorite_rounded,
                      color: Colors.redAccent,
                      size: 22,
                    ),
                    tooltip: tr('Remove event'),
                    onPressed: () => _removeEvent(event),
                  ),
                ],
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildMoviesSection() {
    if (_filteredMovies.isEmpty) {
      final hasQuery = _searchQuery.trim().isNotEmpty;
      return _buildEmptyContainer(
        icon: LucideIcons.clapperboard,
        title: hasQuery ? 'No Matching Saved Movies' : 'No Saved Movies Yet',
        description: hasQuery
            ? 'Try searching with different movie keywords.'
            : 'Browse cinema releases, explore showtimes, and tap the heart icon to save movies to your watchlist.',
        ctaText: 'Explore Movies',
        onCta: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => const MoviesHomeScreen()),
          );
        },
      );
    }

    return Column(
      children: _filteredMovies.map((movie) {
        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.border),
          ),
          child: InkWell(
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) =>
                      MovieDetailsScreen(movie: movie, location: 'Local'),
                ),
              );
            },
            borderRadius: BorderRadius.circular(16),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: AppColors.lightOrange,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      LucideIcons.clapperboard,
                      color: AppColors.primary,
                      size: 26,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          movie.title,
                          style: GoogleFonts.poppins(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          movie.genre,
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppColors.primary,
                          ),
                        ),
                        if (movie.language != null &&
                            movie.language!.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            'Language: ${movie.language}',
                            style: GoogleFonts.poppins(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(
                      Icons.favorite_rounded,
                      color: Colors.redAccent,
                      size: 22,
                    ),
                    tooltip: tr('Remove movie'),
                    onPressed: () => _removeMovie(movie),
                  ),
                ],
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildEmptyContainer({
    required IconData icon,
    required String title,
    required String description,
    required String ctaText,
    required VoidCallback onCta,
  }) {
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
          const PassToon(Toon.tiko, size: 124),
          const SizedBox(height: 16),
          Text(
            title,
            style: GoogleFonts.poppins(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            description,
            textAlign: TextAlign.center,
            style: GoogleFonts.poppins(
              fontSize: 12.5,
              height: 1.4,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: 190,
            height: 44,
            child: ElevatedButton.icon(
              onPressed: onCta,
              icon: const Icon(LucideIcons.compass, size: 18),
              label: Text(
                ctaText,
                style: GoogleFonts.poppins(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
              style: ElevatedButton.styleFrom(
                shadowColor: const Color(0x14000000),
                backgroundColor: AppColors.action,
                foregroundColor: AppColors.onAction,
                elevation: 4,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
