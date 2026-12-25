import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/i18n/app_i18n.dart';
import '../../../../core/theme/pass_fonts.dart';
import '../../../../core/theme/pass_theme.dart';
import '../../../../core/theme/vendor_colors.dart';

/// One labelled input of the login and create-account pages.
class AuthField extends StatefulWidget {
  final String label;
  final TextEditingController controller;
  final String hint;
  final IconData icon;
  final String? Function(String?)? validator;
  final List<TextInputFormatter> formatters;
  final TextInputType keyboard;
  final TextCapitalization capitalization;
  final String? prefixText;
  final bool optional;
  final bool obscure;
  final bool last;
  final int? counter;
  final VoidCallback? onDone;

  const AuthField({
    super.key,
    required this.label,
    required this.controller,
    required this.hint,
    required this.icon,
    this.validator,
    this.formatters = const [],
    this.keyboard = TextInputType.text,
    this.capitalization = TextCapitalization.none,
    this.prefixText,
    this.optional = false,
    this.obscure = false,
    this.last = false,
    this.counter,
    this.onDone,
  });

  @override
  State<AuthField> createState() => _AuthFieldState();
}

class _AuthFieldState extends State<AuthField> {
  late bool _hidden = widget.obscure;

  @override
  void initState() {
    super.initState();
    if (widget.counter != null) widget.controller.addListener(_refresh);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_refresh);
    super.dispose();
  }

  void _refresh() => setState(() {});

  @override
  Widget build(BuildContext context) {
    final count = widget.counter == null
        ? null
        : widget.controller.text.replaceAll(' ', '').length;
    return Padding(
      padding: EdgeInsets.only(bottom: widget.last ? 0 : 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Wrap(
                  spacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      widget.label,
                      style: GoogleFonts.poppins(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: VendorColors.primaryText,
                      ),
                    ),
                    if (widget.optional)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 1,
                        ),
                        decoration: BoxDecoration(
                          color: VendorColors.surfaceSubtle,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          'if you have',
                          style: GoogleFonts.poppins(
                            fontSize: 10,
                            color: VendorColors.secondaryText,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              if (count != null)
                Text(
                  '$count/${widget.counter}',
                  style: GoogleFonts.poppins(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: count == widget.counter
                        ? const PassColor(0xFF0B7F56, 0xFF79ECC3)
                        : VendorColors.secondaryText,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          TextFormField(
            controller: widget.controller,
            validator: trError(widget.validator),
            inputFormatters: widget.formatters,
            keyboardType: widget.keyboard,
            textCapitalization: widget.capitalization,
            obscureText: _hidden,
            textInputAction: widget.last
                ? TextInputAction.done
                : TextInputAction.next,
            onFieldSubmitted: (_) => widget.onDone?.call(),
            style: GoogleFonts.poppins(
              fontSize: 14.5,
              fontWeight: FontWeight.w500,
              letterSpacing: widget.obscure || widget.counter != null ? 1.2 : 0,
            ),
            decoration: InputDecoration(
              hintText: widget.hint,
              hintStyle: GoogleFonts.poppins(
                fontSize: 13,
                letterSpacing: 0,
                color: VendorColors.secondaryText.withValues(alpha: 0.8),
              ),
              prefixIcon: widget.prefixText == null
                  ? Icon(widget.icon, size: 20)
                  : Padding(
                      padding: const EdgeInsets.only(left: 12, right: 8),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(widget.icon, size: 20),
                          const SizedBox(width: 8),
                          Text(
                            widget.prefixText!.trim(),
                            style: GoogleFonts.poppins(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w600,
                              color: VendorColors.primaryText,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            width: 1,
                            height: 22,
                            color: VendorColors.border,
                          ),
                        ],
                      ),
                    ),
              suffixIcon: widget.obscure
                  ? IconButton(
                      icon: Icon(
                        _hidden ? LucideIcons.eye : LucideIcons.eyeOff,
                        size: 20,
                      ),
                      onPressed: () => setState(() => _hidden = !_hidden),
                    )
                  : null,
              filled: true,
              fillColor: VendorColors.surfaceSubtle,
            ),
          ),
        ],
      ),
    );
  }
}
