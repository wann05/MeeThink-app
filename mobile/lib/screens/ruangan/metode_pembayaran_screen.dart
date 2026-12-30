import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../main.dart';
import '../../providers/auth_provider.dart';
import '../../services/api_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/format.dart';
import '../../utils/pembayaran_lifecycle.dart';
import '../../widgets/pembayaran/payment_components.dart';
import '../auth/login_screen.dart';
import 'detail_pesanan_screen.dart';
import 'tinjauan_pesanan_screen.dart';

class MetodePembayaranItem {
  const MetodePembayaranItem({
    required this.id,
    required this.name,
    required this.shortName,
    required this.type,
    required this.mark,
    required this.color,
  });

  final String id;
  final String name;
  final String shortName;
  final String type; // 'bank' | 'qris'
  final String mark;
  final Color color;

  bool get isBank => type == 'bank';
  bool get isQris => type == 'qris';

  static const Map<String, MetodePembayaranItem> defaults = {
    'bca': MetodePembayaranItem(
      id: 'bca',
      name: 'BCA Virtual Account',
      shortName: 'BCA',
      type: 'bank',
      mark: 'BCA',
      color: Color(0xFF0A5BA9),
    ),
    'bri': MetodePembayaranItem(
      id: 'bri',
      name: 'BRI Virtual Account',
      shortName: 'BRI',
      type: 'bank',
      mark: 'BRI',
      color: Color(0xFF00529C),
    ),
    'bni': MetodePembayaranItem(
      id: 'bni',
      name: 'BNI Virtual Account',
      shortName: 'BNI',
      type: 'bank',
      mark: 'BNI',
      color: Color(0xFF00697C),
    ),
    'mandiri': MetodePembayaranItem(
      id: 'mandiri',
      name: 'Mandiri Virtual Account',
      shortName: 'Mandiri',
      type: 'bank',
      mark: 'mandiri',
      color: Color(0xFF003D79),
    ),
    'qris': MetodePembayaranItem(
      id: 'qris',
      name: 'QRIS',
      shortName: 'QRIS',
      type: 'qris',
      mark: 'QRIS',
      color: Color(0xFF111111),
    ),
  };

  static List<MetodePembayaranItem> get defaultList =>
      defaults.values.toList(growable: false);

  static MetodePembayaranItem? fromApi(Map<String, dynamic> json) {
    final id = json['id']?.toString().trim().toLowerCase() ?? '';
    final type = json['type']?.toString().trim().toLowerCase() ?? '';
    if (type != 'bank' && type != 'qris') return null;

    final base = defaults[id];
    final apiName = json['name']?.toString().trim() ?? '';
    if (base != null) {
      return MetodePembayaranItem(
        id: base.id,
        name: apiName.isNotEmpty ? apiName : base.name,
        shortName: base.shortName,
        type: type,
        mark: base.mark,
        color: base.color,
      );
    }
    if (id.isEmpty) return null;

    final fallbackShort = id.toUpperCase();
    return MetodePembayaranItem(
      id: id,
      name: apiName.isNotEmpty ? apiName : fallbackShort,
      shortName: fallbackShort,
      type: type,
      mark: fallbackShort,
      color: type == 'qris' ? const Color(0xFF111111) : AppColors.primary,
    );
  }
}

class PembayaranChargeInfo {
  const PembayaranChargeInfo({
    required this.bookingId,
    required this.midtransOrderId,
    required this.channel,
    required this.paymentType,
    required this.grossAmount,
    required this.paymentStatus,
    required this.expiresAt,
    required this.vaNumber,
    required this.paymentCode,
    required this.qrUrl,
    required this.qrString,
    required this.ticketActive,
  });

  final String bookingId;
  final String midtransOrderId;
  final String channel;
  final String paymentType;
  final int grossAmount;
  final String paymentStatus;
  final DateTime? expiresAt;
  final String vaNumber;
  final String paymentCode;
  final String qrUrl;
  final String qrString;
  final bool ticketActive;

  String get displayNumber => vaNumber.isNotEmpty ? vaNumber : paymentCode;

