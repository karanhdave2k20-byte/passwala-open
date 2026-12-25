import 'package:flutter/material.dart';

import '../constants/app_colors.dart';
import 'motion.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// The round back button at the top of a page. It shows only when there is a
/// page to go back to (for example Events opened from Home).
class PageBack extends StatelessWidget {
  const PageBack({super.key, this.padding = const EdgeInsets.only(right: 12)});

  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    if (!Navigator.of(context).canPop()) return const SizedBox.shrink();
    return Padding(
      padding: padding,
      child: Pressable(
        child: Material(
          color: AppColors.surface,
          shape: const CircleBorder(side: BorderSide(color: AppColors.border)),
          child: InkWell(
            key: const Key('page-back'),
            customBorder: const CircleBorder(),
            onTap: () => Navigator.of(context).maybePop(),
            child: const SizedBox(
              width: 40,
              height: 40,
              child: Icon(
                LucideIcons.chevronLeft,
                size: 18,
                color: AppColors.textPrimary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
