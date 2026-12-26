import 'package:passwala/theme/pass_theme.dart';
import 'dart:async';

import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import '../i18n/app_i18n.dart';
import 'package:passwala/theme/pass_fonts.dart';

import '../constants/app_colors.dart';
import '../models/ride_models.dart';
import '../services/api_service.dart';
import '../services/location_service.dart';
import '../services/category_search.dart';
import '../services/photon_client.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Opens the location picker. Returns the chosen place (already saved as the
/// app's location), or null if the user closed it.
Future<AppLocation?> showLocationPicker(BuildContext context) {
  return showModalBottomSheet<AppLocation>(
    context: context,
    backgroundColor: AppColors.surface,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => const _LocationPickerSheet(),
  );
}

class _LocationPickerSheet extends StatefulWidget {
  const _LocationPickerSheet();

  @override
  State<_LocationPickerSheet> createState() => _LocationPickerSheetState();
}

class _LocationPickerSheetState extends State<_LocationPickerSheet> {
  static const _cities = [
    'Ahmedabad',
    'Gandhinagar',
    'Surat',
    'Vadodara',
    'Rajkot',
    'Mumbai',
  ];

  final _service = LocationService.instance;
  final _searchController = TextEditingController();
  bool _gpsBusy = false;
  String? _searching; // the text being searched, while busy
  LocationResult? _gpsError;
  String? _searchError;
  List<Place> _suggestions = const [];
  bool _loadingSuggestions = false;
  Timer? _debounce;
  int _seq = 0; // the newest search wins

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _useGps() async {
    setState(() {
      _gpsBusy = true;
      _gpsError = null;
      _searchError = null;
    });
    final result = await _service.detect();
    if (!mounted) return;
    setState(() => _gpsBusy = false);
    if (result.ok) {
      Navigator.of(context).pop(result.location);
    } else {
      setState(() => _gpsError = result);
    }
  }

