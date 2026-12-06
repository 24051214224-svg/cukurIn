import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/routing/app_routes.dart';
import '../../core/theme/app_design_tokens.dart';
import '../../core/validators/form_validators.dart';
import '../../models/register_credentials.dart';
import '../../services/auth_exception.dart';
import '../../services/auth_service.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_text_field.dart';
import '../../widgets/cukurin_brand_mark.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key, required this.authService});

  final AuthService authService;

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _fullNameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneNumberController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmationController = TextEditingController();
  bool _isPasswordVisible = false;
  bool _isConfirmationVisible = false;
  bool _isSubmitting = false;

  @override
  void dispose() {
    _fullNameController.dispose();
    _emailController.dispose();
    _phoneNumberController.dispose();
    _passwordController.dispose();
    _confirmationController.dispose();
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
      await widget.authService.register(
        RegisterCredentials(
          fullName: _fullNameController.text.trim(),
          email: _emailController.text.trim(),
          phoneNumber: _phoneNumberController.text.trim(),
          password: _passwordController.text,
        ),
      );
      if (!mounted) {
        return;
      }
      final messenger = ScaffoldMessenger.of(context);
      Navigator.of(context).pushNamedAndRemoveUntil(
        AppRoutes.login,
        ModalRoute.withName(AppRoutes.initial),
      );
      messenger.showSnackBar(
        const SnackBar(content: Text('Pendaftaran berhasil. Silakan masuk.')),
      );
    } on AuthException catch (error) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error.message)));
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
      }
    }
  }

  String? _validateFullName(String? value) {
    final fullName = value?.trim() ?? '';
    if (fullName.isEmpty) {
      return 'Nama lengkap wajib diisi.';
    }
    if (fullName.length < 3) {
      return 'Nama minimal 3 karakter.';
    }
    return null;
  }

  String? _validatePhoneNumber(String? value) {
    final phoneNumber = value?.trim() ?? '';
    if (phoneNumber.length < 10 || phoneNumber.length > 20) {
      return 'Nomor telepon harus terdiri dari 10–20 karakter.';
    }
    return null;
  }

  String? _validatePasswordConfirmation(String? value) {
    if (value == null || value.isEmpty) {
      return 'Konfirmasi password wajib diisi.';
    }
    if (value != _passwordController.text) {
      return 'Konfirmasi password tidak sama.';
    }
    return null;
  }

  void _openLogin() {
    Navigator.of(context).pushNamedAndRemoveUntil(
      AppRoutes.login,
      ModalRoute.withName(AppRoutes.initial),
    );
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
                              colors: [AppColors.deepNavy, AppColors.oceanBlue],
                            ),
                            borderRadius: BorderRadius.circular(AppRadii.card),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.person_add_alt_1_rounded,
                                color: AppColors.cloudWhite,
                                size: 30,
                              ),
                              const SizedBox(width: AppSpacing.space16),
                              Expanded(
                                child: Text(
                                  'Mulai reservasi dan temukan layanan yang cocok.',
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
                                  'Buat Akun Baru',
                                  style: textTheme.headlineSmall?.copyWith(
                                    color: AppColors.deepNavy,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: -0.6,
                                  ),
                                ),
                                const SizedBox(height: AppSpacing.space8),
                                Text(
                                  'Lengkapi data berikut untuk mulai reservasi.',
                                  style: textTheme.bodyMedium?.copyWith(
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                                const SizedBox(height: AppSpacing.space20),
                                Form(
                                  key: _formKey,
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      AppTextField(
                                        label: 'Nama lengkap',
                                        hint: 'Nama sesuai identitas',
                                        controller: _fullNameController,
                                        textInputAction: TextInputAction.next,
                                        prefixIcon: const Icon(
                                          Icons.person_outline,
                                        ),
                                        validator: _validateFullName,
                                        enabled: !_isSubmitting,
                                      ),
                                      const SizedBox(
                                        height: AppSpacing.space12,
                                      ),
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
                                        height: AppSpacing.space12,
                                      ),
                                      AppTextField(
                                        label: 'Nomor telepon',
                                        hint: 'Nomor aktif (10–20 karakter)',
                                        controller: _phoneNumberController,
                                        keyboardType: TextInputType.phone,
                                        textInputAction: TextInputAction.next,
                                        prefixIcon: const Icon(
                                          Icons.phone_outlined,
                                        ),
                                        validator: _validatePhoneNumber,
                                        enabled: !_isSubmitting,
                                      ),
                                      const SizedBox(
                                        height: AppSpacing.space12,
                                      ),
                                      AppTextField(
                                        label: 'Password',
                                        hint: 'Minimal 8 karakter',
                                        controller: _passwordController,
                                        obscureText: !_isPasswordVisible,
                                        textInputAction: TextInputAction.next,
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
                                      ),
                                      const SizedBox(
                                        height: AppSpacing.space12,
                                      ),
                                      AppTextField(
                                        label: 'Konfirmasi password',
                                        hint: 'Ulangi password',
                                        controller: _confirmationController,
                                        obscureText: !_isConfirmationVisible,
                                        textInputAction: TextInputAction.done,
                                        enabled: !_isSubmitting,
                                        prefixIcon: const Icon(
                                          Icons.lock_outline,
                                        ),
                                        suffixIcon: IconButton(
                                          tooltip: _isConfirmationVisible
                                              ? 'Sembunyikan password'
                                              : 'Tampilkan password',
                                          onPressed: _isSubmitting
                                              ? null
                                              : () {
                                                  setState(() {
                                                    _isConfirmationVisible =
                                                        !_isConfirmationVisible;
                                                  });
                                                },
                                          icon: Icon(
                                            _isConfirmationVisible
                                                ? Icons.visibility_off_outlined
                                                : Icons.visibility_outlined,
                                          ),
                                        ),
                                        validator:
                                            _validatePasswordConfirmation,
                                        onSubmitted: (_) => _submit(),
                                      ),
                                      const SizedBox(
                                        height: AppSpacing.space20,
                                      ),
                                      AppButton(
                                        label: 'Daftar',
                                        icon: Icons.person_add_alt_1_rounded,
                                        onPressed: _isSubmitting
                                            ? null
                                            : _submit,
                                        isLoading: _isSubmitting,
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: AppSpacing.space8),
                                Wrap(
                                  alignment: WrapAlignment.center,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    Text(
                                      'Sudah punya akun?',
                                      style: textTheme.bodyMedium?.copyWith(
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                    TextButton(
                                      onPressed: _openLogin,
                                      style: TextButton.styleFrom(
                                        foregroundColor: AppColors.oceanBlue,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: AppSpacing.space8,
                                        ),
                                      ),
                                      child: const Text(
                                        'Masuk',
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
