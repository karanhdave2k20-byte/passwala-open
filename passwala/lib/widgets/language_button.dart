import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import 'package:passwala/theme/pass_fonts.dart';
import '../constants/app_colors.dart';
import '../i18n/app_i18n.dart';
import '../i18n/language_store.dart';

/// Opens the sheet to choose English, Hindi or Gujarati.
Future<void> showLanguageSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
        child: ListenableBuilder(
          listenable: LanguageStore.instance,
          builder: (ctx, _) => Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.border,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Choose your language',
                style: GoogleFonts.poppins(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 10),
              for (final l in AppLanguage.values)
                ListTile(
                  key: Key('lang-${l.code}'),
                  contentPadding: EdgeInsets.zero,
                  onTap: () {
                    LanguageStore.instance.set(l);
                    Navigator.pop(ctx);
                  },
                  leading: CircleAvatar(
                    backgroundColor: LanguageStore.instance.language == l
                        ? AppColors.glow
                        : AppColors.lightOrange,
                    child: Text(
                      l.native.characters.first,
                      style: GoogleFonts.poppins(
                        fontWeight: FontWeight.w800,
                        color: LanguageStore.instance.language == l
                            ? AppColors.onPrimary
                            : AppColors.primary,
                      ),
                    ),
                  ),
                  title: Text(
                    l.native,
                    style: GoogleFonts.poppins(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  subtitle: Text(
                    l.label,
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  trailing: LanguageStore.instance.language == l
                      ? const Icon(
                          Icons.check_circle_rounded,
                          color: AppColors.primary,
                        )
                      : null,
                ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// A round globe button that opens the language sheet.
class LanguageButton extends StatelessWidget {
  const LanguageButton({super.key});

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Language',
      child: InkResponse(
        key: const Key('language-button'),
        onTap: () => showLanguageSheet(context),
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: AppColors.lightOrange,
            borderRadius: BorderRadius.circular(14),
          ),
          child: const Icon(
            Icons.translate_rounded,
            size: 20,
            color: AppColors.primary,
          ),
        ),
      ),
    );
  }
}
