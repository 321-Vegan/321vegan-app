import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:vegan_app/l10n/l10n.dart';
import '../../helpers/email.dart';
import '../../services/auth_service.dart';
import '../../models/auth.dart';
import '../../themes/app_colors.dart';
import '../../themes/app_shapes.dart';
import '../../themes/app_text_styles.dart';
import '../shared/app_button.dart';
import '../shared/app_text_field.dart';

class ForgotPasswordForm extends StatefulWidget {
  final VoidCallback? onBackToLogin;

  const ForgotPasswordForm({
    super.key,
    this.onBackToLogin,
  });

  @override
  State<ForgotPasswordForm> createState() => _ForgotPasswordFormState();
}

class _ForgotPasswordFormState extends State<ForgotPasswordForm> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  bool _isLoading = false;
  bool _emailSent = false;

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _handlePasswordReset() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    final request = PasswordResetRequest(
      email: _emailController.text.trim(),
    );

    final result = await AuthService.requestPasswordReset(request);

    if (mounted) {
      setState(() => _isLoading = false);

      if (result.isSuccess) {
        setState(() => _emailSent = true);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(context.l10n.forgotSent),
            backgroundColor: kSemanticSuccess,
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(result.error ?? context.l10n.forgotFailed),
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
            child: Text(context.l10n.forgotTitle, style: AppTextStyles.baloo26),
          ),
          SizedBox(height: 16.h),

          if (!_emailSent) ...[
            Text(
              context.l10n.forgotMessage,
              style: TextStyle(
                fontSize: 42.sp,
                color: Colors.grey[600],
                height: 1.4,
              ),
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
            SizedBox(height: 32.h),

            // Send reset email button
            AppButton(
              label: context.l10n.forgotButton,
              backgroundColor: Theme.of(context).colorScheme.primary,
              isLoading: _isLoading,
              onPressed: _handlePasswordReset,
            ),
          ] else ...[
            // Success message
            Container(
              padding: EdgeInsets.all(24.w),
              decoration: ShapeDecoration(
                color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.08),
                shape: squircleBorder(
                  radius: 24.r,
                  side: BorderSide(
                    color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.3),
                  ),
                ),
              ),
              child: Column(
                children: [
                  Icon(
                    Icons.mark_email_read,
                    size: 64.sp,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  SizedBox(height: 16.h),
                  Text(
                    context.l10n.forgotSentTitle,
                    style: TextStyle(
                      fontSize: 52.sp,
                      fontWeight: FontWeight.bold,
                      color: kTextPrimary,
                    ),
                  ),
                  SizedBox(height: 8.h),
                  Text(
                    context.l10n.forgotSentMessage,
                    style: TextStyle(
                      fontSize: 42.sp,
                      color: Colors.grey[600],
                      height: 1.4,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
            SizedBox(height: 24.h),
          ],

          // Back to login button
          TextButton(
            onPressed: widget.onBackToLogin,
            child: Text(
              context.l10n.forgotBack,
              style: TextStyle(
                fontSize: 44.sp,
                color: Theme.of(context).colorScheme.primary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          ],
        ),
      ),
    );
  }
}
