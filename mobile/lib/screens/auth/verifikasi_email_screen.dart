import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../providers/auth_provider.dart';
import '../../services/api_service.dart';
import '../../theme/app_theme.dart';
import 'kata_sandi_baru_screen.dart';
import 'verifikasi_sukses_screen.dart';

enum VerifikasiMode { register, reset }

class VerifikasiEmailScreen extends StatefulWidget {
  const VerifikasiEmailScreen({
    super.key,
    required this.mode,
    this.initialEmail = '',
    this.initialSent = false,
  });

  final VerifikasiMode mode;
  final String initialEmail;
  final bool initialSent;

  @override
  State<VerifikasiEmailScreen> createState() => _VerifikasiEmailScreenState();
}

class _VerifikasiEmailScreenState extends State<VerifikasiEmailScreen> {
  static final RegExp _emailPattern = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');

  final _emailController = TextEditingController();
  final List<TextEditingController> _otpControllers =
      List.generate(6, (_) => TextEditingController());
  final List<FocusNode> _otpFocusNodes = List.generate(6, (_) => FocusNode());
  final FocusNode _emailFocus = FocusNode();

  bool _emailSent = false;
  bool _sending = false;
  bool _submitting = false;
  int _cooldown = 0;
  Timer? _timer;
  String? _emailError;
  String? _otpError;
  String? _generalError;
  String? _info;

