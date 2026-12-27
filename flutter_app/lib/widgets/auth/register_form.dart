import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:intl/intl.dart';
import '../../services/auth_service.dart';
import '../../models/auth.dart';
import '../../helpers/email.dart';
import '../../helpers/legal_links.dart';
import '../../helpers/preference_helper.dart';
import '../../themes/app_colors.dart';
import '../../themes/app_text_styles.dart';
import '../shared/app_button.dart';
import '../shared/app_text_field.dart';
import '../shared/vegan_since_date_modal.dart';
import 'consent_checkbox.dart';

class RegisterForm extends StatefulWidget {
  final VoidCallback? onRegisterSuccess;
  final VoidCallback? onSwitchToLogin;
  final bool showTitle;

  const RegisterForm({
    super.key,
    this.onRegisterSuccess,
    this.onSwitchToLogin,
    this.showTitle = true,
  });

  @override
  State<RegisterForm> createState() => _RegisterFormState();
}

class _RegisterFormState extends State<RegisterForm> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _nicknameController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final _veganSinceController = TextEditingController();
  DateTime? _veganSince;
  bool _isLoading = false;
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  // Unticked by default: the terms are required, the emails are not
  bool _acceptTerms = false;
  bool _marketingEmails = false;

  @override
  void initState() {
    super.initState();
    _loadVeganSince();
    for (final c in [
      _emailController,
      _nicknameController,
      _passwordController,
      _confirmPasswordController,
    ]) {
      c.addListener(_onFieldChanged);
    }
  }

  void _onFieldChanged() => setState(() {});

  /// Every required field has a value, the email looks valid and the terms
  /// are accepted (Végane depuis and the emails are optional) — gates the
  /// submit button.
  bool get _canSubmit =>
      isValidEmail(_emailController.text) &&
      _nicknameController.text.trim().isNotEmpty &&
      _passwordController.text.isNotEmpty &&
      _confirmPasswordController.text.isNotEmpty &&
      _acceptTerms;

  @override
  void dispose() {
    _emailController.dispose();
    _nicknameController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _veganSinceController.dispose();
    super.dispose();
  }

  // Carries over a vegan-since date picked as a guest so it isn't lost on signup.
  Future<void> _loadVeganSince() async {
    final date = await PreferencesHelper.getSelectedDateFromPrefs();
    if (!mounted || date == null) return;
    setState(() {
      _veganSince = date;
      _veganSinceController.text = DateFormat.yMMMd('fr_FR').format(date);
    });
  }

  Future<void> _pickVeganSince() async {
    final result = await showModalBottomSheet<VeganDateResult>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => VeganSinceDateModal(initialDate: _veganSince),
    );
    if (result == null) return;

    setState(() {
      if (result.action == VeganDateAction.delete) {
        _veganSince = null;
        _veganSinceController.clear();
      } else {
        _veganSince = result.date;
        _veganSinceController.text =
            DateFormat.yMMMd('fr_FR').format(result.date!);
      }
    });
  }

  Future<void> _handleRegister() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    final nbProductsSent =
        await PreferencesHelper.getTotalSuccessfulSubmissions();

    final email = _emailController.text.trim();
    final password = _passwordController.text;

    final request = RegisterRequest(
      email: email,
      nickname: _nicknameController.text.trim(),
      password: password,
      veganSince: _veganSince,
      nbProductsSent: nbProductsSent,
      acceptTerms: _acceptTerms,
      marketingEmails: _marketingEmails,
    );

    final result = await AuthService.register(request);

    if (mounted) {
      if (result.isSuccess) {
        // Automatically log in the user after successful registration
        final loginRequest = LoginRequest(
          email: email,
          password: password,
        );
        final loginResult = await AuthService.login(loginRequest);

        if (!mounted) return;
        setState(() => _isLoading = false);

        if (loginResult.isSuccess) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Compte créé et connecté avec succès !'),
              backgroundColor: kSemanticSuccess,
            ),
          );
          widget.onRegisterSuccess?.call();
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Compte créé ! Vous pouvez vous connecter.'),
              backgroundColor: kSemanticSuccess,
            ),
          );
          widget.onRegisterSuccess?.call();
        }
      } else {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(result.error ?? 'Erreur lors de l\'inscription'),
            backgroundColor: kSemanticError,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AutofillGroup(
      child: Form(
        key: _formKey,
        child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.showTitle) ...[
            Semantics(
              container: true,
              header: true,
              child: Text('S\'inscrire', style: AppTextStyles.baloo26),
            ),
            SizedBox(height: 32.h),
          ],

          // Email field
          AppTextField(
            controller: _emailController,
            hintText: 'Email',
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email],
            validator: (value) {
              if (value == null || value.isEmpty) {
                return 'Veuillez entrer votre email';
              }
              if (!isValidEmail(value)) {
                return 'Veuillez entrer un email valide';
              }
              return null;
            },
          ),
          SizedBox(height: 24.h),

          // Nickname field
          AppTextField(
            controller: _nicknameController,
            hintText: 'Nom d\'utilisateur',
            autofillHints: const [AutofillHints.username],
            validator: (value) {
              if (value == null || value.isEmpty) {
                return 'Veuillez entrer un nom d\'utilisateur';
              }
              if (value.length < 3) {
                return 'Le nom d\'utilisateur doit contenir au moins 3 caractères';
              }
              return null;
            },
          ),
          SizedBox(height: 24.h),

          // Vegan since field (optional)
          AppTextField(
            controller: _veganSinceController,
            hintText: 'Végane depuis (facultatif)',
            readOnly: true,
            onTap: _pickVeganSince,
            suffixIcon: _veganSince != null
                ? IconButton(
                    tooltip: 'Effacer la date',
                    icon: Icon(Icons.close,
                        size: 40.sp, color: Colors.grey[500]),
                    onPressed: () => setState(() {
                      _veganSince = null;
                      _veganSinceController.clear();
                    }),
                  )
                : Icon(Icons.chevron_right,
                    size: 44.sp, color: Colors.grey[400]),
          ),
          SizedBox(height: 24.h),

          // Password field
          AppTextField(
            controller: _passwordController,
            hintText: 'Mot de passe',
            obscureText: _obscurePassword,
            autofillHints: const [AutofillHints.newPassword],
            suffixIcon: IconButton(
              tooltip: _obscurePassword
                  ? 'Afficher le mot de passe'
                  : 'Masquer le mot de passe',
              icon: Icon(
                _obscurePassword ? Icons.visibility : Icons.visibility_off,
                color: Colors.grey[500],
              ),
              onPressed: () {
                setState(() => _obscurePassword = !_obscurePassword);
              },
            ),
            validator: (value) {
              if (value == null || value.isEmpty) {
                return 'Veuillez entrer un mot de passe';
              }
              if (value.length < 8) {
                return 'Le mot de passe doit contenir au moins 8 caractères';
              }
              return null;
            },
          ),
          SizedBox(height: 24.h),

          // Confirm password field
          AppTextField(
            controller: _confirmPasswordController,
            hintText: 'Confirmer le mot de passe',
            obscureText: _obscureConfirmPassword,
            autofillHints: const [AutofillHints.newPassword],
            suffixIcon: IconButton(
              tooltip: _obscureConfirmPassword
                  ? 'Afficher le mot de passe'
                  : 'Masquer le mot de passe',
              icon: Icon(
                _obscureConfirmPassword
                    ? Icons.visibility
                    : Icons.visibility_off,
                color: Colors.grey[500],
              ),
              onPressed: () {
                setState(
                    () => _obscureConfirmPassword = !_obscureConfirmPassword);
              },
            ),
            validator: (value) {
              if (value == null || value.isEmpty) {
                return 'Veuillez confirmer votre mot de passe';
              }
              if (value != _passwordController.text) {
                return 'Les mots de passe ne correspondent pas';
              }
              return null;
            },
          ),
          SizedBox(height: 24.h),

          ConsentCheckbox(
            value: _acceptTerms,
            onChanged: _isLoading
                ? null
                : (value) => setState(() => _acceptTerms = value),
            label: const [
              ConsentText("J'accepte les "),
              ConsentText("conditions d'utilisation", url: kTermsUrl),
              ConsentText(' de 321 Vegan, et sa '),
              ConsentText('politique de confidentialité',
                  url: kPrivacyPolicyUrl),
              ConsentText(' sur mes données.'),
            ],
          ),
          ConsentCheckbox(
            value: _marketingEmails,
            onChanged: _isLoading
                ? null
                : (value) => setState(() => _marketingEmails = value),
            label: const [
              ConsentText('Recevoir des nouvelles de 321 Vegan par mail'),
            ],
            detail: 'Facultatif, désinscription possible à tout moment.',
          ),
          SizedBox(height: 32.h),

          // Register button
          AppButton(
            label: 'C\'est parti !',
            backgroundColor: Theme.of(context).colorScheme.primary,
            isLoading: _isLoading,
            onPressed: _canSubmit ? _handleRegister : null,
          ),
          SizedBox(height: 24.h),

          // Switch to login
          Center(
            child: TextButton(
              onPressed: widget.onSwitchToLogin,
              child: Text(
                'J\'ai déjà un compte',
                style: TextStyle(
                  fontSize: 40.sp,
                  color: Theme.of(context).colorScheme.primary,
                  fontWeight: FontWeight.w700,
                  decoration: TextDecoration.underline,
                  decorationColor: Theme.of(context).colorScheme.primary,
                ),
              ),
            ),
          ),
          ],
        ),
      ),
    );
  }
}
