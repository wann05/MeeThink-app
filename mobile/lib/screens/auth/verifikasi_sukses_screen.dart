import 'dart:async';

import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

class VerifikasiSuksesScreen extends StatefulWidget {
  const VerifikasiSuksesScreen({
    super.key,
    required this.hasSession,
    this.onActivateSession,
  });

  final bool hasSession;
  final VoidCallback? onActivateSession;

  @override
  State<VerifikasiSuksesScreen> createState() => _VerifikasiSuksesScreenState();
}

class _VerifikasiSuksesScreenState extends State<VerifikasiSuksesScreen> {
  int _countdown = 10;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_countdown <= 1) {
        timer.cancel();
        setState(() => _countdown = 0);
        _goNext();
      } else {
        setState(() => _countdown -= 1);
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _goNext() {
    if (!mounted) return;
    _timer?.cancel();
    final navigator = Navigator.of(context);
    if (widget.hasSession && widget.onActivateSession != null) {
      widget.onActivateSession!();
    }
    navigator.popUntil((route) => route.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        _goNext();
      },
      child: Scaffold(
      backgroundColor: AppColors.white,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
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
                            'Verifikasi Berhasil',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontFamily: 'Gilroy',
                              fontSize: 32,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textHeading,
                              height: 1.15,
                            ),
                          ),
                          const SizedBox(height: 32),
                          Center(
                            child: Image.asset(
                              'assets/images/verification-success.png',
                              width: 200,
                              fit: BoxFit.contain,
                            ),
                          ),
                          const SizedBox(height: 24),
                          const Text(
                            'Email kamu berhasil diverifikasi. Akun meeThink-mu sudah siap digunakan. Yuk, mulai aktivitasmu!',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontFamily: 'Gilroy',
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                              color: AppColors.black50,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Wrap(
                            alignment: WrapAlignment.center,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              const Text(
                                'Dialihkan ke halaman utama dalam ',
                                style: TextStyle(fontFamily: 'Gilroy', fontSize: 12, fontWeight: FontWeight.w500, color: AppColors.linkText),
                              ),
                              Text(
                                '$_countdown',
                                style: const TextStyle(fontFamily: 'Gilroy', fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.brightPurple),
                              ),
                              const Text(
                                ' detik.',
                                style: TextStyle(fontFamily: 'Gilroy', fontSize: 12, fontWeight: FontWeight.w500, color: AppColors.linkText),
                              ),
                            ],
                          ),
                          const SizedBox(height: 24),
                          SizedBox(
                            height: 48,
                            child: FilledButton(
                              onPressed: _goNext,
                              style: FilledButton.styleFrom(
                                backgroundColor: AppColors.brightPurple,
                                textStyle: const TextStyle(fontFamily: 'Gilroy', fontSize: 14, fontWeight: FontWeight.w500),
                              ),
                              child: const Text('Kembali ke halaman utama'),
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
    ),
    );
  }
}