  factory PembayaranChargeInfo.fromApi(Map<String, dynamic> json) {
    final amountRaw = json['grossAmount'] ?? json['amount'] ?? 0;
    final grossAmount = num.tryParse(amountRaw.toString())?.round() ?? 0;
    final expiresRaw = json['expiresAt']?.toString();

    return PembayaranChargeInfo(
      bookingId: json['bookingId']?.toString().trim() ?? '',
      midtransOrderId: json['midtransOrderId']?.toString().trim() ?? '',
      channel: json['channel']?.toString().trim().toLowerCase() ?? '',
      paymentType: json['paymentType']?.toString().trim() ?? '',
      grossAmount: grossAmount,
      paymentStatus: json['paymentStatus']?.toString().trim() ?? '',
      expiresAt: expiresRaw == null || expiresRaw.isEmpty
          ? null
          : DateTime.tryParse(expiresRaw),
      vaNumber: json['vaNumber']?.toString().trim() ?? '',
      paymentCode: json['paymentCode']?.toString().trim() ?? '',
      qrUrl: json['qrUrl']?.toString().trim() ?? '',
      qrString: json['qrString']?.toString().trim() ?? '',
      ticketActive: json['ticketActive'] == true,
    );
  }

  PembayaranChargeInfo mergeStatus(Map<String, dynamic> json) {
    final amountRaw = json['grossAmount'] ?? json['amount'];
    final nextAmount = amountRaw != null
        ? num.tryParse(amountRaw.toString())?.round() ?? grossAmount
        : grossAmount;
    final expiresRaw = json['expiresAt']?.toString();
    final nextExpires = expiresRaw != null && expiresRaw.isNotEmpty
        ? DateTime.tryParse(expiresRaw) ?? expiresAt
        : expiresAt;
    final nextOrderId = json['midtransOrderId']?.toString().trim() ?? '';
    final nextBookingId = json['bookingId']?.toString().trim() ?? '';
    final nextStatus = json['paymentStatus']?.toString().trim() ?? '';

    return PembayaranChargeInfo(
      bookingId: nextBookingId.isNotEmpty ? nextBookingId : bookingId,
      midtransOrderId: nextOrderId.isNotEmpty ? nextOrderId : midtransOrderId,
      channel: channel,
      paymentType: paymentType,
      grossAmount: nextAmount,
      paymentStatus: nextStatus.isNotEmpty ? nextStatus : paymentStatus,
      expiresAt: nextExpires,
      vaNumber: vaNumber,
      paymentCode: paymentCode,
      qrUrl: qrUrl,
      qrString: qrString,
      ticketActive: json.containsKey('ticketActive')
          ? json['ticketActive'] == true
          : ticketActive,
    );
  }
}

class _InstructionGroup {
  const _InstructionGroup({
    required this.id,
    required this.title,
    required this.steps,
  });

  final String id;
  final String title;
  final List<String> steps;
}

class MetodePembayaranScreen extends StatefulWidget {
  const MetodePembayaranScreen({
    super.key,
    required this.pesanan,
    this.initialPaymentInfo,
    this.initialMidtransOrderId,
    this.onPaymentUpdated,
    this.onSuccess,
    this.onExpired,
    this.onSessionRejected,
    this.api,
    this.nowProvider,
    this.showDebugQrCopy,
  });

  final TinjauanPesananResult pesanan;
  final PembayaranChargeInfo? initialPaymentInfo;
  final String? initialMidtransOrderId;
  final ValueChanged<PembayaranChargeInfo>? onPaymentUpdated;
  final VoidCallback? onSuccess;
  final VoidCallback? onExpired;
  final VoidCallback? onSessionRejected;
  final ApiService? api;
  final DateTime Function()? nowProvider;
  final bool? showDebugQrCopy;

  @override
  State<MetodePembayaranScreen> createState() => _MetodePembayaranScreenState();
}

class _MetodePembayaranScreenState extends State<MetodePembayaranScreen> {
  late final ApiService _api;
  late final PembayaranLifecycleController _lifecycle;

  List<MetodePembayaranItem> _methods = const [];
  bool _loadingMethods = true;
  bool _showMore = false;
  String? _selectedMethodId;
  String? _chargedChannel;
  PembayaranChargeInfo? _paymentInfo;

  bool _submitting = false;
  bool _checkingStatus = false;
  bool _pollInFlight = false;
  bool _expiryHandled = false;
  bool _copiedNumber = false;
  bool _copiedQrUrl = false;
  String? _errorMessage;
  PaymentModalStatus? _modalStatus;
  int _secondsLeft = 0;

  Timer? _copiedResetTimer;
  Timer? _copiedQrResetTimer;

  DateTime _now() => widget.nowProvider?.call() ?? DateTime.now();

