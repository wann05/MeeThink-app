import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../providers/auth_provider.dart';
import '../../services/api_service.dart';
import '../../theme/app_theme.dart';
import 'verifikasi_email_screen.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  static final RegExp _emailPattern = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');

  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();
  final _nameFocus = FocusNode();
  final _emailFocus = FocusNode();
  final _passwordFocus = FocusNode();
  final _confirmFocus = FocusNode();

  bool _showPassword = false;
  bool _showConfirm = false;
  bool _submitting = false;
  bool _googleSubmitting = false;
  String? _nameError;
  String? _emailError;
  String? _passwordError;
  String? _confirmError;
  String? _generalError;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    _nameFocus.dispose();
    _emailFocus.dispose();
    _passwordFocus.dispose();
    _confirmFocus.dispose();
    super.dispose();
  }

  InputDecoration _decoration({
    required String hint,
    required bool hasError,
    Widget? suffixIcon,
  }) {
    final border = hasError ? AppColors.red500 : AppColors.inputBorder;
    final focused = hasError ? AppColors.red500 : AppColors.brightPurple;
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
        borderSide: BorderSide(color: focused, width: 1.5),
      ),
    );
  }

  bool _validate() {
    final name = _nameController.text.trim();
    final email = _emailController.text.trim();
    final password = _passwordController.text;
    final confirm = _confirmController.text;
    String? nameError;
    String? emailError;
    String? passwordError;
    String? confirmError;

    if (name.isEmpty) nameError = 'Nama wajib diisi.';
    if (email.isEmpty) {
      emailError = 'Email wajib diisi.';
    } else if (!_emailPattern.hasMatch(email)) {
      emailError = 'Format email tidak valid.';
    }
    if (password.isEmpty) {
      passwordError = 'Kata sandi wajib diisi.';
    } else if (password.length < 8) {
      passwordError = 'Kata sandi minimal 8 karakter.';
    }
    if (confirm.isEmpty) {
      confirmError = 'Konfirmasi kata sandi wajib diisi.';
    } else if (confirm != password) {
      confirmError = 'Konfirmasi kata sandi tidak cocok.';
    }

    setState(() {
      _nameError = nameError;
      _emailError = emailError;
      _passwordError = passwordError;
      _confirmError = confirmError;
    });
    return nameError == null &&
        emailError == null &&
        passwordError == null &&
        confirmError == null;
  }

  Future<void> _submit() async {
    if (_submitting || _googleSubmitting) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _nameError = null;
      _emailError = null;
      _passwordError = null;
      _confirmError = null;
      _generalError = null;
    });
    if (!_validate()) return;

    setState(() => _submitting = true);
    final auth = context.read<AuthProvider>();
    final email = _emailController.text.trim();
    try {
      await auth.register(
        name: _nameController.text.trim(),
        email: email,
        password: _passwordController.text,
      );
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => VerifikasiEmailScreen(
            mode: VerifikasiMode.register,
            initialEmail: email,
            initialSent: true,
          ),
        ),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        if (e.code == 'EMAIL_TAKEN') {
          _emailError = e.message;
        } else {
          _generalError = e.message;
        }
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _generalError = 'Registrasi gagal. Silakan coba lagi.');
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _submitGoogle() async {
    if (_submitting || _googleSubmitting) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _nameError = null;
      _emailError = null;
      _passwordError = null;
      _confirmError = null;
      _generalError = null;
      _googleSubmitting = true;
    });
    final auth = context.read<AuthProvider>();
    final success = await auth.loginWithGoogle();
    if (!mounted) return;
    setState(() => _googleSubmitting = false);
    if (success) {
      TextInput.finishAutofillContext();
      Navigator.of(context).popUntil((route) => route.isFirst);
      return;
    }
    final message = auth.errorMessage;
    if (message != null && message.isNotEmpty) {
      setState(() => _generalError = message);
    }
  }

  Widget _label(String text) {
    return Text(
      text,
      style: const TextStyle(
        fontFamily: 'Gilroy',
        fontSize: 14,
        fontWeight: FontWeight.w500,
        color: AppColors.black70,
      ),
    );
  }

  Widget _error(String? text) {
    if (text == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Text(
        text,
        style: const TextStyle(
          fontFamily: 'Gilroy',
          fontSize: 12,
          fontWeight: FontWeight.w500,
          color: AppColors.red500,
        ),
      ),
    );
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
                      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
                      child: AutofillGroup(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Image.asset('assets/images/logo-meethink.png', width: 130),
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
                              'Buat akun dan mulai aktivitasmu',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontFamily: 'Gilroy',
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                                color: AppColors.black50,
                              ),
                            ),
                            const SizedBox(height: 32),
                            _label('Nama'),
                            const SizedBox(height: 6),
                            TextField(
                              controller: _nameController,
                              focusNode: _nameFocus,
                              textInputAction: TextInputAction.next,
                              autofillHints: const [AutofillHints.name],
                              onSubmitted: (_) => _emailFocus.requestFocus(),
                              onChanged: (_) {
                                if (_nameError != null || _generalError != null) {
                                  setState(() {
                                    _nameError = null;
                                    _generalError = null;
                                  });
                                }
                              },
                              style: const TextStyle(fontFamily: 'Gilroy', fontSize: 14, fontWeight: FontWeight.w500, color: AppColors.textHeading),
                              decoration: _decoration(hint: 'Nama', hasError: _nameError != null),
                            ),
                            _error(_nameError),
                            const SizedBox(height: 16),
                            _label('Email'),
                            const SizedBox(height: 6),
                            TextField(
                              controller: _emailController,
                              focusNode: _emailFocus,
                              keyboardType: TextInputType.emailAddress,
                              textInputAction: TextInputAction.next,
                              autocorrect: false,
                              autofillHints: const [AutofillHints.email],
                              onSubmitted: (_) => _passwordFocus.requestFocus(),
                              onChanged: (_) {
                                if (_emailError != null || _generalError != null) {
                                  setState(() {
                                    _emailError = null;
                                    _generalError = null;
                                  });
                                }
                              },
                              style: const TextStyle(fontFamily: 'Gilroy', fontSize: 14, fontWeight: FontWeight.w500, color: AppColors.textHeading),
                              decoration: _decoration(hint: 'Alamat Email', hasError: _emailError != null),
                            ),
                            _error(_emailError),
                            const SizedBox(height: 16),
                            _label('Kata Sandi'),
                            const SizedBox(height: 6),
                            TextField(
                              controller: _passwordController,
                              focusNode: _passwordFocus,
                              obscureText: !_showPassword,
                              textInputAction: TextInputAction.next,
                              autocorrect: false,
                              enableSuggestions: false,
                              autofillHints: const [AutofillHints.newPassword],
                              onSubmitted: (_) => _confirmFocus.requestFocus(),
                              onChanged: (_) {
                                if (_passwordError != null || _generalError != null) {
                                  setState(() {
                                    _passwordError = null;
                                    _generalError = null;
                                  });
                                }
                              },
                              style: const TextStyle(fontFamily: 'Gilroy', fontSize: 14, fontWeight: FontWeight.w500, color: AppColors.textHeading),
                              decoration: _decoration(
                                hint: 'Kata Sandi',
                                hasError: _passwordError != null,
                                suffixIcon: IconButton(
                                  onPressed: () => setState(() => _showPassword = !_showPassword),
                                  tooltip: _showPassword ? 'Sembunyikan kata sandi' : 'Tampilkan kata sandi',
                                  constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                                  icon: Icon(_showPassword ? Icons.visibility_off_outlined : Icons.visibility_outlined, size: 20, color: AppColors.linkText),
                                ),
                              ),
                            ),
                            _error(_passwordError),
                            const SizedBox(height: 16),
                            _label('Konfirmasi Kata Sandi'),
                            const SizedBox(height: 6),
                            TextField(
                              controller: _confirmController,
                              focusNode: _confirmFocus,
                              obscureText: !_showConfirm,
                              textInputAction: TextInputAction.done,
                              autocorrect: false,
                              enableSuggestions: false,
                              autofillHints: const [AutofillHints.newPassword],
                              onSubmitted: (_) => _submit(),
                              onChanged: (_) {
                                if (_confirmError != null || _generalError != null) {
                                  setState(() {
                                    _confirmError = null;
                                    _generalError = null;
                                  });
                                }
                              },
                              style: const TextStyle(fontFamily: 'Gilroy', fontSize: 14, fontWeight: FontWeight.w500, color: AppColors.textHeading),
                              decoration: _decoration(
                                hint: 'Konfirmasi Kata Sandi',
                                hasError: _confirmError != null,
                                suffixIcon: IconButton(
                                  onPressed: () => setState(() => _showConfirm = !_showConfirm),
                                  tooltip: _showConfirm ? 'Sembunyikan konfirmasi kata sandi' : 'Tampilkan konfirmasi kata sandi',
                                  constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                                  icon: Icon(_showConfirm ? Icons.visibility_off_outlined : Icons.visibility_outlined, size: 20, color: AppColors.linkText),
                                ),
                              ),
                            ),
                            _error(_confirmError),
                            if (_generalError != null) ...[
                              const SizedBox(height: 8),
                              Text(
                                _generalError!,
                                style: const TextStyle(fontFamily: 'Gilroy', fontSize: 12, fontWeight: FontWeight.w500, color: AppColors.red500),
                              ),
                            ],
                            const SizedBox(height: 20),
                            SizedBox(
                              height: 48,
                              child: FilledButton(
                                onPressed: _submitting ? null : _submit,
                                style: FilledButton.styleFrom(
                                  backgroundColor: AppColors.brightPurple,
                                  disabledBackgroundColor: AppColors.brightPurple.withValues(alpha: 0.6),
                                  textStyle: const TextStyle(fontFamily: 'Gilroy', fontSize: 14, fontWeight: FontWeight.w500),
                                ),
                                child: Text(_submitting ? 'Memproses...' : 'Daftar'),
                              ),
                            ),
                            const SizedBox(height: 20),
                            const Row(
                              children: [
                                Expanded(child: Divider(color: Color(0xFFE5E5E5))),
                                Padding(
                                  padding: EdgeInsets.symmetric(horizontal: 12),
                                  child: Text('Atau', style: TextStyle(fontFamily: 'Gilroy', fontSize: 12, fontWeight: FontWeight.w500, color: Color(0xFF888888))),
                                ),
                                Expanded(child: Divider(color: Color(0xFFE5E5E5))),
                              ],
                            ),
                            const SizedBox(height: 20),
                            SizedBox(
                              height: 48,
                              child: OutlinedButton.icon(
                                onPressed: (_submitting || _googleSubmitting) ? null : _submitGoogle,
                                style: OutlinedButton.styleFrom(
                                  backgroundColor: AppColors.white,
                                  side: const BorderSide(color: AppColors.inputBorder),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(48)),
                                  textStyle: const TextStyle(fontFamily: 'Gilroy', fontSize: 14, fontWeight: FontWeight.w500),
                                ),
                                icon: _googleSubmitting
                                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                                    : Image.network(
                                        'https://www.gstatic.com/firebasejs/ui/2.0.0/images/auth/google.svg',
                                        width: 18,
                                        height: 18,
                                        errorBuilder: (_, __, ___) => const Icon(Icons.g_mobiledata, color: AppColors.textHeading),
                                      ),
                                label: const Text('Daftar dengan Google', style: TextStyle(color: AppColors.textHeading)),
                              ),
                            ),
                            const SizedBox(height: 20),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Text(
                                  'Sudah punya akun? ',
                                  style: TextStyle(fontFamily: 'Gilroy', fontSize: 12, fontWeight: FontWeight.w500, color: AppColors.linkText),
                                ),
                                InkWell(
                                  onTap: () => Navigator.of(context).pop(),
                                  borderRadius: BorderRadius.circular(8),
                                  child: const Padding(
                                    padding: EdgeInsets.symmetric(horizontal: 2, vertical: 16),
                                    child: Text(
                                      'Masuk',
                                      style: TextStyle(
                                        fontFamily: 'Gilroy',
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.brightPurple,
                                        decoration: TextDecoration.underline,
                                      ),
                                    ),
                                  ),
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
            );
          },
        ),
      ),
    );
  }
}