  @override
  void initState() {
    super.initState();
    _emailController.text = widget.initialEmail;
    if (widget.mode == VerifikasiMode.register &&
        widget.initialEmail.trim().isNotEmpty) {
      _emailSent = true;
      if (widget.initialSent) _startCooldown(60);
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _emailController.dispose();
    _emailFocus.dispose();
    for (final c in _otpControllers) {
      c.dispose();
    }
    for (final f in _otpFocusNodes) {
      f.dispose();
    }
    super.dispose();
  }

  void _startCooldown(int seconds) {
    _timer?.cancel();
    setState(() => _cooldown = seconds);
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_cooldown <= 1) {
        timer.cancel();
        setState(() => _cooldown = 0);
      } else {
        setState(() => _cooldown -= 1);
      }
    });
  }

  String get _title => widget.mode == VerifikasiMode.reset
      ? 'Atur Ulang Kata Sandi'
      : 'Verifikasi Akunmu';

  String get _submitLabel =>
      widget.mode == VerifikasiMode.reset ? 'Lanjutkan' : 'Verifikasi Akun';

  bool _validateEmail() {
    final email = _emailController.text.trim();
    if (email.isEmpty) {
      setState(() => _emailError = 'Email wajib diisi.');
      return false;
    }
    if (!_emailPattern.hasMatch(email)) {
      setState(() => _emailError = 'Format email tidak valid.');
      return false;
    }
    return true;
  }

  int? _parseCooldownFromMessage(String? message) {
    if (message == null) return null;
    final match = RegExp(r'Tunggu (\d+) detik').firstMatch(message);
    if (match == null) return null;
    return int.tryParse(match.group(1)!);
  }

  Future<void> _sendCode() async {
    if (_sending || _cooldown > 0) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _emailError = null;
      _otpError = null;
      _generalError = null;
      _info = null;
    });
    if (!_validateEmail()) return;

    setState(() => _sending = true);
    final auth = context.read<AuthProvider>();
    final email = _emailController.text.trim();
    try {
      final res = widget.mode == VerifikasiMode.reset
          ? await auth.forgotPassword(email)
          : await auth.sendOtp(email);
      if (!mounted) return;
      setState(() {
        _emailSent = true;
        _info = 'Kode OTP telah dikirim ke ${res.email}.';
        for (final c in _otpControllers) {
          c.clear();
        }
      });
      _startCooldown(res.cooldownSeconds > 0 ? res.cooldownSeconds : 60);
      _otpFocusNodes.first.requestFocus();
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.code == 'OTP_COOLDOWN') {
        final seconds = _parseCooldownFromMessage(e.message) ?? 60;
        setState(() {
          _emailSent = true;
          _info = e.message;
        });
        _startCooldown(seconds);
      } else if (e.code == 'EMAIL_NOT_FOUND' || e.code == 'EMAIL_NOT_VERIFIED') {
        setState(() => _emailError = e.message);
      } else {
        setState(() => _generalError = e.message);
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _generalError = 'Gagal mengirim kode OTP.');
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  void _onOtpChanged(int index, String value) {
    final digits = value.replaceAll(RegExp(r'\D'), '');
    if (digits.length > 1) {
      _handlePaste(digits);
      return;
    }
    final digit = digits;
    _otpControllers[index].value = TextEditingValue(
      text: digit,
      selection: TextSelection.collapsed(offset: digit.length),
    );
    if (_otpError != null || _generalError != null) {
      setState(() {
        _otpError = null;
        _generalError = null;
      });
    }
    if (digit.isNotEmpty && index < 5) {
      _otpFocusNodes[index + 1].requestFocus();
    }
  }

  void _handlePaste(String raw) {
    final text = raw.replaceAll(RegExp(r'\D'), '');
    if (text.isEmpty) return;
    final chars = text.split('').take(6).toList();
    for (var i = 0; i < 6; i++) {
      _otpControllers[i].text = i < chars.length ? chars[i] : '';
    }
    setState(() {
      _otpError = null;
      _generalError = null;
    });
    final target = chars.length >= 6 ? 5 : chars.length;
    _otpFocusNodes[target.clamp(0, 5)].requestFocus();
  }

  void _onOtpKey(int index, KeyEvent event) {
    if (event is! KeyDownEvent) return;
    if (event.logicalKey == LogicalKeyboardKey.backspace &&
        _otpControllers[index].text.isEmpty &&
        index > 0) {
      _otpFocusNodes[index - 1].requestFocus();
      _otpControllers[index - 1].clear();
    }
  }

  String get _otpCode => _otpControllers.map((c) => c.text).join();

  Future<void> _submit() async {
    if (_submitting) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _otpError = null;
      _generalError = null;
      _info = null;
    });
    final otp = _otpCode;
    if (!RegExp(r'^\d{6}$').hasMatch(otp)) {
      setState(() => _otpError = 'Masukkan 6 digit kode OTP.');
      return;
    }

    setState(() => _submitting = true);
    final auth = context.read<AuthProvider>();
    final email = _emailController.text.trim();
    try {
      if (widget.mode == VerifikasiMode.reset) {
        final verifiedEmail = await auth.verifyResetOtp(email: email, otp: otp);
        if (!mounted) return;
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (_) => KataSandiBaruScreen(email: verifiedEmail, otp: otp),
          ),
        );
      } else {
        final result = await auth.verifyOtp(email: email, otp: otp);
        if (!mounted) return;
        final hasSession = result.user != null &&
            result.accessToken != null &&
            result.accessToken!.isNotEmpty;
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(
            builder: (_) => VerifikasiSuksesScreen(
              hasSession: hasSession,
              onActivateSession: hasSession ? auth.activateSession : null,
            ),
          ),
          (route) => route.isFirst,
        );
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.code == 'EMAIL_VERIFIED' && widget.mode == VerifikasiMode.register) {
        Navigator.of(context).popUntil((route) => route.isFirst);
      } else if (e.code == 'OTP_EXPIRED') {
        setState(() => _otpError = 'Kode OTP sudah kedaluwarsa. Silakan kirim ulang.');
      } else if (e.code == 'INVALID_OTP' || e.code == 'OTP_NOT_FOUND') {
        setState(() => _otpError = e.message);
      } else if (e.code == 'EMAIL_NOT_FOUND' || e.code == 'EMAIL_NOT_VERIFIED') {
        setState(() => _emailError = e.message);
      } else {
        setState(() => _generalError = e.message);
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _generalError = 'Verifikasi gagal.');
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  void _changeEmail() {
    _timer?.cancel();
    setState(() {
      _emailSent = false;
      _cooldown = 0;
      _otpError = null;
      _generalError = null;
      _info = null;
      for (final c in _otpControllers) {
        c.clear();
      }
    });
  }

  InputDecoration _emailDecoration() {
    final hasError = _emailError != null;
    final border = hasError ? AppColors.red500 : AppColors.inputBorder;
    final focused = hasError ? AppColors.red500 : AppColors.brightPurple;
    return InputDecoration(
      hintText: 'Alamat Email',
      filled: true,
      fillColor: AppColors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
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
                          Text(
                            _title,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontFamily: 'Gilroy',
                              fontSize: 32,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textHeading,
                              height: 1.15,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            _emailSent
                                ? 'Kode verifikasi 6 digit telah dikirim ke email kamu. Masukkan kode tersebut untuk melanjutkan.'
                                : 'Masukkan email terdaftar. Kami akan mengirim kode verifikasi 6 digit.',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontFamily: 'Gilroy',
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                              color: AppColors.black50,
                            ),
                          ),
                          const SizedBox(height: 32),
                          if (!_emailSent) ...[
                            const Text(
                              'Email',
                              style: TextStyle(fontFamily: 'Gilroy', fontSize: 14, fontWeight: FontWeight.w500, color: AppColors.black70),
                            ),
                            const SizedBox(height: 6),
                            TextField(
                              controller: _emailController,
                              focusNode: _emailFocus,
                              keyboardType: TextInputType.emailAddress,
                              textInputAction: TextInputAction.done,
                              autocorrect: false,
                              autofillHints: const [AutofillHints.email],
                              onSubmitted: (_) => _sendCode(),
                              onChanged: (_) {
                                if (_emailError != null || _generalError != null) {
                                  setState(() {
                                    _emailError = null;
                                    _generalError = null;
                                  });
                                }
                              },
                              style: const TextStyle(fontFamily: 'Gilroy', fontSize: 14, fontWeight: FontWeight.w500, color: AppColors.textHeading),
                              decoration: _emailDecoration(),
                            ),
                            if (_emailError != null)
                              Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Text(_emailError!, style: const TextStyle(fontFamily: 'Gilroy', fontSize: 12, fontWeight: FontWeight.w500, color: AppColors.red500)),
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
                                onPressed: _sending ? null : _sendCode,
                                style: FilledButton.styleFrom(
                                  backgroundColor: AppColors.brightPurple,
                                  disabledBackgroundColor: AppColors.brightPurple.withValues(alpha: 0.6),
                                  textStyle: const TextStyle(fontFamily: 'Gilroy', fontSize: 14, fontWeight: FontWeight.w500),
                                ),
                                child: Text(_sending ? 'Mengirim...' : 'Kirim Kode OTP'),
                              ),
                            ),
                          ] else ...[
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: List.generate(6, (index) {
                                return Container(
                                  width: 44,
                                  height: 56,
                                  margin: EdgeInsets.only(right: index == 5 ? 0 : 8),
                                  child: KeyboardListener(
                                    focusNode: _otpFocusNodes[index],
                                    onKeyEvent: (e) => _onOtpKey(index, e),
                                    child: TextField(
                                      controller: _otpControllers[index],
                                      textAlign: TextAlign.center,
                                      keyboardType: TextInputType.number,
                                      textInputAction: index == 5 ? TextInputAction.done : TextInputAction.next,
                                      inputFormatters: [
                                        FilteringTextInputFormatter.digitsOnly,
                                        LengthLimitingTextInputFormatter(6),
                                      ],
                                      onChanged: (v) => _onOtpChanged(index, v),
                                      onSubmitted: (_) {
                                        if (index < 5) {
                                          _otpFocusNodes[index + 1].requestFocus();
                                        } else {
                                          _submit();
                                        }
                                      },
                                      style: const TextStyle(
                                        fontFamily: 'Gilroy',
                                        fontSize: 22,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.textHeading,
                                      ),
                                      decoration: InputDecoration(
                                        counterText: '',
                                        contentPadding: EdgeInsets.zero,
                                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: _otpError != null ? AppColors.red500 : AppColors.inputBorder)),
                                        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: _otpError != null ? AppColors.red500 : AppColors.inputBorder)),
                                        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: _otpError != null ? AppColors.red500 : AppColors.brightPurple, width: 1.5)),
                                      ),
                                    ),
                                  ),
                                );
                              }),
                            ),
                            if (_otpError != null)
                              Padding(
                                padding: const EdgeInsets.only(top: 8),
                                child: Text(_otpError!, textAlign: TextAlign.center, style: const TextStyle(fontFamily: 'Gilroy', fontSize: 12, fontWeight: FontWeight.w500, color: AppColors.red500)),
                              ),
                            if (_info != null)
                              Padding(
                                padding: const EdgeInsets.only(top: 8),
                                child: Text(_info!, textAlign: TextAlign.center, style: const TextStyle(fontFamily: 'Gilroy', fontSize: 12, fontWeight: FontWeight.w500, color: AppColors.brightPurple)),
                              ),
                            if (_generalError != null)
                              Padding(
                                padding: const EdgeInsets.only(top: 8),
                                child: Text(_generalError!, textAlign: TextAlign.center, style: const TextStyle(fontFamily: 'Gilroy', fontSize: 12, fontWeight: FontWeight.w500, color: AppColors.red500)),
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
                                child: Text(_submitting ? 'Memverifikasi...' : _submitLabel),
                              ),
                            ),
                            const SizedBox(height: 16),
                            Row(
                              children: [
                                Expanded(
                                  child: Wrap(
                                    crossAxisAlignment: WrapCrossAlignment.center,
                                    children: [
                                      const Text(
                                        'Tidak menerima kode? ',
                                        style: TextStyle(fontFamily: 'Gilroy', fontSize: 12, fontWeight: FontWeight.w500, color: AppColors.linkText),
                                      ),
                                      InkWell(
                                        onTap: (_cooldown > 0 || _sending) ? null : _sendCode,
                                        borderRadius: BorderRadius.circular(6),
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(vertical: 8),
                                          child: Text(
                                            _cooldown > 0
                                                ? 'Kirim ulang dalam $_cooldown detik'
                                                : (_sending ? 'Mengirim...' : 'Kirim ulang'),
                                            style: TextStyle(
                                              fontFamily: 'Gilroy',
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                              color: (_cooldown > 0 || _sending) ? const Color(0xFFB3B3B3) : AppColors.brightPurple,
                                              decoration: (_cooldown > 0 || _sending) ? TextDecoration.none : TextDecoration.underline,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                InkWell(
                                  onTap: _changeEmail,
                                  borderRadius: BorderRadius.circular(6),
                                  child: const Padding(
                                    padding: EdgeInsets.symmetric(vertical: 8, horizontal: 2),
                                    child: Text(
                                      'Ganti email',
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
                          const SizedBox(height: 8),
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
