import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../providers/auth_provider.dart';
import '../../theme/app_theme.dart';
import 'register_screen.dart';
import 'verifikasi_email_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  static final RegExp _emailPattern = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');

  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final FocusNode _emailFocus = FocusNode();
  final FocusNode _passwordFocus = FocusNode();

  bool _showPassword = false;
  bool _submitting = false;
  bool _googleSubmitting = false;
  String? _emailError;
  String? _passwordError;
  String? _generalError;
  bool _needsVerify = false;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _emailFocus.dispose();
    _passwordFocus.dispose();
    super.dispose();
  }

  InputDecoration _inputDecoration({
    required String hint,
    required bool hasError,
    Widget? suffixIcon,
  }) {
    final border = hasError ? AppColors.red500 : AppColors.inputBorder;
    final focusedBorder = hasError ? AppColors.red500 : AppColors.brightPurple;
    return InputDecoration(
      hintText: hint,
      filled: true,
      fillColor: AppColors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      suffixIcon: suffixIcon,
      hintStyle: const TextStyle(
        fontFamily: 'Gilroy',
        fontSize: 14,
        fontWeight: FontWeight.w500,
        color: AppColors.inputPlaceholder,
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(48),
        borderSide: BorderSide(color: border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(48),
        borderSide: BorderSide(color: border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(48),
        borderSide: BorderSide(color: focusedBorder, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(48),
        borderSide: const BorderSide(color: AppColors.red500),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(48),
        borderSide: const BorderSide(color: AppColors.red500, width: 1.5),
      ),
    );
  }

  Widget _link({
    required String label,
    required VoidCallback onTap,
    Color? color,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 16),
        child: Text(
          label,
          style: TextStyle(
            fontFamily: 'Gilroy',
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: color ?? AppColors.brightPurple,
            decoration: TextDecoration.underline,
          ),
        ),
      ),
    );
  }

  void _goRegister() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const RegisterScreen()),
    );
  }

  void _goForgotPassword() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => const VerifikasiEmailScreen(mode: VerifikasiMode.reset),
      ),
    );
  }

  void _goVerifyNow() {
    final email = _emailController.text.trim();
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => VerifikasiEmailScreen(
          mode: VerifikasiMode.register,
          initialEmail: email,
        ),
      ),
    );
  }

  bool _validate() {
    final email = _emailController.text.trim();
    final password = _passwordController.text;
    String? emailError;
    String? passwordError;

    if (email.isEmpty) {
      emailError = 'Email wajib diisi.';
    } else if (!_emailPattern.hasMatch(email)) {
      emailError = 'Format email tidak valid.';
    }
    if (password.isEmpty) {
      passwordError = 'Kata sandi wajib diisi.';
    }

    setState(() {
      _emailError = emailError;
      _passwordError = passwordError;
    });
    return emailError == null && passwordError == null;
  }

  Future<void> _submit() async {
    if (_submitting || _googleSubmitting) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _emailError = null;
      _passwordError = null;
      _generalError = null;
      _needsVerify = false;
    });
    if (!_validate()) return;

    setState(() => _submitting = true);
    final auth = context.read<AuthProvider>();
    final success = await auth.login(
      _emailController.text.trim(),
      _passwordController.text,
    );
    if (!mounted) return;
    setState(() => _submitting = false);

    if (success) {
      TextInput.finishAutofillContext();
      return;
    }

    final code = auth.errorCode;
    final message = auth.errorMessage ?? 'Gagal masuk. Silakan coba lagi.';
    switch (code) {
      case 'EMAIL_NOT_FOUND':
        setState(() => _emailError = message);
        break;
      case 'WRONG_PASSWORD':
        setState(() => _passwordError = 'Kata sandi anda salah');
        break;
      case 'EMAIL_NOT_VERIFIED':
        setState(() {
          _generalError = message;
          _needsVerify = true;
        });
        break;
      default:
        setState(() => _generalError = message);
    }
  }

  Future<void> _submitGoogle() async {
    if (_submitting || _googleSubmitting) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _emailError = null;
      _passwordError = null;
      _generalError = null;
      _needsVerify = false;
      _googleSubmitting = true;
    });
    final auth = context.read<AuthProvider>();
    final success = await auth.loginWithGoogle();
    if (!mounted) return;
    setState(() => _googleSubmitting = false);
    if (success) {
      TextInput.finishAutofillContext();
      return;
    }
    final message = auth.errorMessage;
    if (message != null && message.isNotEmpty) {
      setState(() => _generalError = message);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.white,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 360),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 24,
                        vertical: 32,
                      ),
                      child: AutofillGroup(
                        child: Form(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Image.asset(
                                'assets/images/logo-meethink.png',
                                width: 130,
                              ),
                              const SizedBox(height: 32),
                              const Text(
                                'Selamat Datang!',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontFamily: 'Gilroy',
                                  fontSize: 32,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textHeading,
                                  height: 1.15,
                                ),
                              ),
                              const SizedBox(height: 12),
                              const Text(
                                'Masuk dan lanjutkan aktivitasmu',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontFamily: 'Gilroy',
                                  fontSize: 14,
                                  fontWeight: FontWeight.w500,
                                  color: AppColors.black50,
                                ),
                              ),
                              const SizedBox(height: 32),
                              const Text(
                                'Email',
                                style: TextStyle(
                                  fontFamily: 'Gilroy',
                                  fontSize: 14,
                                  fontWeight: FontWeight.w500,
                                  color: AppColors.black70,
                                ),
                              ),
                              const SizedBox(height: 6),
                              TextField(
                                controller: _emailController,
                                focusNode: _emailFocus,
                                keyboardType: TextInputType.emailAddress,
                                textInputAction: TextInputAction.next,
                                autocorrect: false,
                                enableSuggestions: true,
                                autofillHints: const [AutofillHints.email],
                                onSubmitted: (_) =>
                                    _passwordFocus.requestFocus(),
                                onChanged: (_) {
                                  if (_emailError != null ||
                                      _generalError != null) {
                                    setState(() {
                                      _emailError = null;
                                      _generalError = null;
                                      _needsVerify = false;
                                    });
                                  }
                                },
                                style: const TextStyle(
                                  fontFamily: 'Gilroy',
                                  fontSize: 14,
                                  fontWeight: FontWeight.w500,
                                  color: AppColors.textHeading,
                                ),
                                decoration: _inputDecoration(
                                  hint: 'Alamat Email',
                                  hasError: _emailError != null,
                                ),
                              ),
                              if (_emailError != null) ...[
                                const SizedBox(height: 6),
                                Text(
                                  _emailError!,
                                  style: const TextStyle(
                                    fontFamily: 'Gilroy',
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                    color: AppColors.red500,
                                  ),
                                ),
                              ],
                              const SizedBox(height: 16),
                              const Text(
                                'Kata Sandi',
                                style: TextStyle(
                                  fontFamily: 'Gilroy',
                                  fontSize: 14,
                                  fontWeight: FontWeight.w500,
                                  color: AppColors.black70,
                                ),
                              ),
                              const SizedBox(height: 6),
                              TextField(
                                controller: _passwordController,
                                focusNode: _passwordFocus,
                                obscureText: !_showPassword,
                                textInputAction: TextInputAction.done,
                                autocorrect: false,
                                enableSuggestions: false,
                                autofillHints: const [AutofillHints.password],
                                onSubmitted: (_) => _submit(),
                                onChanged: (_) {
                                  if (_passwordError != null ||
                                      _generalError != null) {
                                    setState(() {
                                      _passwordError = null;
                                      _generalError = null;
                                      _needsVerify = false;
                                    });
                                  }
                                },
                                style: const TextStyle(
                                  fontFamily: 'Gilroy',
                                  fontSize: 14,
                                  fontWeight: FontWeight.w500,
                                  color: AppColors.textHeading,
                                ),
                                decoration: _inputDecoration(
                                  hint: 'Kata Sandi',
                                  hasError: _passwordError != null,
                                  suffixIcon: IconButton(
                                    onPressed: () => setState(
                                      () => _showPassword = !_showPassword,
                                    ),
                                    tooltip: _showPassword
                                        ? 'Sembunyikan kata sandi'
                                        : 'Tampilkan kata sandi',
                                    visualDensity: VisualDensity.compact,
                                    constraints: const BoxConstraints(
                                      minWidth: 44,
                                      minHeight: 44,
                                    ),
                                    icon: Icon(
                                      _showPassword
                                          ? Icons.visibility_off_outlined
                                          : Icons.visibility_outlined,
                                      size: 20,
                                      color: AppColors.linkText,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 2),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  Expanded(
                                    child: Text(
                                      _passwordError ?? '',
                                      style: const TextStyle(
                                        fontFamily: 'Gilroy',
                                        fontSize: 12,
                                        fontWeight: FontWeight.w500,
                                        color: AppColors.red500,
                                      ),
                                    ),
                                  ),
                                  _link(
                                    label: 'Lupa kata sandi',
                                    onTap: _goForgotPassword,
                                  ),
                                ],
                              ),
                              if (_generalError != null) ...[
                                const SizedBox(height: 4),
                                Text(
                                  _generalError!,
                                  style: const TextStyle(
                                    fontFamily: 'Gilroy',
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                    color: AppColors.red500,
                                  ),
                                ),
                                if (_needsVerify)
                                  Align(
                                    alignment: Alignment.centerLeft,
                                    child: _link(
                                      label: 'Verifikasi email sekarang',
                                      onTap: _goVerifyNow,
                                    ),
                                  ),
                              ],
                              const SizedBox(height: 12),
                              SizedBox(
                                height: 48,
                                child: FilledButton(
                                  onPressed:
                                      _submitting ? null : _submit,
                                  style: FilledButton.styleFrom(
                                    backgroundColor: AppColors.brightPurple,
                                    disabledBackgroundColor:
                                        AppColors.brightPurple.withValues(
                                      alpha: 0.6,
                                    ),
                                    textStyle: const TextStyle(
                                      fontFamily: 'Gilroy',
                                      fontSize: 14,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                  child: Text(
                                    _submitting ? 'Memproses...' : 'Masuk',
                                  ),
                                ),
                              ),
                              const SizedBox(height: 20),
                              Row(
                                children: const [
                                  Expanded(child: Divider(color: Color(0xFFE5E5E5))),
                                  Padding(
                                    padding: EdgeInsets.symmetric(horizontal: 12),
                                    child: Text(
                                      'Atau',
                                      style: TextStyle(
                                        fontFamily: 'Gilroy',
                                        fontSize: 12,
                                        fontWeight: FontWeight.w500,
                                        color: Color(0xFF888888),
                                      ),
                                    ),
                                  ),
                                  Expanded(child: Divider(color: Color(0xFFE5E5E5))),
                                ],
                              ),
                              const SizedBox(height: 20),
                              SizedBox(
                                height: 48,
                                child: OutlinedButton.icon(
                                  onPressed: _submitting ? null : _submitGoogle,
                                  style: OutlinedButton.styleFrom(
                                    backgroundColor: AppColors.white,
                                    side: const BorderSide(color: AppColors.inputBorder),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(48),
                                    ),
                                    textStyle: const TextStyle(
                                      fontFamily: 'Gilroy',
                                      fontSize: 14,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                  icon: _googleSubmitting
                                      ? const SizedBox(
                                          width: 18,
                                          height: 18,
                                          child: CircularProgressIndicator(strokeWidth: 2),
                                        )
                                      : Image.network(
                                          'https://www.gstatic.com/firebasejs/ui/2.0.0/images/auth/google.svg',
                                          width: 18,
                                          height: 18,
                                          errorBuilder: (_, __, ___) => const Icon(Icons.g_mobiledata, color: AppColors.textHeading),
                                        ),
                                  label: const Text(
                                    'Login dengan Google',
                                    style: TextStyle(color: AppColors.textHeading),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 20),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    'Belum punya akun? ',
                                    style: const TextStyle(
                                      fontFamily: 'Gilroy',
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                      color: AppColors.linkText,
                                    ),
                                  ),
                                  _link(
                                    label: 'Daftar',
                                    onTap: _goRegister,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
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
