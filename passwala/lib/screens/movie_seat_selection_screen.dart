import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import '../i18n/app_i18n.dart';
import 'package:passwala/theme/pass_fonts.dart';
import '../constants/app_colors.dart';
import '../models/movie_booking_model.dart';
import 'movie_addons_screen.dart';
import '../widgets/app_bottom_nav.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Screen 85 – Movie Seat Selection
///
/// Features:
/// 1. App bar with movie title, theatre name, and showtime when provided.
/// 2. Screen-position indicator ("SCREEN THIS WAY").
/// 3. Tiered seat layout: Recliner, Premium, Regular.
/// 4. In-memory seat selection and deselection.
/// 5. Legend explaining seat states (Available, Selected, Reserved).
/// 6. Selected seat summary bar with genuine price calculation or integration notice.
/// 7. Continue CTA navigating to Screen 86 (Movie Add-ons).
/// 8. Strict preview disclaimer (no fake reservation or live seat locking).
/// 9. Responsive desktop container wrapper (> 600px).
class MovieSeatSelectionScreen extends StatefulWidget {
  final MovieBookingModel booking;

  const MovieSeatSelectionScreen({super.key, required this.booking});

  @override
  State<MovieSeatSelectionScreen> createState() =>
      _MovieSeatSelectionScreenState();
}

class _MovieSeatSelectionScreenState extends State<MovieSeatSelectionScreen> {
  late List<MovieSeatItem> _selectedSeats;

  // Illustrative occupied seats for demo visualization
  static const Set<String> _demoOccupiedSeats = {
    'B4',
    'B5',
    'C2',
    'D7',
    'E3',
    'E4',
    'G6',
  };

  @override
  void initState() {
    super.initState();
    _selectedSeats = List.from(widget.booking.selectedSeats);
  }

  bool _isSeatSelected(String row, int number) {
    return _selectedSeats.any((s) => s.row == row && s.number == number);
  }

  bool _isSeatOccupied(String row, int number) {
    return _demoOccupiedSeats.contains('$row$number');
  }

