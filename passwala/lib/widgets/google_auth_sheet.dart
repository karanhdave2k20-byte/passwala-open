import 'package:passwala/theme/pass_theme.dart';
import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import '../i18n/app_i18n.dart';
import 'package:passwala/theme/pass_fonts.dart';
import '../constants/app_colors.dart';
import '../screens/home_screen.dart';
import '../screens/sign_up_screen.dart';
import '../services/api_service.dart';
import '../services/google_auth_service.dart';
import '../utils/recover_account.dart';
import 'google_logo.dart';

/// Authentic Google Authentication Trigger
/// Invokes native Android Google Play Services account picker
class GoogleAuthSheet {
  ///
  /// Logging in never creates an account: when there is none for that Google
  /// email (new, or deleted before), the Create Account page opens with the
  /// name and email filled. [createAccount] is true only on that page.
  static Future<void> startSignIn(
    BuildContext context, {
    bool createAccount = false,
  }) async {
    // Show smooth progress indicator while Google Play Services initializes
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => PopScope(
        canPop: false,
        child: Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.08),
                  blurRadius: 20,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.6,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      PassColor(0xFF2A66B8, 0xFF82ABE3),
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Text(
                  'Opening Google Sign-In...',
                  style: GoogleFonts.poppins(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    // Call native Android Google Sign-In
    var result = await GoogleAuthService().signInWithGoogle(
      createAccount: createAccount,
    );

    // Dismiss progress dialog
    if (context.mounted &&
        Navigator.of(context, rootNavigator: true).canPop()) {
      Navigator.of(context, rootNavigator: true).pop();
    }

    if (!context.mounted) return;

    if (result['deleted'] == true) {
      if (!await askRecoverAccount(context, result['recoverUntil'])) return;
      final r = await ApiService().loginWithGoogle(
        result['idToken'].toString(),
        purpose: createAccount ? 'signup' : 'login',
        recover: true,
      );
      if (!context.mounted) return;
      result = {...r, 'fromServer': true};
    }

    if (result['success'] == true) {
      final user = result['user'] as Map<String, dynamic>;
      final displayName = user['displayName'] ?? 'User';

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.action,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          content: Row(
            children: [
              const GoogleLogo(size: 20),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Signed in with Google as $displayName 🎉',
                  style: GoogleFonts.poppins(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.onAction,
                  ),
                ),
              ),
            ],
          ),
          duration: const Duration(seconds: 3),
        ),
      );

      // Transition into the App
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const HomeScreen()),
        (route) => false,
      );
    } else if (result['noAccount'] == true) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => SignUpScreen(
            initialName: result['name']?.toString() ?? '',
            initialEmail: result['email']?.toString() ?? '',
          ),
        ),
      );
    } else if (result['canceled'] == true) {
      // User tapped outside or cancelled the Google account chooser
      return;
    } else if (result['notConfigured'] == true) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.action,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          content: Text(
            'Google Sign-In is not set up on iPhone yet. Please sign in with your mobile number or email.',
            style: GoogleFonts.poppins(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: AppColors.onAction,
            ),
          ),
        ),
      );
      return;
    } else {
      // Native Google Play Services error (e.g. SHA-1 needs Google Cloud registration)
      final errorStr = result['error']?.toString() ?? 'Sign in error';
      debugPrint('Google Sign-In Native SDK error: $errorStr');

      // Never sign in without a server-verified Google account. Show the
      // failure instead of creating a fake session.
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.action,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          content: Text(
            result['fromServer'] == true
                ? errorStr
                : 'Google sign-in failed. Please try again or use your mobile number or email.',
            style: GoogleFonts.poppins(fontSize: 13.5, color: AppColors.onAction),
          ),
          duration: const Duration(seconds: 3),
        ),
      );
      return;
    }
  }
}