  /// Suggestions while typing, from the server place search (real places).
  void _onChanged(String text) {
    _debounce?.cancel();
    final q = text.trim();
    if (q.length < 2) {
      _seq++;
      setState(() {
        _suggestions = const [];
        _loadingSuggestions = false;
        _searchError = null;
      });
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 350), () => _suggest(q));
  }

  Future<void> _suggest(String q) async {
    final mine = ++_seq;
    setState(() {
      _loadingSuggestions = true;
      _searchError = null;
    });
    final here = _service.current;
    final categoryFuture = (here?.latitude == null || here?.longitude == null)
        ? Future<List<Place>?>.value(null)
        : CategorySearch.near(q, here!.latitude!, here.longitude!);
    final r = await ApiService().searchPlaces(
      q,
      lat: here?.latitude,
      lng: here?.longitude,
    );
    // The server could not answer (not logged in, busy, down): ask the place
    // service directly from the phone, so the search still works.
    List<Place>? direct;
    var offline = false;
    if (!r.ok) {
      direct = await PhotonClient.search(q, lat: here?.latitude, lng: here?.longitude);
      offline = direct == null;
    }
    final category = await categoryFuture;
    if (!mounted || mine != _seq) return;
    if (category != null && category.isNotEmpty) {
      setState(() {
        _loadingSuggestions = false;
        _searchError = null;
        _suggestions = category;
      });
      return;
    }
    setState(() {
      _loadingSuggestions = false;
      if (offline) {
        _suggestions = const [];
        _searchError = 'Could not search places. Check your internet and try again.';
      } else if (direct != null) {
        _suggestions = direct;
        if (direct.isEmpty) {
          _searchError = 'No place found for "$q". Try another name or pincode.';
        }
      } else if (r.ok) {
        _suggestions = [
          for (final p in (r.data['places'] as List? ?? const []).whereType<Map>())
            Place.fromJson(Map<String, dynamic>.from(p)),
        ];
        if (_suggestions.isEmpty) {
          _searchError = 'No place found for "$q". Try another name or pincode.';
        }
      } else {
        // Suggestions are only a help: when they cannot load, the search button
        // still works (server first, then the phone's own lookup).
        _suggestions = const [];
      }
    });
  }

  /// A suggestion becomes the app's location (with its coordinates).
  Future<void> _pick(Place p) async {
    final loc = AppLocation.fromPlace(name: p.name, address: p.address, lat: p.lat, lng: p.lng);
    await _service.set(loc);
    if (mounted) Navigator.of(context).pop(loc);
  }

  Future<void> _search(String text) async {
    final q = text.trim();
    if (q.length < 2 || _searching != null) return;
    _debounce?.cancel();
    _seq++; // a suggestion still on its way must not replace this answer
    FocusScope.of(context).unfocus();
    setState(() {
      _searching = q;
      _suggestions = const [];
      _loadingSuggestions = false;
      _searchError = null;
      _gpsError = null;
    });
    // The server place search first; the phone's own lookup only as a backup.
    final r = await ApiService().searchPlaces(
      q,
      lat: _service.current?.latitude,
      lng: _service.current?.longitude,
    );
    AppLocation? found;
    if (!r.ok) {
      final d = await PhotonClient.search(
        q,
        lat: _service.current?.latitude,
        lng: _service.current?.longitude,
      );
      if (d != null && d.isNotEmpty) {
        found = AppLocation.fromPlace(name: d.first.name, address: d.first.address, lat: d.first.lat, lng: d.first.lng);
      }
    } else if (r.ok) {
      final list = (r.data['places'] as List? ?? const []).whereType<Map>();
      if (list.isNotEmpty) {
        final p = Place.fromJson(Map<String, dynamic>.from(list.first));
        found = AppLocation.fromPlace(name: p.name, address: p.address, lat: p.lat, lng: p.lng);
      }
    }
    found ??= await _service.search(q);
    if (!mounted) return;
    setState(() => _searching = null);
    if (found == null) {
      setState(
        () => _searchError =
            'Could not find "$q". Try an area name, city or 6-digit pincode.',
      );
      return;
    }
    await _service.set(found);
    if (mounted) Navigator.of(context).pop(found);
  }

  @override
  Widget build(BuildContext context) {
    final current = _service.current;
    final busy = _gpsBusy || _searching != null;

    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.lightBg,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Text(
              'Select Your Location',
              style: GoogleFonts.poppins(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'We use it to show shops and services near you.',
              style: GoogleFonts.poppins(
                fontSize: 12.5,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 16),

            // ── Use current location ───────────────────────────────────
            Material(
              color: AppColors.lightOrange,
              borderRadius: BorderRadius.circular(14),
              child: InkWell(
                key: const Key('use_current_location'),
                borderRadius: BorderRadius.circular(14),
                onTap: busy ? null : _useGps,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 13,
                  ),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 22,
                        height: 22,
                        child: _gpsBusy
                            ? const CircularProgressIndicator(
                                strokeWidth: 2.4,
                                color: AppColors.primary,
                              )
                            : const Icon(
                                LucideIcons.locateFixed,
                                color: AppColors.primary,
                                size: 22,
                              ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _gpsBusy
                                  ? 'Finding your location...'
                                  : 'Use my current location',
                              style: GoogleFonts.poppins(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: AppColors.primary,
                              ),
                            ),
                            Text(
                              'Using GPS',
                              style: GoogleFonts.poppins(
                                fontSize: 11.5,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Icon(
                        LucideIcons.chevronRight,
                        color: AppColors.primary,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (_gpsError != null) _gpsProblem(_gpsError!),
            const SizedBox(height: 16),

            // ── Search ────────────────────────────────────────────────
            TextField(
              key: const Key('location_search'),
              controller: _searchController,
              enabled: !_gpsBusy,
              textInputAction: TextInputAction.search,
              onChanged: _onChanged,
              onSubmitted: _search,
              decoration: InputDecoration(
                hintText: 'Search area, city or pincode...',
                hintStyle: GoogleFonts.poppins(
                  fontSize: 13,
                  color: AppColors.textMuted,
                ),
                prefixIcon: const Icon(
                  LucideIcons.search,
                  color: AppColors.primary,
                  size: 20,
                ),
                suffixIcon: (_searching != null || _loadingSuggestions)
                    ? const Padding(
                        padding: EdgeInsets.all(14),
                        child: SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: AppColors.primary,
                          ),
                        ),
                      )
                    : IconButton(
                        icon: const Icon(
                          LucideIcons.arrowRight,
                          color: AppColors.primary,
                        ),
                        onPressed: () => _search(_searchController.text),
                      ),
                filled: true,
                fillColor: AppColors.lightBg,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: AppColors.border),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: AppColors.border),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(
                    color: AppColors.primary,
                    width: 1.5,
                  ),
                ),
              ),
            ),
            if (_searchError != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  _searchError!,
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    color: Colors.red.shade700,
                  ),
                ),
              ),

            for (final p in _suggestions)
              ListTile(
                key: Key('suggestion-${p.lat.toStringAsFixed(4)}'),
                contentPadding: EdgeInsets.zero,
                dense: true,
                leading: const Icon(
                  LucideIcons.mapPin,
                  color: AppColors.primary,
                ),
                title: Text(
                  p.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.poppins(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                subtitle: Text(
                  p.address,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.poppins(
                    fontSize: 11.5,
                    color: AppColors.textSecondary,
                  ),
                ),
                onTap: () => _pick(p),
              ),

            if (current != null) ...[
              const SizedBox(height: 16),
              Row(
                children: [
                  Icon(
                    current.fromGps
                        ? Icons.gps_fixed_rounded
                        : LucideIcons.mapPin,
                    size: 16,
                    color: AppColors.textSecondary,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Current: ${current.fullText}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ],

            const SizedBox(height: 16),
            Text(
              'Popular Cities',
              style: GoogleFonts.poppins(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _cities.map((city) {
                final selected =
                    current?.city.toLowerCase() == city.toLowerCase();
                return ChoiceChip(
                  label: Text(city),
                  selected: selected,
                  selectedColor: AppColors.lightOrange,
                  backgroundColor: AppColors.surface,
                  side: BorderSide(
                    color: selected
                        ? AppColors.primary
                        : AppColors.border,
                  ),
                  labelStyle: GoogleFonts.poppins(
                    fontSize: 12,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: selected ? AppColors.primary : AppColors.textPrimary,
                  ),
                  onSelected: busy ? null : (_) => _search(city),
                );
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _gpsProblem(LocationResult r) {
    final action = switch (r.problem) {
      LocationProblem.serviceOff => ('Turn on', _service.openLocationSettings),
      LocationProblem.deniedForever => (
        'Open Settings',
        _service.openAppSettings,
      ),
      _ => null,
    };
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
      decoration: BoxDecoration(
        color: const PassColor(0xFFFDEAEA, 0xFF391B1B),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const PassColor(0xFFCDEBEC, 0xFF385152)),
      ),
      child: Row(
        children: [
          Icon(
            LucideIcons.info,
            size: 18,
            color: Colors.red.shade700,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              r.message,
              style: GoogleFonts.poppins(
                fontSize: 12,
                color: Colors.red.shade800,
              ),
            ),
          ),
          if (action != null)
            TextButton(
              onPressed: action.$2,
              child: Text(
                action.$1,
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primary,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
