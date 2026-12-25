import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:passwala/theme/pass_fonts.dart';

import '../constants/app_colors.dart';
import '../i18n/app_i18n.dart';
import '../services/api_service.dart';
import '../utils/format.dart';

/// A coupon the server accepted for this amount.
class AppliedCoupon {
  final String code;
  final double discount;
  const AppliedCoupon(this.code, this.discount);
}

/// "Have a coupon?": type a code or tap one of the offers. The server decides
/// how much it takes off and checks again when the booking is made.
class CouponBox extends StatefulWidget {
  /// 'shop_order', 'service' or 'event'.
  final String kind;

  /// What the coupon applies to (without delivery).
  final double amount;
  final AppliedCoupon? applied;
  final ValueChanged<AppliedCoupon?> onChanged;

  const CouponBox({
    super.key,
    required this.kind,
    required this.amount,
    required this.applied,
    required this.onChanged,
  });

  @override
  State<CouponBox> createState() => _CouponBoxState();
}

class _CouponBoxState extends State<CouponBox> {
  final _code = TextEditingController();
  List<Map<String, dynamic>> _offers = const [];
  bool _checking = false;
  String? _error;
  int _turn = 0;

  @override
  void initState() {
    super.initState();
    _loadOffers();
  }

  @override
  void didUpdateWidget(CouponBox old) {
    super.didUpdateWidget(old);
    // More or fewer items: ask again, a percent coupon changes with it.
    if (old.amount != widget.amount && widget.applied != null) {
      final code = widget.applied!.code;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _apply(code);
      });
    }
  }

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _loadOffers() async {
    final api = ApiService();
    if (!await api.hasServerSession()) return;
    final r = await api.getCoupons(widget.kind);
    if (!mounted || !r.ok) return;
    setState(
      () => _offers = [
        for (final c in r.data['coupons'] as List? ?? const [])
          if (c is Map) Map<String, dynamic>.from(c),
      ],
    );
  }

  Future<void> _apply(String raw) async {
    final code = raw.replaceAll(RegExp(r'\s'), '').toUpperCase();
    if (code.isEmpty) {
      setState(() => _error = 'Type a coupon code.');
      return;
    }
    final turn = ++_turn;
    setState(() {
      _checking = true;
      _error = null;
    });
    final r = await ApiService().checkCoupon(code, widget.kind, widget.amount);
    if (!mounted || turn != _turn) return;
    setState(() {
      _checking = false;
      _error = r.ok ? null : r.error;
    });
    widget.onChanged(
      r.ok ? AppliedCoupon(code, Fmt.toDouble(r.data['discount'])) : null,
    );
  }

  static String _offerText(Map<String, dynamic> c) {
    final value = Fmt.toDouble(c['value']);
    final min = Fmt.toDouble(c['min_order']);
    final max = Fmt.toDouble(c['max_discount']);
    final off = c['discount_type'] == 'percent'
        ? '${value.toStringAsFixed(value.truncateToDouble() == value ? 0 : 1)}% off${max > 0 ? ' up to ${Fmt.rupees(max)}' : ''}'
        : '${Fmt.rupees(value)} off';
    return min > 0 ? '$off from ${Fmt.rupees(min)}' : off;
  }

  @override
  Widget build(BuildContext context) {
    final applied = widget.applied;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(LucideIcons.ticketPercent, size: 20, color: AppColors.primary),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Have a coupon?',
                  style: GoogleFonts.poppins(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (applied != null) _appliedRow(applied) else ..._entry(),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(
              _error!,
              key: const Key('coupon-error'),
              style: GoogleFonts.poppins(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.error,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _appliedRow(AppliedCoupon a) => Container(
    padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
    decoration: BoxDecoration(
      color: AppColors.lightOrange,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Row(
      children: [
        const Icon(LucideIcons.circleCheck, size: 18, color: AppColors.primary),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                a.code,
                key: const Key('coupon-applied'),
                style: GoogleFonts.poppins(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
              Text(
                'You save ${Fmt.rupees(a.discount)}',
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
        TextButton(
          key: const Key('coupon-remove'),
          onPressed: () {
            _turn++;
            setState(() => _checking = false);
            widget.onChanged(null);
          },
          child: const Text('Remove'),
        ),
      ],
    ),
  );

  List<Widget> _entry() => [
    Row(
      children: [
        Expanded(
          child: TextField(
            key: const Key('coupon-code'),
            controller: _code,
            textCapitalization: TextCapitalization.characters,
            autocorrect: false,
            enableSuggestions: false,
            maxLength: 24,
            onSubmitted: _apply,
            style: GoogleFonts.poppins(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
            decoration: InputDecoration(
              hintText: tr('Coupon code'),
              counterText: '',
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
        ),
        const SizedBox(width: 10),
        SizedBox(
          height: 46,
          child: ElevatedButton(
            key: const Key('coupon-apply'),
            onPressed: _checking ? null : () => _apply(_code.text),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.action,
              foregroundColor: AppColors.onAction,
              minimumSize: const Size(76, 46),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: _checking
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Apply'),
          ),
        ),
      ],
    ),
    for (final c in _offers.take(3))
      InkWell(
        key: Key('coupon-offer-${c['code']}'),
        onTap: _checking ? null : () => _apply('${c['code']}'),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: AppColors.lightOrange,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '${c['code']}',
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: AppColors.primary,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  '${c['description'] ?? ''}'.isNotEmpty
                      ? '${c['description']}'
                      : _offerText(c),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
              const Icon(LucideIcons.chevronRight, size: 16, color: AppColors.textSecondary),
            ],
          ),
        ),
      ),
  ];
}