  bool get _allowDebugQrCopy => widget.showDebugQrCopy ?? kDebugMode;

  bool get _hasPendingPayment {
    if (_expiryHandled) return false;
    final orderId = _activeOrderId;
    if (orderId.isEmpty) return false;
    final status = _paymentInfo?.paymentStatus ?? '';
    return status.isEmpty || status == 'menunggu_pembayaran';
  }

  MetodePembayaranItem? get _selectedMethod {
    if (_selectedMethodId == null) return null;
    for (final item in _methods) {
      if (item.id == _selectedMethodId) return item;
    }
    return MetodePembayaranItem.defaults[_selectedMethodId];
  }

  List<MetodePembayaranItem> get _bankMethods =>
      _methods.where((item) => item.isBank).toList(growable: false);

  List<MetodePembayaranItem> get _qrisMethods =>
      _methods.where((item) => item.isQris).toList(growable: false);

  String get _activeOrderId {
    final fromInfo = _paymentInfo?.midtransOrderId ?? '';
    if (fromInfo.isNotEmpty) return fromInfo;
    return widget.initialMidtransOrderId?.trim() ?? '';
  }

  @override
  void initState() {
    super.initState();
    _api = _resolveApi();
    _lifecycle = PembayaranLifecycleController(
      nowProvider: _now,
      isDisposedOrUnmounted: () => !mounted,
      hasPendingPayment: () => _hasPendingPayment,
      getExpiresAt: () => _paymentInfo?.expiresAt,
      onSecondsChanged: (seconds) {
        if (mounted && _secondsLeft != seconds) {
          setState(() => _secondsLeft = seconds);
        }
      },
      onExpired: _handlePaymentExpired,
      onPollStatus: () => _checkStatus(userInitiated: false),
    )..attach();

    _paymentInfo = widget.initialPaymentInfo;
    if (_paymentInfo != null && _paymentInfo!.channel.isNotEmpty) {
      _selectedMethodId = _paymentInfo!.channel;
      _chargedChannel = _paymentInfo!.channel;
      if (_paymentInfo!.channel == 'qris') _showMore = true;
    }

    _loadMethods();

    if (_activeOrderId.isNotEmpty) {
      _lifecycle.syncCountdown();
      if (_hasPendingPayment) {
        _lifecycle.startPollingIfNeeded();
        unawaited(_checkStatus(userInitiated: false));
      }
    }
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _copiedResetTimer?.cancel();
    _copiedQrResetTimer?.cancel();
    super.dispose();
  }

  ApiService _resolveApi() {
    if (widget.api != null) return widget.api!;
    try {
      return context.read<ApiService>();
    } on ProviderNotFoundException {
      return ApiService();
    }
  }

  AuthProvider? _resolveAuth() {
    try {
      return context.read<AuthProvider>();
    } on ProviderNotFoundException {
      return null;
    }
  }

  void _redirectToLogin() {
    if (!mounted) return;
    _lifecycle.stopTimers();

    if (widget.onSessionRejected != null) {
      widget.onSessionRejected!();
      return;
    }

    final insideApp =
        context.findAncestorWidgetOfExactType<MeethinkApp>() != null;
    if (insideApp) {
      Navigator.of(context).popUntil((route) => route.isFirst);
      return;
    }

    final auth = _resolveAuth();
    if (auth != null) {
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute<void>(builder: (_) => const LoginScreen()),
        (route) => false,
      );
      return;
    }

