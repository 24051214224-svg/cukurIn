import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/routing/app_routes.dart';
import '../../core/theme/app_design_tokens.dart';
import '../../core/validators/form_validators.dart';
import '../../models/login_credentials.dart';
import '../../services/auth_exception.dart';
import '../../services/auth_service.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_text_field.dart';
import '../../widgets/cukurin_brand_mark.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, required this.authService});

  final AuthService authService;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isPasswordVisible = false;
  bool _isSubmitting = false;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_isSubmitting) {
      return;
    }
    if (!_formKey.currentState!.validate()) {
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() {
      _isSubmitting = true;
    });
    try {
      final session = await widget.authService.login(
        LoginCredentials(
          email: _emailController.text.trim(),
          password: _passwordController.text,
        ),
      );
      if (!mounted) {
        return;
      }
      Navigator.of(context).pushNamedAndRemoveUntil(
        AppRoutes.session,
        (route) => route.isFirst,
        arguments: session.user,
      );
    } on AuthException catch (error) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.message)),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
      }
    }
  }

  void _openRegister() {
    Navigator.of(context).pushNamed(AppRoutes.register);
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: AppColors.warmIvory,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.space24,
                vertical: AppSpacing.space24,
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 520),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: constraints.maxHeight > 48
                          ? constraints.maxHeight - 48
                          : 0,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Row(
                          children: [
                            const CukurinBrandMark(size: 48),
                            const SizedBox(width: AppSpacing.space12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'CukurIn',
                                    style: textTheme.titleLarge?.copyWith(
                                      color: AppColors.deepNavy,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: -0.5,
                                    ),
                                  ),
                                  Text(
                                    'BARBERSHOP BOOKING',
                                    style: textTheme.labelSmall?.copyWith(
                                      color: AppColors.oceanBlue,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 1.1,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.space24),
                        Container(
                          padding: const EdgeInsets.all(AppSpacing.space20),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [
                                AppColors.deepNavy,
                                AppColors.oceanBlue,
                              ],
                            ),
                            borderRadius: BorderRadius.circular(AppRadii.card),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.calendar_month_rounded,
                                color: AppColors.cloudWhite,
                                size: 30,
                              ),
                              const SizedBox(width: AppSpacing.space16),
                              Expanded(
                                child: Text(
                                  'Atur jadwal cukur dengan lebih mudah.',
                                  style: textTheme.titleMedium?.copyWith(
                                    color: AppColors.cloudWhite,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.space16),
                        Card(
                          color: AppColors.cloudWhite,
                          elevation: AppElevation.raised,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(AppRadii.card),
                            side: const BorderSide(color: AppColors.border),
                          ),
                          child: Padding(
                            padding: EdgeInsets.all(
                              constraints.maxWidth < 380
                                  ? AppSpacing.space16
                                  : AppSpacing.space24,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(
                                  'Selamat Datang Kembali!',
                                  style: textTheme.headlineSmall?.copyWith(
                                    color: AppColors.deepNavy,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: -0.6,
                                  ),
                                ),
                                const SizedBox(height: AppSpacing.space8),
                                Text(
                                  'Masuk untuk melanjutkan reservasi cukur Anda.',
                                  style: textTheme.bodyMedium?.copyWith(
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                                const SizedBox(height: AppSpacing.space24),
                                Form(
                                  key: _formKey,
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      AppTextField(
                                        label: 'Email',
                                        hint: 'nama@email.com',
                                        controller: _emailController,
                                        keyboardType:
                                            TextInputType.emailAddress,
                                        textInputAction: TextInputAction.next,
                                        prefixIcon: const Icon(
                                          Icons.email_outlined,
                                        ),
                                        validator: FormValidators.email,
                                        enabled: !_isSubmitting,
                                      ),
                                      const SizedBox(
                                        height: AppSpacing.space16,
                                      ),
                                      AppTextField(
                                        label: 'Password',
                                        hint: 'Masukkan password Anda',
                                        controller: _passwordController,
                                        obscureText: !_isPasswordVisible,
                                        textInputAction: TextInputAction.done,
                                        enabled: !_isSubmitting,
                                        prefixIcon: const Icon(
                                          Icons.lock_outline,
                                        ),
                                        suffixIcon: IconButton(
                                          tooltip: _isPasswordVisible
                                              ? 'Sembunyikan password'
                                              : 'Tampilkan password',
                                          onPressed: _isSubmitting
                                              ? null
                                              : () {
                                                  setState(() {
                                                    _isPasswordVisible =
                                                        !_isPasswordVisible;
                                                  });
                                                },
                                          icon: Icon(
                                            _isPasswordVisible
                                                ? Icons.visibility_off_outlined
                                                : Icons.visibility_outlined,
                                          ),
                                        ),
                                        validator: FormValidators.password,
                                        onSubmitted: (_) => _submit(),
                                      ),
                                      const SizedBox(
                                        height: AppSpacing.space24,
                                      ),
                                      AppButton(
                                        label: 'Masuk',
                                        icon: Icons.login_rounded,
                                        onPressed: _isSubmitting ? null : _submit,
                                        isLoading: _isSubmitting,
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: AppSpacing.space12),
                                Wrap(
                                  alignment: WrapAlignment.center,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    Text(
                                      'Belum punya akun?',
                                      style: textTheme.bodyMedium?.copyWith(
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                    TextButton(
                                      onPressed: _openRegister,
                                      style: TextButton.styleFrom(
                                        foregroundColor: AppColors.oceanBlue,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: AppSpacing.space8,
                                        ),
                                      ),
                                      child: const Text(
                                        'Daftar',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