  void _toggleSeat(String row, int number, String tier, double? price) {
    final seatCode = '$row$number';
    if (_isSeatOccupied(row, number)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Seat $seatCode is marked reserved in this preview layout.',
            style: GoogleFonts.poppins(fontSize: 12),
          ),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
        ),
      );
      return;
    }

    setState(() {
      final index = _selectedSeats.indexWhere(
        (s) => s.row == row && s.number == number,
      );
      if (index >= 0) {
        _selectedSeats.removeAt(index);
      } else {
        _selectedSeats.add(
          MovieSeatItem(
            row: row,
            number: number,
            tier: tier,
            price: price ?? widget.booking.ticketPrice,
          ),
        );
      }
    });
  }

  void _continueToAddons() {
    if (_selectedSeats.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Please select at least one seat to continue.',
            style: GoogleFonts.poppins(fontSize: 12.5),
          ),
          backgroundColor: AppColors.action,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    final updatedBooking = widget.booking.copyWith(
      selectedSeats: _selectedSeats,
    );

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => MovieAddonsScreen(booking: updatedBooking),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = MediaQuery.of(context).size.width > 600;

    final movieTitle = widget.booking.movie?.title ?? 'Cinema Experience';
    final theatreText = widget.booking.theatreName ?? 'Cinema Partner';
    final showtimeText = widget.booking.showtime != null
        ? '${widget.booking.showtime} • ${widget.booking.showDate ?? 'Today'}'
        : 'Showtime Preview';

    final Widget content = Scaffold(
      bottomNavigationBar: const AppBottomNav(current: AppTab.bookings),
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        automaticallyImplyLeading: true,
        backgroundColor: Colors.transparent,
        elevation: 0,

        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              movieTitle,
              style: GoogleFonts.poppins(
                fontSize: 16.5,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            Text(
              '$theatreText | $showtimeText',
              style: GoogleFonts.poppins(
                fontSize: 11.5,
                color: AppColors.textSecondary,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(color: AppColors.lightBg, height: 1),
        ),
      ),
      body: Column(
        children: [
          // Preview Disclaimer Banner
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            color: AppColors.lightOrange,
            child: Row(
              children: [
                const Icon(
                  LucideIcons.info,
                  size: 16,
                  color: AppColors.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Preview seat layout • Live seat reservation unlocks with cinema partner integration.',
                    style: GoogleFonts.poppins(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: AppColors.primary,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Scrollable Seat Layout Area
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
              child: Column(
                children: [
                  // Cinema Screen Indicator
                  Column(
                    children: [
                      Container(
                        width: double.infinity,
                        height: 6,
                        margin: const EdgeInsets.symmetric(horizontal: 40),
                        decoration: BoxDecoration(
                          color: AppColors.raised,
                          borderRadius: BorderRadius.circular(3),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.08),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'SCREEN THIS WAY',
                        style: GoogleFonts.poppins(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 2.5,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 28),

                  // Tier 1: Recliner (Row A)
                  _buildTierHeader('Recliner (Preview)'),
                  const SizedBox(height: 12),
                  _buildSeatRow('A', 6, 'Recliner', isRecliner: true),

                  const SizedBox(height: 24),

                  // Tier 2: Premium (Rows B, C, D)
                  _buildTierHeader('Premium (Preview)'),
                  const SizedBox(height: 12),
                  _buildSeatRow('B', 8, 'Premium'),
                  const SizedBox(height: 8),
                  _buildSeatRow('C', 8, 'Premium'),
                  const SizedBox(height: 8),
                  _buildSeatRow('D', 8, 'Premium'),

                  const SizedBox(height: 24),

                  // Tier 3: Regular (Rows E, F, G, H)
                  _buildTierHeader('Regular (Preview)'),
                  const SizedBox(height: 12),
                  _buildSeatRow('E', 8, 'Regular'),
                  const SizedBox(height: 8),
                  _buildSeatRow('F', 8, 'Regular'),
                  const SizedBox(height: 8),
                  _buildSeatRow('G', 8, 'Regular'),
                  const SizedBox(height: 8),
                  _buildSeatRow('H', 8, 'Regular'),

                  const SizedBox(height: 32),

                  // Seat Legend
                  _buildLegend(),

                  const SizedBox(height: 20),
                ],
              ),
            ),
          ),

          // Bottom Selection Summary Bar
          _buildBottomBar(),
        ],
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
            child: content,
          ),
        ),
      );
    }

    return content;
  }

  Widget _buildTierHeader(String title) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 4),
      alignment: Alignment.center,
      child: Text(
        title,
        style: GoogleFonts.poppins(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: AppColors.textSecondary,
          letterSpacing: 0.5,
        ),
      ),
    );
  }

  Widget _buildSeatRow(
    String row,
    int count,
    String tier, {
    bool isRecliner = false,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        // Row letter indicator
        SizedBox(
          width: 22,
          child: Text(
            row,
            style: GoogleFonts.poppins(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: AppColors.textSecondary,
            ),
            textAlign: TextAlign.center,
          ),
        ),
        const SizedBox(width: 8),

        // Seats with aisle division in the middle
        ...List.generate(count, (index) {
          final seatNum = index + 1;
          final isSelected = _isSeatSelected(row, seatNum);
          final isOccupied = _isSeatOccupied(row, seatNum);
          final isAisle = index == (count / 2) - 1;

          final seatBox = GestureDetector(
            onTap: () =>
                _toggleSeat(row, seatNum, tier, widget.booking.ticketPrice),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              width: isRecliner ? 36 : 28,
              height: isRecliner ? 34 : 28,
              margin: const EdgeInsets.symmetric(horizontal: 3),
              decoration: BoxDecoration(
                color: isSelected
                    ? AppColors.glow
                    : (isOccupied ? AppColors.lightBg : AppColors.surface),
                borderRadius: BorderRadius.circular(isRecliner ? 8 : 6),
                border: Border.all(
                  color: isSelected
                      ? AppColors.primary
                      : (isOccupied
                            ? AppColors.border
                            : AppColors.border),
                  width: isSelected ? 1.5 : 1,
                ),
                boxShadow: isSelected
                    ? [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.08),
                          blurRadius: 6,
                          offset: const Offset(0, 2),
                        ),
                      ]
                    : null,
              ),
              alignment: Alignment.center,
              child: Text(
                '$seatNum',
                style: GoogleFonts.poppins(
                  fontSize: isRecliner ? 11 : 10,
                  fontWeight: FontWeight.w700,
                  color: isSelected
                      ? AppColors.onPrimary
                      : (isOccupied
                            ? AppColors.textMuted
                            : AppColors.textPrimary),
                ),
              ),
            ),
          );

          if (isAisle) {
            return Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                seatBox,
                const SizedBox(width: 14), // Aisle gap
              ],
            );
          }
          return seatBox;
        }),
      ],
    );
  }

  Widget _buildLegend() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _buildLegendItem(
            'Available',
            AppColors.surface,
            AppColors.textMuted,
            AppColors.textPrimary,
          ),
          _buildLegendItem(
            'Selected',
            AppColors.glow,
            AppColors.primary,
            AppColors.onPrimary,
          ),
          _buildLegendItem(
            'Reserved',
            AppColors.lightBg,
            AppColors.textMuted,
            AppColors.textMuted,
          ),
        ],
      ),
    );
  }

  Widget _buildLegendItem(String label, Color bg, Color border, Color text) {
    return Row(
      children: [
        Container(
          width: 18,
          height: 18,
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(4),
            border: Border.all(color: border),
          ),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: GoogleFonts.poppins(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: AppColors.textSecondary,
          ),
        ),
      ],
    );
  }

  Widget _buildBottomBar() {
    final seatCount = _selectedSeats.length;
    final seatCodes = _selectedSeats.map((s) => s.seatCode).join(', ');
    final totalPrice = widget.booking.ticketPrice != null
        ? widget.booking.ticketPrice! * seatCount
        : null;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: const Border(top: BorderSide(color: AppColors.border)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    seatCount == 0
                        ? 'No seats selected'
                        : '$seatCount ${seatCount == 1 ? "Seat" : "Seats"}: $seatCodes',
                    style: GoogleFonts.poppins(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    totalPrice != null
                        ? 'Est. ₹${totalPrice.toStringAsFixed(0)} (Ticket Preview)'
                        : 'Price available after theatre integration',
                    style: GoogleFonts.poppins(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: totalPrice != null
                          ? AppColors.primary
                          : AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 14),
            ElevatedButton(
              onPressed: seatCount > 0 ? _continueToAddons : null,
              style: ElevatedButton.styleFrom(
                shadowColor: const Color(0x14000000),
                backgroundColor: AppColors.action,
                disabledBackgroundColor: AppColors.lightBg,
                foregroundColor: AppColors.onAction,
                disabledForegroundColor: AppColors.textMuted,
                elevation: 4,
                padding: const EdgeInsets.symmetric(
                  horizontal: 22,
                  vertical: 13,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Continue',
                    style: GoogleFonts.poppins(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(width: 4),
                  const Icon(LucideIcons.chevronRight, size: 12),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
