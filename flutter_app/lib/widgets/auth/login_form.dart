import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:vegan_app/l10n/l10n.dart';
import '../../helpers/email.dart';
import '../../services/auth_service.dart';
import '../../models/auth.dart';
import '../../themes/app_colors.dart';
import '../../themes/app_text_styles.dart';
import '../shared/app_button.dart';
import '../shared/app_text_field.dart';

class LoginForm extends StatefulWidget {
  final VoidCallback? onLoginSuccess;
  final VoidCallback? onSwitchToRegister;
  final VoidCallback? onSwitchToForgotPassword;

  const LoginForm({
    super.key,
    this.onLoginSuccess,
    this.onSwitchToRegister,
    this.onSwitchToForgotPassword,
  });

  @override
  State<LoginForm> createState() => _LoginFormState();
}

class _LoginFormState extends State<LoginForm> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isLoading = false;
  bool _obscurePassword = true;

  @override
  void initState() {
    super.initState();
    _emailController.addListener(_onFieldChanged);
    _passwordController.addListener(_onFieldChanged);
  }

  void _onFieldChanged() => setState(() {});

  /// Every required field has a value and the email looks valid — gates the
  /// submit button.
  bool get _canSubmit =>
      isValidEmail(_emailController.text) &&
      _passwordController.text.isNotEmpty;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _handleLogin() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    final request = LoginRequest(
      email: _emailController.text.trim(),
      password: _passwordController.text,
    );

    final result = await AuthService.login(request);

    if (mounted) {
      setState(() => _isLoading = false);

      if (result.isSuccess) {
        ScaffoldMessenger.of(context).showSnackBar(
         SnackBar(
            content: Text(context.l10n.loginDone),
            backgroundColor: kSemanticSuccess,
          ),
        );
        widget.onLoginSuccess?.call();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(result.error ?? context.l10n.loginFailed),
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
          Semantics(
            container: true,
            header: true,
            child: Text(context.l10n.loginTitle, style: AppTextStyles.baloo26),
          ),
          SizedBox(height: 32.h),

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
          SizedBox(height: 16.h),

          // Password field
          AppTextField(
            controller: _passwordController,
            hintText: context.l10n.settingsPassword,
            obscureText: _obscurePassword,
            autofillHints: const [AutofillHints.password],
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
                return context.l10n.formPasswordMissing;
              }
              return null;
            },
          ),
          SizedBox(height: 8.h),

          // Forgot password link
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: widget.onSwitchToForgotPassword,
              child: Text(
                context.l10n.loginForgot,
                style: TextStyle(
                  fontSize: 40.sp,
                  fontWeight: FontWeight.w600,
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
            ),
          ),
          SizedBox(height: 24.h),

          // Login button
          AppButton(
            label: context.l10n.sendLoginButton,
            backgroundColor: Theme.of(context).colorScheme.primary,
            isLoading: _isLoading,
            onPressed: _canSubmit ? _handleLogin : null,
          ),
          SizedBox(height: 24.h),

          // Switch to register
          Center(
            child: TextButton(
              onPressed: widget.onSwitchToRegister,
              child: Text(
                context.l10n.loginNoAccount,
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
