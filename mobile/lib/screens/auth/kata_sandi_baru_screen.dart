import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/auth_provider.dart';
import '../../services/api_service.dart';
import '../../theme/app_theme.dart';

class KataSandiBaruScreen extends StatefulWidget {
  const KataSandiBaruScreen({super.key, required this.email, required this.otp});

  final String email;
  final String otp;

  @override
  State<KataSandiBaruScreen> createState() => _KataSandiBaruScreenState();
}

class _KataSandiBaruScreenState extends State<KataSandiBaruScreen> {
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();
  final _passwordFocus = FocusNode();
  final _confirmFocus = FocusNode();

  bool _showPassword = false;
  bool _showConfirm = false;
  bool _submitting = false;
  bool _success = false;
  String? _passwordError;
  String? _confirmError;
  String? _generalError;
  Timer? _redirectTimer;

  @override
  void dispose() {
    _redirectTimer?.cancel();
    _passwordController.dispose();
    _confirmController.dispose();
    _passwordFocus.dispose();
    _confirmFocus.dispose();
    super.dispose();
  }

  InputDecoration _decoration({
    required String hint,
    required bool hasError,
    required bool visible,
    required VoidCallback onToggle,
    required String showLabel,
    required String hideLabel,
  }) {
    final border = hasError ? AppColors.red500 : AppColors.inputBorder;
    final focused = hasError ? AppColors.red500 : AppColors.brightPurple;
    return InputDecoration(
      hintText: hint,
      filled: true,
      fillColor: AppColors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      suffixIcon: IconButton(
        onPressed: onToggle,
        tooltip: visible ? hideLabel : showLabel,
        constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
        icon: Icon(
          visible ? Icons.visibility_off_outlined : Icons.visibility_outlined,
          size: 20,
          color: AppColors.linkText,
        ),
      ),
      hintStyle: const TextStyle(
        fontFamily: 'Gilroy',
        fontSize: 14,
        fontWeight: FontWeight.w500,
        color: AppColors.inputPlaceholder,
      ),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(48), borderSide: BorderSide(color: border)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(48), borderSide: BorderSide(color: border)),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(48), borderSide: BorderSide(color: focused, width: 1.5)),
    );
  }

  bool _validate() {
    final password = _passwordController.text;
    final confirm = _confirmController.text;
    String? passwordError;
    String? confirmError;
    if (password.isEmpty) {
      passwordError = 'Kata sandi baru wajib diisi.';
    } else if (password.length < 8) {
      passwordError = 'Kata sandi minimal 8 karakter.';
    }
    if (confirm.isEmpty) {
      confirmError = 'Konfirmasi kata sandi wajib diisi.';
    } else if (confirm != password) {
      confirmError = 'Konfirmasi kata sandi tidak cocok.';
    }
    setState(() {
      _passwordError = passwordError;
      _confirmError = confirmError;
    });
    return passwordError == null && confirmError == null;
  }

  Future<void> _submit() async {
    if (_submitting || _success) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _passwordError = null;
      _confirmError = null;
      _generalError = null;
    });
    if (!_validate()) return;

    setState(() => _submitting = true);
    try {
      await context.read<AuthProvider>().resetPassword(
            email: widget.email,
            otp: widget.otp,
            password: _passwordController.text,
          );
      if (!mounted) return;
      setState(() => _success = true);
      _redirectTimer = Timer(const Duration(milliseconds: 2500), () {
        if (!mounted) return;
        Navigator.of(context).popUntil((route) => route.isFirst);
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.code == 'OTP_EXPIRED' || e.code == 'OTP_NOT_FOUND' || e.code == 'INVALID_OTP') {
        setState(() => _generalError = '${e.message}. Silakan ulangi proses verifikasi.');
      } else {
        setState(() => _generalError = e.message);
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _generalError = 'Gagal memperbarui kata sandi. Silakan coba lagi.');
    } finally {
      if (mounted) setState(() => _submitting = false);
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
                      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Image.asset('assets/images/logo-meethink.png', width: 130),
                          const SizedBox(height: 32),
                          const Text(
                            'Buat Kata Sandi Baru',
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
                          Wrap(
                            alignment: WrapAlignment.center,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              const Text(
                                'Masukkan kata sandi baru untuk akun ',
                                textAlign: TextAlign.center,
                                style: TextStyle(fontFamily: 'Gilroy', fontSize: 14, fontWeight: FontWeight.w500, color: AppColors.black50),
                              ),
                              Text(
                                widget.email,
                                style: const TextStyle(fontFamily: 'Gilroy', fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.textHeading),
                              ),
                            ],
                          ),
                          const SizedBox(height: 32),
                          if (_success) ...[
                            const Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.check_circle_outline, color: Color(0xFF2E7D32), size: 20),
                                SizedBox(width: 8),
                                Flexible(
                                  child: Text(
                                    'Kata sandi berhasil diperbarui.',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(fontFamily: 'Gilroy', fontSize: 14, fontWeight: FontWeight.w500, color: Color(0xFF2E7D32)),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            const Text(
                              'Dialihkan ke halaman masuk dalam beberapa detik.',
                              textAlign: TextAlign.center,
                              style: TextStyle(fontFamily: 'Gilroy', fontSize: 12, fontWeight: FontWeight.w500, color: AppColors.linkText),
                            ),
                            const SizedBox(height: 24),
                            SizedBox(
                              height: 48,
                              child: FilledButton(
                                onPressed: () => Navigator.of(context).popUntil((route) => route.isFirst),
                                style: FilledButton.styleFrom(
                                  backgroundColor: AppColors.brightPurple,
                                  textStyle: const TextStyle(fontFamily: 'Gilroy', fontSize: 14, fontWeight: FontWeight.w500),
                                ),
                                child: const Text('Masuk sekarang'),
                              ),
                            ),
                          ] else ...[
                            const Text('Kata Sandi Baru', style: TextStyle(fontFamily: 'Gilroy', fontSize: 14, fontWeight: FontWeight.w500, color: AppColors.black70)),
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
                                hint: 'Kata Sandi Baru',
                                hasError: _passwordError != null,
                                visible: _showPassword,
                                onToggle: () => setState(() => _showPassword = !_showPassword),
                                showLabel: 'Tampilkan kata sandi',
                                hideLabel: 'Sembunyikan kata sandi',
                              ),
                            ),
                            if (_passwordError != null)
                              Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Text(_passwordError!, style: const TextStyle(fontFamily: 'Gilroy', fontSize: 12, fontWeight: FontWeight.w500, color: AppColors.red500)),
                              ),
                            const SizedBox(height: 16),
                            const Text('Konfirmasi Kata Sandi', style: TextStyle(fontFamily: 'Gilroy', fontSize: 14, fontWeight: FontWeight.w500, color: AppColors.black70)),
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
                                visible: _showConfirm,
                                onToggle: () => setState(() => _showConfirm = !_showConfirm),
                                showLabel: 'Tampilkan konfirmasi kata sandi',
                                hideLabel: 'Sembunyikan konfirmasi kata sandi',
                              ),
                            ),
                            if (_confirmError != null)
                              Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Text(_confirmError!, style: const TextStyle(fontFamily: 'Gilroy', fontSize: 12, fontWeight: FontWeight.w500, color: AppColors.red500)),
                              ),
                            if (_generalError != null)
                              Padding(
                                padding: const EdgeInsets.only(top: 8),
                                child: Text(_generalError!, style: const TextStyle(fontFamily: 'Gilroy', fontSize: 12, fontWeight: FontWeight.w500, color: AppColors.red500)),
                              ),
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
                                child: Text(_submitting ? 'Menyimpan...' : 'Simpan Kata Sandi'),
                              ),
                            ),
                          ],
                          const SizedBox(height: 16),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: InkWell(
                              onTap: () => Navigator.of(context).popUntil((route) => route.isFirst),
                              borderRadius: BorderRadius.circular(6),
                              child: const Padding(
                                padding: EdgeInsets.symmetric(vertical: 12),
                                child: Text(
                                  'Kembali ke halaman masuk',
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
                          ),
                        ],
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
