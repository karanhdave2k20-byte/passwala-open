import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:passwala/theme/pass_fonts.dart';
import 'package:passwala/theme/pass_theme.dart';
import '../constants/app_colors.dart';
import '../i18n/app_i18n.dart';
import '../i18n/language_store.dart';
import 'language_button.dart';

/// Light / dark / same as the phone, and the app language, right on Profile.
class LookSettingsCard extends StatelessWidget {
  const LookSettingsCard({super.key});

  static const _modes = [
    (PassThemeMode.light, 'Light', LucideIcons.sun),
    (PassThemeMode.dark, 'Dark', LucideIcons.moon),
    (PassThemeMode.system, 'Phone', LucideIcons.smartphone),
  ];

  @override
  Widget build(BuildContext context) {
    TextStyle style(double size, FontWeight w, Color c) =>
        GoogleFonts.poppins(fontSize: size, fontWeight: w, color: c);
    return ListenableBuilder(
      listenable: Listenable.merge([PassTheme.instance, LanguageStore.instance]),
      builder: (context, _) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border, width: 1.1),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Dark mode',
              style: style(13.5, FontWeight.w700, AppColors.textPrimary),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                for (final (mode, label, icon) in _modes) ...[
                  if (mode != PassThemeMode.light) const SizedBox(width: 8),
                  Expanded(
                    child: Semantics(
                      button: true,
                      selected: PassTheme.instance.mode == mode,
                      child: InkWell(
                        key: Key('theme-${mode.name}'),
                        borderRadius: BorderRadius.circular(14),
                        onTap: () => PassTheme.instance.set(mode),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 11),
                          decoration: BoxDecoration(
                            color: PassTheme.instance.mode == mode
                                ? AppColors.lightOrange
                                : AppColors.lightBg,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              width: 1.4,
                              color: PassTheme.instance.mode == mode
                                  ? AppColors.primary
                                  : AppColors.border,
                            ),
                          ),
                          child: Column(
                            children: [
                              Icon(
                                icon,
                                size: 19,
                                color: PassTheme.instance.mode == mode
                                    ? AppColors.primary
                                    : AppColors.textSecondary,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: style(
                                  12,
                                  FontWeight.w700,
                                  AppColors.textPrimary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Festival colours',
                    style: style(13.5, FontWeight.w700, AppColors.textPrimary),
                  ),
                ),
                Switch(
                  key: const Key('festival-colours'),
                  value: PassTheme.instance.festivalOn,
                  activeTrackColor: AppColors.primary,
                  onChanged: PassTheme.instance.setFestivalOn,
                ),
              ],
            ),
            const SizedBox(height: 6),
            const Divider(height: 1, color: AppColors.border),
            InkWell(
              key: const Key('profile-language'),
              onTap: () => showLanguageSheet(context),
              child: Padding(
                padding: const EdgeInsets.only(top: 14, bottom: 2),
                child: Row(
                  children: [
                    const Icon(
                      LucideIcons.languages,
                      size: 20,
                      color: AppColors.primary,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Language',
                        style: style(
                          13.5,
                          FontWeight.w700,
                          AppColors.textPrimary,
                        ),
                      ),
                    ),
                    Text(
                      LanguageStore.instance.language.native,
                      style: style(
                        12.5,
                        FontWeight.w600,
                        AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(width: 6),
                    const Icon(
                      LucideIcons.chevronRight,
                      size: 13,
                      color: AppColors.textMuted,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
