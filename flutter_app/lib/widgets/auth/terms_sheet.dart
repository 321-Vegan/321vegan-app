import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../helpers/legal_links.dart';
import '../../models/user.dart';
import '../../services/auth_service.dart';
import '../../themes/app_colors.dart';
import '../../themes/app_spacing.dart';
import '../../themes/app_text_styles.dart';
import '../shared/app_button.dart';
import '../shared/bottom_sheet_shell.dart';
import '../shared/form_error_banner.dart';
import '../shared/sheet_option_tile.dart';
import 'consent_checkbox.dart';

/// The terms (CGU) in force must be accepted to contribute (products,
/// reviews, places, signalements). Accounts created before them, or from
/// an older app, accept them in [TermsSheet]: once at launch, then before
/// each contribution until they do. The rest of the app stays open.
class TermsGate {
  TermsGate._();

  /// True when the user may contribute. Otherwise opens [TermsSheet] and
  /// returns whether the terms were accepted there. Logged out (the
  /// contribution asks to log in) or profile not loaded: true, the API
  /// doesn't require them yet.
  static Future<bool> ensureAccepted(BuildContext context) async {
    final user = AuthService.currentUser;
    if (!AuthService.isLoggedIn || user == null || user.termsUpToDate) {
      return true;
    }
    return await TermsSheet.show(context) ?? false;
  }

  /// At launch, once the profile is fetched (waiting a few seconds at
  /// most): the sheet when the terms aren't accepted, once per version (see
  /// [dueAtLaunch]). Returns whether it was shown, to show nothing else in
  /// its place.
  static Future<bool> showAtLaunch(BuildContext context) async {
    await AuthService.launchProfileFetched
        .timeout(const Duration(seconds: 8), onTimeout: () {});
    final user = AuthService.currentUser;
    if (user == null || !await dueAtLaunch(user) || !context.mounted) {
      return false;
    }
    await TermsSheet.show(context);
    return true;
  }

  static const _shownAtLaunchKey = 'terms_sheet_shown_at_launch';

  /// True, and then counted as shown, when [user] hasn't accepted the terms
  /// in force and hasn't seen the sheet at launch for this version yet.
  /// After that, only contributions open it: the app news shows again.
  @visibleForTesting
  static Future<bool> dueAtLaunch(User user) async {
    if (user.termsUpToDate) return false;
    final shown = '${user.id}:${user.currentTermsVersion ?? ''}';
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getString(_shownAtLaunchKey) == shown) return false;
    await prefs.setString(_shownAtLaunchKey, shown);
    return true;
  }
}

/// "Nos conditions évoluent": a link to read the terms and the choice
/// about news by email. Pops true once accepted.
class TermsSheet extends StatefulWidget {
  const TermsSheet({super.key});

  static Future<bool?> show(BuildContext context) => showModalBottomSheet<bool>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (_) => const TermsSheet(),
      );

  @override
  State<TermsSheet> createState() => _TermsSheetState();
}

class _TermsSheetState extends State<TermsSheet> {
  late bool _marketingEmails =
      AuthService.currentUser?.marketingEmails ?? false;
  bool _isSaving = false;
  String? _error;

  Future<void> _accept() async {
    setState(() {
      _isSaving = true;
      _error = null;
    });
    var saved = await AuthService.acceptTerms();
    if (saved && _marketingEmails != AuthService.currentUser?.marketingEmails) {
      saved = await AuthService.setMarketingEmails(_marketingEmails);
    }
    if (!mounted) return;
    if (!saved) {
      setState(() {
        _isSaving = false;
        _error = "Votre choix n'a pas pu être enregistré. Vérifiez votre "
            'connexion et réessayez.';
      });
      return;
    }
    Navigator.pop(context, AuthService.currentUser?.termsUpToDate ?? true);
  }

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;

    return BottomSheetShell(
      child: ConstrainedBox(
        constraints:
            BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.85),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Image.asset('lib/assets/images/characters/radish.webp',
                  height: 260.h),
              SizedBox(height: 24.h),
              Text(
                'Nos conditions évoluent',
                style: AppTextStyles.baloo26,
                textAlign: TextAlign.center,
              ),
              SizedBox(height: 16.h),
              Text(
                "Pour continuer à contribuer (produits, avis, lieux, "
                "signalements), merci d'accepter nos conditions "
                "d'utilisation mises à jour.",
                style: AppTextStyles.bodyRegular15
                    .copyWith(color: Colors.grey[600], height: 1.4),
                textAlign: TextAlign.center,
              ),
              SizedBox(height: 40.h),
              SheetOptionTile(
                card: true,
                icon: Icons.description_outlined,
                title: "Conditions d'utilisation",
                detail: 'À lire sur 321vegan.fr',
                onTap: () => openLegalPage(kTermsUrl),
              ),
              SizedBox(height: 24.h),
              ConsentCheckbox(
                value: _marketingEmails,
                onChanged: _isSaving
                    ? null
                    : (value) => setState(() => _marketingEmails = value),
                label: const [
                  ConsentText('Recevoir des nouvelles de 321 Vegan par mail'),
                ],
                detail: 'Facultatif, désinscription possible à tout moment.',
              ),
              if (_error != null) ...[
                SizedBox(height: AppSpacing.item),
                FormErrorBanner(message: _error!),
              ],
              SizedBox(height: 40.h),
              Row(
                children: [
                  Expanded(
                    child: AppButton(
                      label: 'Plus tard',
                      backgroundColor: Colors.white,
                      foregroundColor: Colors.grey[700]!,
                      borderColor: kBorderDefault,
                      onPressed: _isSaving
                          ? null
                          : () => Navigator.pop(context, false),
                    ),
                  ),
                  SizedBox(width: 16.w),
                  Expanded(
                    child: AppButton(
                      label: "J'accepte",
                      backgroundColor: primary,
                      isLoading: _isSaving,
                      onPressed: _accept,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
