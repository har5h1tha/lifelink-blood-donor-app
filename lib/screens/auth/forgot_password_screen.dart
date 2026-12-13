import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/colors.dart';
import '../../core/widgets/app_text_field.dart';
import '../../core/widgets/primary_button.dart';
import '../../viewmodels/auth_viewmodel.dart';
import 'auth_validators.dart';

/// Lets a user reset a forgotten password.
/// Firebase emails a link; the user sets the new password on that page.
class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailCtrl = TextEditingController();
  bool _sent = false; // false: show the form, true: show the "check your email" view

  @override
  void initState() {
    super.initState();
    // Clear any old error left from another screen
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<AuthViewModel>().clearError();
    });
  }

  @override
  void dispose() {
    _emailCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return; // stop if the email is invalid
    final ok = await context
        .read<AuthViewModel>()
        .sendPasswordReset(_emailCtrl.text.trim());
    if (ok && mounted) setState(() => _sent = true);
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthViewModel>();
    return Scaffold(
      appBar: AppBar(title: const Text('Forgot password')),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSizes.padding),
            child: _sent ? _sentView(context) : _formView(context, auth),
          ),
        ),
      ),
    );
  }

  Widget _formView(BuildContext context, AuthViewModel auth) {
    final titleStyle =
        Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold);
    return Form(
      key: _formKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Icon(Icons.lock_reset, size: 72, color: Theme.of(context).colorScheme.primary),
          const SizedBox(height: AppSizes.gap),
          Text('Reset your password', textAlign: TextAlign.center, style: titleStyle),
          const SizedBox(height: AppSizes.gap),
          const Text(
            'Enter the email you registered with. We will send you a link to set a new password.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.textSecondary),
          ),
          const SizedBox(height: 24),
          AppTextField(
            controller: _emailCtrl,
            label: 'Email',
            icon: Icons.email_outlined,
            keyboardType: TextInputType.emailAddress,
            validator: validateEmail,
          ),
          if (auth.errorMessage != null) ...[
            const SizedBox(height: AppSizes.gap),
            Text(
              auth.errorMessage!,
              style: const TextStyle(color: AppColors.urgentCritical),
            ),
          ],
          const SizedBox(height: 24),
          PrimaryButton(
            label: 'Send reset link',
            icon: Icons.send,
            isLoading: auth.isLoading,
            onPressed: _submit,
          ),
          const SizedBox(height: AppSizes.gap),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Back to login'),
          ),
        ],
      ),
    );
  }

  Widget _sentView(BuildContext context) {
    final titleStyle =
        Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Icon(Icons.mark_email_read_outlined, size: 72, color: AppColors.success),
        const SizedBox(height: AppSizes.gap),
        Text('Check your email', textAlign: TextAlign.center, style: titleStyle),
        const SizedBox(height: AppSizes.gap),
        Text(
          'If an account exists for ${_emailCtrl.text.trim()}, a password reset link has been sent. '
          'Open the link, set a new password, then log in. Check your spam folder if you do not see it.',
          textAlign: TextAlign.center,
          style: const TextStyle(color: AppColors.textSecondary),
        ),
        const SizedBox(height: 24),
        PrimaryButton(
          label: 'Back to login',
          onPressed: () => Navigator.pop(context),
        ),
        const SizedBox(height: AppSizes.gap),
        TextButton(
          onPressed: () => setState(() => _sent = false),
          child: const Text('Use a different email'),
        ),
      ],
    );
  }
}