    setState(() {
      _errorMessage = const SessionRejectedException().message;
    });
  }

  Future<void> _loadMethods() async {
    setState(() => _loadingMethods = true);
    try {
      final response = await _api.request('/pembayaran/metode');
      if (!mounted) return;
      final data = response['data'];
      final parsed = data is List
          ? data
              .whereType<Map<String, dynamic>>()
              .map(MetodePembayaranItem.fromApi)
              .whereType<MetodePembayaranItem>()
              .toList(growable: false)
          : const <MetodePembayaranItem>[];
      setState(() {
        _methods = parsed;
      });
    } on SessionRejectedException {
      _redirectToLogin();
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.code?.startsWith('MIDTRANS_') ?? false) {
        setState(() {
          _errorMessage = e.message;
          _methods = const [];
        });
      } else {
        setState(() => _methods = MetodePembayaranItem.defaultList);
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _methods = MetodePembayaranItem.defaultList);
    } finally {
      if (mounted) setState(() => _loadingMethods = false);
    }
  }

  Future<void> _handleBayar() async {
    final methodId = _selectedMethodId;
    if (methodId == null || _submitting) return;

    final auth = _resolveAuth();
    if (auth != null && auth.status != AuthStatus.authenticated) {
      _redirectToLogin();
      return;
    }

    setState(() {
      _submitting = true;
      _errorMessage = null;
      _copiedNumber = false;
      _copiedQrUrl = false;
    });

    try {
      final response = await _api.request(
        '/pembayaran/charge',
        method: 'POST',
        body: {
          'bookingId': widget.pesanan.bookingId,
          'channel': methodId,
        },
      );
      if (!mounted) return;

      final data = response['data'] is Map<String, dynamic>
          ? response['data'] as Map<String, dynamic>
          : response;
      final info = PembayaranChargeInfo.fromApi(data);

      setState(() {
        _paymentInfo = info;
        _chargedChannel = info.channel.isNotEmpty ? info.channel : methodId;
        _expiryHandled = false;
      });
      widget.onPaymentUpdated?.call(info);

      if (info.paymentStatus == 'berhasil') {
        _lifecycle.stopTimers();
        setState(() => _modalStatus = PaymentModalStatus.paid);
      } else {
        _lifecycle.syncCountdown();
        _lifecycle.startPollingIfNeeded();
      }
    } on SessionRejectedException {
      _redirectToLogin();
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.code == 'RESERVATION_TIME_PASSED') {
        await _handlePaymentExpired();
        return;
      }
      setState(() => _errorMessage = e.message);
    } on RefreshUnavailableException catch (e) {
      if (mounted) setState(() => _errorMessage = e.message);
    } catch (_) {
      if (mounted) {
        setState(() => _errorMessage = 'Gagal membuat transaksi pembayaran.');
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _handlePaymentExpired() async {
    if (_expiryHandled) return;
    _expiryHandled = true;
    _lifecycle.stopTimers();

    final orderId = _activeOrderId;
    if (orderId.isNotEmpty) {
      try {
        final response = await _api.request(
          '/pembayaran/$orderId/cancel',
          method: 'POST',
        );
        if (!mounted) return;
        final data = response['data'] is Map<String, dynamic>
            ? response['data'] as Map<String, dynamic>
            : response;
        if (data['paymentStatus']?.toString() == 'berhasil') {
          final updated = (_paymentInfo ?? _emptyInfo(orderId)).mergeStatus(data);
          setState(() {
            _paymentInfo = updated;
            _modalStatus = PaymentModalStatus.paid;
            _expiryHandled = false;
          });
          widget.onPaymentUpdated?.call(updated);
          return;
        }
      } on SessionRejectedException {
        _redirectToLogin();
        return;
      } on ApiException catch (e) {
        if (!mounted) return;
        if (e.code?.startsWith('MIDTRANS_') ?? false) {
          setState(() => _errorMessage = e.message);
        }
      } catch (_) {
        // Backend remains source of truth; proceed with exit fallback.
      }
    }

    if (!mounted) return;
    if (widget.onExpired != null) {
      widget.onExpired!();
    } else {
      Navigator.of(context).popUntil((route) => route.isFirst);
    }
  }

  PembayaranChargeInfo _emptyInfo(String orderId) {
    return PembayaranChargeInfo(
      bookingId: widget.pesanan.bookingId,
      midtransOrderId: orderId,
      channel: _selectedMethodId ?? '',
      paymentType: '',
      grossAmount: widget.pesanan.total,
      paymentStatus: 'menunggu_pembayaran',
      expiresAt: null,
      vaNumber: '',
      paymentCode: '',
      qrUrl: '',
      qrString: '',
      ticketActive: false,
    );
  }

  PaymentModalStatus _modalFromPaymentStatus(String status) {
    return switch (status) {
      'berhasil' => PaymentModalStatus.paid,
      'kadaluwarsa' => PaymentModalStatus.expired,
      'dibatalkan' => PaymentModalStatus.cancelled,
      'gagal' => PaymentModalStatus.failed,
      _ => PaymentModalStatus.pending,
    };
  }

  Future<void> _checkStatus({required bool userInitiated}) async {
    final orderId = _activeOrderId;
    if (orderId.isEmpty) {
      if (userInitiated && mounted) {
        setState(() => _modalStatus = PaymentModalStatus.nomethod);
      }
      return;
    }

    if (userInitiated && _checkingStatus) return;
    if (!userInitiated && _pollInFlight) return;

    _pollInFlight = true;
    if (userInitiated && mounted) {
      setState(() {
        _checkingStatus = true;
        _modalStatus = PaymentModalStatus.loading;
        _errorMessage = null;
      });
    }

    try {
      final response = await _api.request('/pembayaran/$orderId/status');
      if (!mounted) return;

      final data = response['data'] is Map<String, dynamic>
          ? response['data'] as Map<String, dynamic>
          : response;
      final updated = (_paymentInfo ?? _emptyInfo(orderId)).mergeStatus(data);

      setState(() {
        _paymentInfo = updated;
      });
      widget.onPaymentUpdated?.call(updated);

      final nextStatus = updated.paymentStatus;
      if (nextStatus != 'menunggu_pembayaran') {
        _lifecycle.stopTimers();
        setState(() => _modalStatus = _modalFromPaymentStatus(nextStatus));
      } else {
        _lifecycle.syncCountdown();
        if (userInitiated) {
          setState(() => _modalStatus = PaymentModalStatus.pending);
        }
      }
    } on SessionRejectedException {
      _redirectToLogin();
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.code?.startsWith('MIDTRANS_') ?? false) {
        setState(() => _errorMessage = e.message);
      }
      if (userInitiated) {
        setState(() => _modalStatus = PaymentModalStatus.error);
      }
    } catch (_) {
      if (userInitiated && mounted) {
        setState(() => _modalStatus = PaymentModalStatus.error);
      }
    } finally {
      _pollInFlight = false;
      if (userInitiated && mounted) {
        setState(() => _checkingStatus = false);
      }
    }
  }

  Future<void> _copyVaNumber(String number) async {
    await Clipboard.setData(ClipboardData(text: number));
    if (!mounted) return;
    _copiedResetTimer?.cancel();
    setState(() => _copiedNumber = true);
    _copiedResetTimer = Timer(const Duration(seconds: 2), () {
      if (mounted) setState(() => _copiedNumber = false);
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Nomor Virtual Account disalin')),
    );
  }

  Future<void> _copyQrUrl(String qrUrl) async {
    await Clipboard.setData(ClipboardData(text: qrUrl));
    if (!mounted) return;
    _copiedQrResetTimer?.cancel();
    setState(() => _copiedQrUrl = true);
    _copiedQrResetTimer = Timer(const Duration(seconds: 2), () {
      if (mounted) setState(() => _copiedQrUrl = false);
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('URL QR disalin')),
    );
  }

  void _closeModal() {
    final current = _modalStatus;
    if (current == PaymentModalStatus.loading) return;
    setState(() => _modalStatus = null);
    if (current == PaymentModalStatus.paid) {
      if (widget.onSuccess != null) {
        widget.onSuccess!();
      } else {
        Navigator.of(context).popUntil((route) => route.isFirst);
      }
    }
  }

  String _labelStatusPembayaran(String status) {
    return switch (status) {
      'menunggu_pembayaran' => 'Menunggu Pembayaran',
      'berhasil' => 'Berhasil',
      'gagal' => 'Gagal',
      'dibatalkan' => 'Dibatalkan',
      'kadaluwarsa' => 'Kedaluwarsa',
      _ => status.isEmpty ? '-' : status,
    };
  }

  List<_InstructionGroup> _buildInstructions(
    MetodePembayaranItem method,
    PembayaranChargeInfo info,
  ) {
    final number = info.displayNumber;
    if (method.isBank) {
      return [
        _InstructionGroup(
          id: 'mbanking',
          title: 'Transfer Melalui mBanking',
          steps: [
            'Buka aplikasi mBanking dan pilih menu transfer Virtual Account.',
            'Pilih ${method.name} sebagai tujuan transfer.',
            number.isNotEmpty
                ? 'Masukkan nomor Virtual Account $number.'
                : 'Masukkan nomor Virtual Account yang tampil di halaman ini.',
            'Periksa nominal pembayaran, lalu masukkan PIN mBanking.',
            'Simpan bukti pembayaran sebagai referensi.',
          ],
        ),
        _InstructionGroup(
          id: 'ibanking',
          title: 'Transfer Melalui iBanking',
          steps: [
            'Login ke layanan Internet Banking.',
            'Pilih menu Transaksi, lalu Transfer ke ${method.name}.',
            'Masukkan nomor Virtual Account dan nominal pembayaran.',
            'Ikuti instruksi selanjutnya dan masukkan mToken.',
            'Simpan bukti transaksi yang muncul di layar.',
          ],
        ),
        _InstructionGroup(
          id: 'atm',
          title: 'Transfer Melalui ATM',
          steps: [
            'Masukkan kartu ATM dan PIN kamu.',
            'Pilih Transaksi Lainnya, lalu Transfer.',
            'Pilih tujuan transfer ke ${method.name}.',
            number.isNotEmpty
                ? 'Masukkan nomor Virtual Account $number.'
                : 'Masukkan nomor Virtual Account yang tampil di halaman ini.',
            'Konfirmasi nominal dan selesaikan pembayaran.',
          ],
        ),
      ];
    }

    return const [
      _InstructionGroup(
        id: 'scan',
        title: 'Bayar Dengan Scan QRIS',
        steps: [
          'Buka aplikasi mBanking atau e-wallet yang mendukung QRIS.',
          'Pilih menu Scan / Bayar.',
          'Arahkan kamera ke kode QR pada halaman ini.',
          'Periksa nominal pembayaran, lalu konfirmasi.',
          'Simpan bukti pembayaran sebagai referensi.',
        ],
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final info = _paymentInfo;
    final selectedMethod = _selectedMethod;
    final showTimer = info != null &&
        info.expiresAt != null &&
        (info.paymentStatus.isEmpty ||
            info.paymentStatus == 'menunggu_pembayaran');
    final showInstructions = info != null &&
        selectedMethod != null &&
        info.channel == selectedMethod.id;
    final showPayButton = _selectedMethodId != null &&
        (_chargedChannel != _selectedMethodId || _submitting);

    return Stack(
      children: [
        Scaffold(
          backgroundColor: AppColors.thinPurple,
          appBar: AppBar(
            title: const Text('Metode Pembayaran'),
          ),
          body: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              AppTheme.edgePadding,
              12,
              AppTheme.edgePadding,
              24,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const LangkahPemesanan(currentStep: 3),
                if (showTimer) ...[
                  const SizedBox(height: 12),
                  CountdownPembayaran(secondsLeft: _secondsLeft),
                ],
                if (_errorMessage != null) ...[
                  const SizedBox(height: 12),
                  PaymentErrorBanner(message: _errorMessage!),
                ],
                const SizedBox(height: 12),
                _methodsCard(showPayButton: showPayButton),
                if (showInstructions) ...[
                  const SizedBox(height: 12),
                  _instructionCard(selectedMethod, info),
                ],
                const SizedBox(height: 12),
                _orderSummaryCard(info),
              ],
            ),
          ),
        ),
        if (_modalStatus != null)
          PaymentStatusOverlay(
            status: _modalStatus!,
            onClose: _closeModal,
            onRetry: () => unawaited(_checkStatus(userInitiated: true)),
          ),
      ],
    );
  }

  Widget _methodsCard({required bool showPayButton}) {
    final banks = _bankMethods;
    final qris = _qrisMethods;
    final hasBoth = banks.isNotEmpty && qris.isNotEmpty;
    final showQris = qris.isNotEmpty && (!hasBoth || _showMore);

    return PaymentCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Metode Pembayaran',
            style: TextStyle(
              fontFamily: 'Gilroy',
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: AppColors.textHeading,
            ),
          ),
          const SizedBox(height: 12),
          if (_loadingMethods)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (banks.isEmpty && qris.isEmpty)
            const Text(
              'Belum ada metode pembayaran yang tersedia.',
              style: TextStyle(
                fontFamily: 'Gilroy',
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: AppColors.text,
              ),
            )
          else ...[
            if (banks.isNotEmpty) ...[
              const Text(
                'Transfer Bank (Virtual Account)',
                style: TextStyle(
                  fontFamily: 'Gilroy',
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textHeading,
                ),
              ),
              const SizedBox(height: 8),
              for (var i = 0; i < banks.length; i++) ...[
                _PaymentOptionTile(
                  item: banks[i],
                  selected: _selectedMethodId == banks[i].id,
                  disabled: _submitting,
                  onTap: () => setState(() {
                    _selectedMethodId = banks[i].id;
                    _errorMessage = null;
                  }),
                ),
                if (i < banks.length - 1) const SizedBox(height: 8),
              ],
            ],
            if (showQris) ...[
              if (banks.isNotEmpty) const SizedBox(height: 12),
              const Text(
                'QRIS',
                style: TextStyle(
                  fontFamily: 'Gilroy',
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textHeading,
                ),
              ),
              const SizedBox(height: 8),
              for (var i = 0; i < qris.length; i++) ...[
                _PaymentOptionTile(
                  item: qris[i],
                  selected: _selectedMethodId == qris[i].id,
                  disabled: _submitting,
                  onTap: () => setState(() {
                    _selectedMethodId = qris[i].id;
                    _errorMessage = null;
                  }),
                ),
                if (i < qris.length - 1) const SizedBox(height: 8),
              ],
            ],
            if (hasBoth) ...[
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerRight,
                child: InkWell(
                  key: const Key('toggle-more-methods'),
                  borderRadius: BorderRadius.circular(8),
                  onTap: () => setState(() => _showMore = !_showMore),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 8,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _showMore ? 'Lebih sedikit' : 'Lebih banyak',
                          style: const TextStyle(
                            fontFamily: 'Gilroy',
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppColors.primary,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Icon(
                          _showMore
                              ? Icons.keyboard_arrow_up
                              : Icons.keyboard_arrow_down,
                          size: 16,
                          color: AppColors.primary,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ],
          if (showPayButton || _selectedMethodId == null) ...[
            const SizedBox(height: 12),
            FilledButton(
              key: const Key('pay-button'),
              onPressed: _selectedMethodId == null || _submitting
                  ? null
                  : _handleBayar,
              child: Text(_submitting ? 'Memproses...' : 'Bayar'),
            ),
          ],
        ],
      ),
    );
  }

  Widget _instructionCard(
    MetodePembayaranItem method,
    PembayaranChargeInfo info,
  ) {
    final instructions = _buildInstructions(method, info);
    final number = info.displayNumber;

    return PaymentCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Instruksi Pembayaran',
            style: TextStyle(
              fontFamily: 'Gilroy',
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: AppColors.textHeading,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Total Pembayaran',
                style: TextStyle(
                  fontFamily: 'Gilroy',
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: AppColors.text,
                ),
              ),
              Text(
                formatRupiah(info.grossAmount),
                style: const TextStyle(
                  fontFamily: 'Gilroy',
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: AppColors.brightPurple,
                ),
              ),
            ],
          ),
          const Divider(height: 22),
          Row(
            children: [
              _MethodBadge(item: method),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  method.name,
                  style: const TextStyle(
                    fontFamily: 'Gilroy',
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textHeading,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (method.isQris)
            QrisPaymentBox(
              qrUrl: info.qrUrl,
              qrString: info.qrString,
              showDebugQrCopy: _allowDebugQrCopy,
              copiedQrUrl: _copiedQrUrl,
              onCopyQrUrl: () => unawaited(_copyQrUrl(info.qrUrl)),
            )
          else if (number.isNotEmpty)
            Container(
              padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
              decoration: BoxDecoration(
                color: AppColors.thinPurple,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'No. Rekening',
                          style: TextStyle(
                            fontFamily: 'Gilroy',
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            color: AppColors.text,
                          ),
                        ),
                        const SizedBox(height: 2),
                        SelectableText(
                          number,
                          style: const TextStyle(
                            fontFamily: 'Gilroy',
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textHeading,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    key: const Key('copy-va-button'),
                    tooltip: 'Salin nomor VA',
                    onPressed: () => unawaited(_copyVaNumber(number)),
                    icon: Icon(
                      _copiedNumber ? Icons.check : Icons.copy_outlined,
                      size: 20,
                      color: AppColors.primary,
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 10),
          const Text(
            'Pembayaran akan diverifikasi secara otomatis dalam waktu maksimal 10 menit setelah transaksi berhasil.',
            style: TextStyle(
              fontFamily: 'Gilroy',
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: AppColors.text,
              height: 1.4,
            ),
          ),
          if (method.isBank) ...[
            const SizedBox(height: 6),
            const Text(
              'Pastikan pembayaran dilakukan menggunakan nomor Virtual Account yang tertera pada halaman ini.',
              style: TextStyle(
                fontFamily: 'Gilroy',
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: AppColors.text,
                height: 1.4,
              ),
            ),
          ],
          const Divider(height: 24),
          const Text(
            'Petunjuk Pembayaran',
            style: TextStyle(
              fontFamily: 'Gilroy',
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: AppColors.textHeading,
            ),
          ),
          const SizedBox(height: 8),
          Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              children: [
                for (var i = 0; i < instructions.length; i++) ...[
                  if (i > 0) const Divider(height: 1),
                  Theme(
                    data: Theme.of(context).copyWith(
                      dividerColor: Colors.transparent,
                    ),
                    child: ExpansionTile(
                      tilePadding: const EdgeInsets.symmetric(horizontal: 12),
                      childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                      title: Text(
                        instructions[i].title,
                        style: const TextStyle(
                          fontFamily: 'Gilroy',
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textHeading,
                        ),
                      ),
                      children: [
                        for (var j = 0; j < instructions[i].steps.length; j++)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  width: 18,
                                  height: 18,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: AppColors.primary.withValues(
                                      alpha: 0.1,
                                    ),
                                    shape: BoxShape.circle,
                                  ),
                                  child: Text(
                                    '${j + 1}',
                                    style: const TextStyle(
                                      fontFamily: 'Gilroy',
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.primary,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    instructions[i].steps[j],
                                    style: const TextStyle(
                                      fontFamily: 'Gilroy',
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                      color: AppColors.text,
                                      height: 1.4,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _orderSummaryCard(PembayaranChargeInfo? info) {
    final pesanan = widget.pesanan;
    final orderId = info?.midtransOrderId.isNotEmpty == true
        ? info!.midtransOrderId
        : '-';
    final total = info != null && info.grossAmount > 0
        ? info.grossAmount
        : pesanan.total;
    final statusText = info != null && info.paymentStatus.isNotEmpty
        ? _labelStatusPembayaran(info.paymentStatus)
        : null;

    return PaymentCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Kode Transaksi: $orderId',
            style: const TextStyle(
              fontFamily: 'Gilroy',
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: AppColors.text,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            pesanan.room.nama.isEmpty ? 'Ruangan' : pesanan.room.nama,
            style: const TextStyle(
              fontFamily: 'Gilroy',
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: AppColors.textHeading,
            ),
          ),
          const Divider(height: 22),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.thinPurple,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Column(
              children: [
                PaymentSummaryRow(
                  label: 'Subtotal',
                  value: formatRupiah(pesanan.subtotal),
                ),
                const SizedBox(height: 6),
                PaymentSummaryRow(
                  label: 'Biaya Lainnya',
                  value: formatRupiah(pesanan.biayaLainnya),
                ),
                if (statusText != null) ...[
                  const SizedBox(height: 6),
                  PaymentSummaryRow(label: 'Status', value: statusText),
                ],
                const Divider(height: 22),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Total Bayar',
                      style: TextStyle(
                        fontFamily: 'Gilroy',
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textHeading,
                      ),
                    ),
                    Flexible(
                      child: Text(
                        formatRupiah(total),
                        textAlign: TextAlign.right,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontFamily: 'Gilroy',
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: AppColors.brightPurple,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          FilledButton(
            key: const Key('check-status-button'),
            onPressed: _checkingStatus
                ? null
                : () => unawaited(_checkStatus(userInitiated: true)),
            child: Text(
              _checkingStatus ? 'Mengecek...' : 'Cek Status Pembayaran',
            ),
          ),
        ],
      ),
    );
  }
}

class _PaymentOptionTile extends StatelessWidget {
  const _PaymentOptionTile({
    required this.item,
    required this.selected,
    required this.disabled,
    required this.onTap,
  });

  final MetodePembayaranItem item;
  final bool selected;
  final bool disabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected
          ? AppColors.primary.withValues(alpha: 0.08)
          : AppColors.thinPurple,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: disabled ? null : onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          height: 52,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: selected ? AppColors.primary : Colors.transparent,
              width: 1.5,
            ),
          ),
          child: Row(
            children: [
              _MethodBadge(item: item),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  item.name,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: 'Gilroy',
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textHeading,
                  ),
                ),
              ),
              if (selected)
                const Icon(
                  Icons.check_circle,
                  size: 18,
                  color: AppColors.primary,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MethodBadge extends StatelessWidget {
  const _MethodBadge({required this.item});

  final MetodePembayaranItem item;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 56,
      height: 32,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AppColors.border),
      ),
      child: Text(
        item.mark,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontFamily: 'Gilroy',
          fontSize: 11,
          fontWeight: FontWeight.w800,
          color: item.color,
        ),
      ),
    );
  }
}
