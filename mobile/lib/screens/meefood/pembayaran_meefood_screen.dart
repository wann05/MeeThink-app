import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../main.dart';
import '../../models/meefood.dart';
import '../../providers/auth_provider.dart';
import '../../providers/meefood_provider.dart';
import '../../services/api_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/format.dart';
import '../../utils/pembayaran_lifecycle.dart';
import '../../widgets/pembayaran/payment_components.dart';
import '../../widgets/status_badge.dart';
import '../auth/login_screen.dart';

class PembayaranMeeFoodScreen extends StatefulWidget {
  const PembayaranMeeFoodScreen({
    super.key,
    required this.order,
    this.onOpenRiwayat,
    this.onFinish,
    this.onSessionRejected,
    this.api,
    this.nowProvider,
    this.showDebugQrCopy,
  });

  final MeeFoodOrder order;
  final VoidCallback? onOpenRiwayat;
  final VoidCallback? onFinish;
  final VoidCallback? onSessionRejected;
  final ApiService? api;
  final DateTime Function()? nowProvider;
  final bool? showDebugQrCopy;

  @override
  State<PembayaranMeeFoodScreen> createState() =>
      _PembayaranMeeFoodScreenState();
}

class _PembayaranMeeFoodScreenState extends State<PembayaranMeeFoodScreen> {
  late final ApiService _api;
  late final PembayaranLifecycleController _lifecycle;
  late MeeFoodOrder _order;

  bool _checkingStatus = false;
  bool _pollInFlight = false;
  bool _expiryHandled = false;
  bool _copiedQrUrl = false;
  String? _errorMessage;
  PaymentModalStatus? _modalStatus;
  int _secondsLeft = 0;

  Timer? _copiedQrResetTimer;

  DateTime _now() => widget.nowProvider?.call() ?? DateTime.now();

  bool get _allowDebugQrCopy => widget.showDebugQrCopy ?? kDebugMode;

  String get _activeMidtransOrderId {
    if (!_order.isQris) return '';
    final midtransId = (_order.midtransOrderId ?? '').trim();
    if (midtransId.isNotEmpty) return midtransId;
    return _order.transactionCode.trim();
  }

  bool get _hasPendingPayment {
    if (!_order.isQris || _expiryHandled || _order.isPaid) return false;
    if (_activeMidtransOrderId.isEmpty) return false;
    final st = (_order.paymentStatus ?? '').trim();
    return st.isEmpty || st == 'menunggu_pembayaran';
  }

