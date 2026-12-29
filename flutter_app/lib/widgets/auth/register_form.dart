import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:intl/intl.dart';
import 'package:vegan_app/l10n/l10n.dart';
import 'package:vegan_app/services/language_service.dart';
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
      _veganSinceController.text = DateFormat.yMMMd(LanguageService.formatLocale).format(date);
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
            DateFormat.yMMMd(LanguageService.formatLocale).format(result.date!);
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
            SnackBar(
              content: Text(context.l10n.registerDone),
              backgroundColor: kSemanticSuccess,
            ),
          );
          widget.onRegisterSuccess?.call();
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(context.l10n.registerDoneLogin),
              backgroundColor: kSemanticSuccess,
            ),
          );
          widget.onRegisterSuccess?.call();
        }
      } else {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(result.error ?? context.l10n.registerFailed),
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
              child: Text(context.l10n.registerTitle, style: AppTextStyles.baloo26),
            ),
            SizedBox(height: 32.h),
          ],

          // Email field
          AppTextField(
            controller: _emailController,
            hintText: context.l10n.formEmail,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email],
            validator: (value) {
              if (value == null || value.isEmpty) {
                return context.l10n.formEmailMissing;
              }
              if (!isValidEmail(value)) {
                return context.l10n.formEmailInvalid;
              }
              return null;
            },
          ),
          SizedBox(height: 24.h),

          // Nickname field
          AppTextField(
            controller: _nicknameController,
            hintText: context.l10n.registerNickname,
            autofillHints: const [AutofillHints.username],
            validator: (value) {
              if (value == null || value.isEmpty) {
                return context.l10n.registerNicknameMissing;
              }
              if (value.length < 3) {
                return context.l10n.registerNicknameShort;
              }
              return null;
            },
          ),
          SizedBox(height: 24.h),

          // Vegan since field (optional)
          AppTextField(
            controller: _veganSinceController,
            hintText: context.l10n.registerVeganSince,
            readOnly: true,
            onTap: _pickVeganSince,
            suffixIcon: _veganSince != null
                ? IconButton(
                    tooltip: context.l10n.registerVeganSinceClear,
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
            hintText: context.l10n.settingsPassword,
            obscureText: _obscurePassword,
            autofillHints: const [AutofillHints.newPassword],
            suffixIcon: IconButton(
              tooltip: _obscurePassword
                  ? context.l10n.passwordShow
                  : context.l10n.passwordHide,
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
                return context.l10n.registerPasswordMissing;
              }
              if (value.length < 8) {
                return context.l10n.registerPasswordShort;
              }
              return null;
            },
          ),
          SizedBox(height: 24.h),

          // Confirm password field
          AppTextField(
            controller: _confirmPasswordController,
            hintText: context.l10n.registerPasswordConfirm,
            obscureText: _obscureConfirmPassword,
            autofillHints: const [AutofillHints.newPassword],
            suffixIcon: IconButton(
              tooltip: _obscureConfirmPassword
                  ? context.l10n.passwordShow
                  : context.l10n.passwordHide,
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
                return context.l10n.registerPasswordConfirmMissing;
              }
              if (value != _passwordController.text) {
                return context.l10n.passwordMismatch;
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
            label: [
              ConsentText(context.l10n.registerAccept1),
              ConsentText(context.l10n.registerAccept2, url: kTermsUrl),
              ConsentText(context.l10n.registerAccept3),
              ConsentText(context.l10n.registerAccept4,
                  url: kPrivacyPolicyUrl),
              ConsentText(context.l10n.registerAccept5),
            ],
          ),
          ConsentCheckbox(
            value: _marketingEmails,
            onChanged: _isLoading
                ? null
                : (value) => setState(() => _marketingEmails = value),
            label: [
              ConsentText(context.l10n.consentEmails),
            ],
            detail: context.l10n.consentEmailsDetail,
          ),
          SizedBox(height: 32.h),

          // Register button
          AppButton(
            label: context.l10n.registerButton,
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
                context.l10n.registerHaveAccount,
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