  bool get _isExpired {
    if (_order.isPaid) return false;
    return _expiryHandled ||
        _order.paymentStatus == 'kadaluwarsa' ||
        _order.status == 'Kadaluwarsa' ||
        (_order.isQris &&
            _order.expiresAt != null &&
            !_now().isBefore(_order.expiresAt!));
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

  MeeFoodProvider? _resolveProvider() {
    try {
      return context.read<MeeFoodProvider>();
    } on ProviderNotFoundException {
      return null;
    }
  }

  @override
  void initState() {
    super.initState();
    _api = _resolveApi();
    _order = widget.order;
    _lifecycle = PembayaranLifecycleController(
      nowProvider: _now,
      isDisposedOrUnmounted: () => !mounted,
      hasPendingPayment: () => _hasPendingPayment,
      getExpiresAt: () => _order.expiresAt,
      onSecondsChanged: (seconds) {
        if (mounted && _secondsLeft != seconds) {
          setState(() => _secondsLeft = seconds);
        }
      },
      onExpired: _handlePaymentExpired,
      onPollStatus: () => _checkStatus(userInitiated: false),
    )..attach();

    if (_order.isQris) {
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
    _copiedQrResetTimer?.cancel();
    super.dispose();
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

  Future<void> _handlePaymentExpired() async {
    if (_expiryHandled || !_order.isQris || _order.isPaid) return;
    _expiryHandled = true;
    _lifecycle.stopTimers();

    final provider = _resolveProvider();
    final orderId = _activeMidtransOrderId;

    if (mounted) {
      setState(() {
        _secondsLeft = 0;
        _order = _order.copyWithPayment(paymentStatus: 'kadaluwarsa');
      });
    }

    if (orderId.isNotEmpty) {
      provider?.updateOrderFromStatus(orderId, paymentStatus: 'kadaluwarsa');
      try {
        final response = await _api.request('/pembayaran/$orderId/status');
        if (!mounted) return;
        final data = response['data'] is Map<String, dynamic>
            ? response['data'] as Map<String, dynamic>
            : response;
        _applyStatusPayload(
          orderId,
          data,
          userInitiated: false,
          suppressExpiredModal: true,
        );
      } on SessionRejectedException {
        _redirectToLogin();
        return;
      } on ApiException catch (e) {
        if (!mounted) return;
        if (e.code?.startsWith('MIDTRANS_') ?? false) {
          setState(() => _errorMessage = e.message);
        }
      } catch (_) {
        // Backend status lazy-expires QRIS orders; fallback view stays active.
      }
    }

    if (!mounted) return;
    if (provider != null) {
      unawaited(provider.loadOrders());
    }
  }

  Future<void> _checkStatus({required bool userInitiated}) async {
    if (!_order.isQris) return;
    final orderId = _activeMidtransOrderId;
    if (orderId.isEmpty) return;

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
      _applyStatusPayload(orderId, data, userInitiated: userInitiated);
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

  void _applyStatusPayload(
    String orderId,
    Map<String, dynamic> data, {
    required bool userInitiated,
    bool suppressExpiredModal = false,
  }) {
    final nextStatus = (data['paymentStatus'] ?? '').toString().trim();
    final nextExpires = parseDate(data['expiresAt']);
    final nextTotal = num.tryParse(data['grossAmount']?.toString() ?? '')?.round();

    // Prevent minor client/server clock skew from reverting an expired view back to pending.
    final resolvedStatus =
        (suppressExpiredModal && nextStatus == 'menunggu_pembayaran')
            ? 'kadaluwarsa'
            : nextStatus;

    final updated = _order.copyWithPayment(
      paymentStatus: resolvedStatus.isNotEmpty ? resolvedStatus : null,
      expiresAt: nextExpires,
      total: nextTotal,
    );

    setState(() {
      _order = updated;
      if (resolvedStatus == 'berhasil') {
        _expiryHandled = false;
      } else if (resolvedStatus == 'kadaluwarsa') {
        _secondsLeft = 0;
        _expiryHandled = true;
      }
    });

    final provider = _resolveProvider();
    if (resolvedStatus.isNotEmpty) {
      provider?.updateOrderFromStatus(
        orderId,
        paymentStatus: resolvedStatus,
        expiresAt: nextExpires,
        total: nextTotal,
      );
    }

    if (resolvedStatus.isNotEmpty && resolvedStatus != 'menunggu_pembayaran') {
      _lifecycle.stopTimers();
      if (!(suppressExpiredModal && resolvedStatus == 'kadaluwarsa')) {
        setState(() => _modalStatus = _modalFromPaymentStatus(resolvedStatus));
      }
      if (provider != null) {
        unawaited(provider.loadOrders());
      }
    } else {
      _lifecycle.syncCountdown();
      if (userInitiated) {
        setState(() => _modalStatus = PaymentModalStatus.pending);
      }
    }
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
      _finishOrderSuccess();
    }
  }

  void _finishOrderSuccess() {
    final provider = _resolveProvider();
    provider?.clearCart();
    if (provider != null) {
      unawaited(provider.loadOrders());
    }
    _navigateFinish();
  }

  void _navigateFinish() {
    if (widget.onFinish != null) {
      widget.onFinish!();
    } else {
      Navigator.of(context).popUntil((route) => route.isFirst);
    }
  }

  void _handleOpenRiwayat() {
    if (widget.onOpenRiwayat != null) {
      widget.onOpenRiwayat!();
    } else {
      Navigator.of(context).maybePop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final statusLabel =
        _isExpired ? 'Kadaluwarsa' : _order.effectiveStatusAt(_now());

    return Scaffold(
      appBar: AppBar(title: const Text('Pembayaran MeeFood')),
      body: Stack(
        children: [
          SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(
                AppTheme.edgePadding,
                12,
                AppTheme.edgePadding,
                24,
              ),
              child: _order.isQris
                  ? _buildQrisContent(statusLabel)
                  : _buildKasirContent(statusLabel),
            ),
          ),
          if (_modalStatus != null)
            PaymentStatusOverlay(
              status: _modalStatus!,
              onClose: _closeModal,
              onRetry: () => unawaited(_checkStatus(userInitiated: true)),
            ),
        ],
      ),
    );
  }

  Widget _buildQrisContent(String statusLabel) {
    final isTerminalNonPaid = !_order.isPaid &&
        (_order.paymentStatus == 'dibatalkan' || _order.paymentStatus == 'gagal');
    final showTimer = !_order.isPaid && !_isExpired && !isTerminalNonPaid;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showTimer) ...[
          CountdownPembayaran(secondsLeft: _secondsLeft),
          const SizedBox(height: 12),
        ],
        if (_errorMessage != null) ...[
          PaymentErrorBanner(message: _errorMessage!),
          const SizedBox(height: 12),
        ],
        if (_isExpired)
          _buildExpiredCard(statusLabel)
        else ...[
          if (!_order.isPaid && !isTerminalNonPaid) ...[
            _buildQrisQrCard(statusLabel),
            const SizedBox(height: 12),
          ],
          _buildQrisSummaryCard(
            statusLabel,
            isTerminalNonPaid: isTerminalNonPaid,
          ),
        ],
      ],
    );
  }

  Widget _buildExpiredCard(String statusLabel) {
    return PaymentCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 56,
              height: 56,
              alignment: Alignment.center,
              decoration: const BoxDecoration(
                color: AppColors.red50,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.timer_off_outlined,
                size: 28,
                color: AppColors.red600,
              ),
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'Pesanan Kadaluwarsa',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Gilroy',
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: AppColors.textHeading,
            ),
          ),
          const SizedBox(height: 8),
          Center(child: StatusBadge(status: statusLabel, variant: 'order')),
          const SizedBox(height: 10),
          const Text(
            'Batas waktu pembayaran QRIS telah habis. Silakan buat pesanan baru dari menu MeeFood.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Gilroy',
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: AppColors.text,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 16),
          _orderSummaryBox(_order, statusLabel: statusLabel),
          const SizedBox(height: 16),
          if (widget.onOpenRiwayat != null) ...[
            OutlinedButton(
              key: const Key('lihat-riwayat-button'),
              onPressed: _handleOpenRiwayat,
              child: const Text('Lihat Riwayat Pesanan'),
            ),
            const SizedBox(height: 10),
          ],
          FilledButton(
            key: const Key('kembali-menu-button'),
            onPressed: _navigateFinish,
            child: const Text('Kembali ke Menu'),
          ),
        ],
      ),
    );
  }

  Widget _buildQrisQrCard(String statusLabel) {
    return PaymentCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Expanded(
                child: Text(
                  'Pembayaran QRIS',
                  style: TextStyle(
                    fontFamily: 'Gilroy',
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textHeading,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              StatusBadge(status: statusLabel, variant: 'order'),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            'Scan kode QR di bawah menggunakan aplikasi pembayaran yang mendukung QRIS.',
            style: TextStyle(
              fontFamily: 'Gilroy',
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: AppColors.text,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 12),
          QrisPaymentBox(
            qrUrl: _order.qrUrl,
            qrString: _order.qrString,
            showDebugQrCopy: _allowDebugQrCopy,
            copiedQrUrl: _copiedQrUrl,
            onCopyQrUrl: () => unawaited(_copyQrUrl(_order.qrUrl)),
          ),
        ],
      ),
    );
  }

  Widget _buildQrisSummaryCard(
    String statusLabel, {
    required bool isTerminalNonPaid,
  }) {
    final canCheckStatus = !_order.isPaid && !isTerminalNonPaid;

    return PaymentCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Kode Pesanan: ${_order.id}',
                      style: const TextStyle(
                        fontFamily: 'Gilroy',
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: AppColors.text,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _order.namaPemesan,
                      style: const TextStyle(
                        fontFamily: 'Gilroy',
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textHeading,
                      ),
                    ),
                  ],
                ),
              ),
              if (!canCheckStatus) ...[
                const SizedBox(width: 8),
                StatusBadge(status: statusLabel, variant: 'order'),
              ],
            ],
          ),
          const Divider(height: 22),
          _orderSummaryBox(_order, statusLabel: statusLabel),
          const SizedBox(height: 16),
          if (canCheckStatus) ...[
            FilledButton(
              key: const Key('check-status-button'),
              onPressed: _checkingStatus
                  ? null
                  : () => unawaited(_checkStatus(userInitiated: true)),
              child: Text(
                _checkingStatus ? 'Mengecek...' : 'Cek Status Pembayaran',
              ),
            ),
            if (widget.onOpenRiwayat != null) ...[
              const SizedBox(height: 10),
              OutlinedButton(
                key: const Key('lihat-riwayat-button'),
                onPressed: _handleOpenRiwayat,
                child: const Text('Lihat Riwayat Pesanan'),
              ),
            ],
          ] else ...[
            if (widget.onOpenRiwayat != null) ...[
              OutlinedButton(
                key: const Key('lihat-riwayat-button'),
                onPressed: _handleOpenRiwayat,
                child: const Text('Lihat Riwayat Pesanan'),
              ),
              const SizedBox(height: 10),
            ],
            FilledButton(
              key: const Key('selesai-pembayaran-button'),
              onPressed: _order.isPaid ? _finishOrderSuccess : _navigateFinish,
              child: const Text('Selesai'),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildKasirContent(String statusLabel) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_errorMessage != null) ...[
          PaymentErrorBanner(message: _errorMessage!),
          const SizedBox(height: 12),
        ],
        PaymentCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 56,
                  height: 56,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(
                    color: AppColors.thinPurple,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.receipt_long_outlined,
                    size: 28,
                    color: AppColors.primary,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'Pesanan Dibuat',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Gilroy',
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textHeading,
                ),
              ),
              const SizedBox(height: 8),
              Center(child: StatusBadge(status: statusLabel, variant: 'order')),
              const SizedBox(height: 10),
              const Text(
                'Silakan lakukan pembayaran langsung di kasir. Status pesanan akan diperbarui setelah dikonfirmasi kasir.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Gilroy',
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: AppColors.text,
                  height: 1.4,
                ),
              ),
              const Divider(height: 24),
              _orderSummaryBox(_order, statusLabel: statusLabel),
              const SizedBox(height: 16),
              OutlinedButton(
                key: const Key('lihat-riwayat-button'),
                onPressed: _handleOpenRiwayat,
                child: const Text('Lihat Riwayat Pesanan'),
              ),
              const SizedBox(height: 10),
              FilledButton(
                key: const Key('selesai-pembayaran-button'),
                onPressed: _navigateFinish,
                child: const Text('Selesai'),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _orderSummaryBox(
    MeeFoodOrder order, {
    required String statusLabel,
  }) {
    final totalItems =
        order.items.fold<int>(0, (sum, item) => sum + item.jumlah);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.thinPurple,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        children: [
          PaymentSummaryRow(label: 'Kode Pesanan', value: order.id),
          const SizedBox(height: 6),
          PaymentSummaryRow(label: 'Nama Pemesan', value: order.namaPemesan),
          const SizedBox(height: 6),
          PaymentSummaryRow(label: 'Meja / Ruangan', value: order.meja),
          const SizedBox(height: 6),
          PaymentSummaryRow(label: 'Metode', value: order.metodePembayaran),
          if (totalItems > 0) ...[
            const SizedBox(height: 6),
            PaymentSummaryRow(label: 'Jumlah Menu', value: '$totalItems item'),
          ],
          const SizedBox(height: 6),
          PaymentSummaryRow(label: 'Status', value: statusLabel),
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
                  formatRupiah(order.total),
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
    );
  }
}
