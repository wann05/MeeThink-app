import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../models/booking.dart';
import '../../providers/tiket_provider.dart';
import '../../theme/app_theme.dart';
import '../../utils/format.dart';
import '../../widgets/pembayaran/payment_components.dart';
import '../../widgets/status_badge.dart';
import '../beranda/widgets/qr_sheet.dart';

class DetailTiketScreen extends StatefulWidget {
  const DetailTiketScreen({
    super.key,
    required this.bookingId,
    required this.onPayTicket,
    this.nowProvider,
  });

  final String bookingId;
  final FutureOr<void> Function(Booking) onPayTicket;
  final DateTime Function()? nowProvider;

  @override
  State<DetailTiketScreen> createState() => _DetailTiketScreenState();
}

class _DetailTiketScreenState extends State<DetailTiketScreen> {
  Future<TicketDetail>? _future;
  bool _paying = false;

  @override
  void initState() {
    super.initState();
    _future = context.read<TiketProvider>().fetchDetail(widget.bookingId);
  }

  void _retry() {
    setState(() {
      _future = context.read<TiketProvider>().fetchDetail(widget.bookingId);
    });
  }

  Future<void> _handlePay(Booking booking) async {
    if (_paying) return;
    setState(() => _paying = true);
    try {
      await widget.onPayTicket(booking);
      if (mounted) {
        _retry();
      }
    } finally {
      if (mounted) {
        setState(() => _paying = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.thinPurple,
      appBar: AppBar(title: const Text('Detail Tiket')),
      body: FutureBuilder<TicketDetail>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError || !snapshot.hasData) {
            final message = snapshot.error is Exception
                ? snapshot.error.toString()
                : 'Gagal memuat detail tiket.';
            return Padding(
              padding: const EdgeInsets.all(AppTheme.edgePadding),
              child: _ErrorCard(message: message, onRetry: _retry),
            );
          }
          return _DetailBody(
            detail: snapshot.data!,
            now: widget.nowProvider?.call() ?? DateTime.now(),
            paying: _paying,
            onPay: _handlePay,
          );
        },
      ),
    );
  }
}

class _DetailBody extends StatelessWidget {
  const _DetailBody({
    required this.detail,
    required this.now,
    required this.paying,
    required this.onPay,
  });

  final TicketDetail detail;
  final DateTime now;
  final bool paying;
  final Future<void> Function(Booking) onPay;

  @override
  Widget build(BuildContext context) {
    final booking = detail.booking;
    final status = booking.effectiveStatusAt(now);
    final isPending = status == 'Pending';
    final canShowQr = detail.canShowQrAt(now);
    final showQrFailed = detail.showQrFailedImageAt(now);
    final batasBayar = formatBatasBayarWib(booking.expiresAt);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        AppTheme.edgePadding,
        12,
        AppTheme.edgePadding,
        24,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PaymentCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Kode QR',
                  style: TextStyle(
                    fontFamily: 'Gilroy',
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textHeading,
                  ),
                ),
                const SizedBox(height: 14),
                Center(
                  child: _QrDisplay(
                    booking: booking,
                    canShowQr: canShowQr,
                    showQrFailed: showQrFailed,
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  detail.qrDescriptionAt(now),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontFamily: 'Gilroy',
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: AppColors.text,
                    height: 1.45,
                  ),
                ),
                if (isPending) ...[
                  const SizedBox(height: 14),
                  FilledButton.icon(
                    key: const Key('detail-pay-button'),
                    onPressed: paying ? null : () => unawaited(onPay(booking)),
                    icon: const Icon(Icons.wallet_outlined, size: 18),
                    label: Text(paying ? 'Memuat...' : 'Bayar Sekarang'),
                  ),
                  if (batasBayar.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Text(
                      'Pilih metode pembayaran apa pun. Batas waktu pembayaran tetap $batasBayar.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontFamily: 'Gilroy',
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: AppColors.text,
                        height: 1.45,
                      ),
                    ),
                  ],
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          PaymentCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Informasi Tiket',
                  style: TextStyle(
                    fontFamily: 'Gilroy',
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textHeading,
                  ),
                ),
                const SizedBox(height: 12),
                _InfoRow(label: 'ID Order', value: detail.orderIdLabel),
                _InfoRow(label: 'Kode Booking', value: booking.id),
                _InfoRow(
                  label: 'Status Tiket',
                  valueWidget: Align(
                    alignment: Alignment.centerLeft,
                    child: StatusBadge(status: status),
                  ),
                ),
                _InfoRow(
                  label: 'Tanggal Booking',
                  value: formatTanggal(
                    booking.tanggalPenggunaan ?? booking.startAt,
                  ),
                ),
                _InfoRow(
                  label: 'Waktu Mulai dan Selesai',
                  value: '${booking.mulai} - ${booking.selesai} WIB',
                ),
                _InfoRow(label: 'Durasi Penggunaan', value: booking.durasi),
                _InfoRow(
                  label: 'Tanggal Penerbitan Tiket',
                  value: formatTanggal(booking.issuedAt ?? booking.tanggalBooking),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          PaymentCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Informasi Ruangan',
                  style: TextStyle(
                    fontFamily: 'Gilroy',
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textHeading,
                  ),
                ),
                const SizedBox(height: 12),
                _InfoRow(label: 'Jenis Ruangan', value: detail.jenisRuangan),
                _InfoRow(label: 'Nomor Meja', value: booking.kursi),
                _InfoRow(
                  label: 'Harga per jam',
                  value: detail.pricePerHour > 0
                      ? formatRupiah(detail.pricePerHour)
                      : '-',
                ),
                _InfoRow(
                  label: 'Kapasitas',
                  value:
                      detail.capacityMax > 0 ? '${detail.capacityMax} Orang' : '-',
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          PaymentCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Pembayaran',
                  style: TextStyle(
                    fontFamily: 'Gilroy',
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textHeading,
                  ),
                ),
                const SizedBox(height: 12),
                _InfoRow(
                  label: 'Subtotal',
                  value: detail.subtotalAmount > 0
                      ? formatRupiah(detail.subtotalAmount)
                      : '-',
                ),
                _InfoRow(
                  label: 'Metode Pembayaran',
                  value: detail.paymentMethodLabel,
                ),
                if (isPending && booking.expiresAt != null)
                  _InfoRow(
                    label: 'Batas Pembayaran',
                    value:
                        '${formatTanggalWib(booking.expiresAt)} ${formatWaktuWib(booking.expiresAt)} WIB',
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _QrDisplay extends StatelessWidget {
  const _QrDisplay({
    required this.booking,
    required this.canShowQr,
    required this.showQrFailed,
  });

  final Booking booking;
  final bool canShowQr;
  final bool showQrFailed;

  @override
  Widget build(BuildContext context) {
    if (canShowQr) {
      return Semantics(
        button: true,
        label: 'Perbesar QR Code',
        child: InkWell(
          key: const Key('detail-qr-zoom'),
          borderRadius: BorderRadius.circular(AppTheme.radius),
          onTap: () => showQrSheet(context, booking),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.white,
              borderRadius: BorderRadius.circular(AppTheme.radius),
              border: Border.all(color: AppColors.border),
            ),
            child: QrImageView(
              key: const Key('detail-qr-image'),
              data: booking.qrToken,
              version: QrVersions.auto,
              size: 200,
              backgroundColor: AppColors.white,
              eyeStyle: const QrEyeStyle(
                eyeShape: QrEyeShape.square,
                color: AppColors.textHeading,
              ),
              dataModuleStyle: const QrDataModuleStyle(
                dataModuleShape: QrDataModuleShape.square,
                color: AppColors.textHeading,
              ),
            ),
          ),
        ),
      );
    }

    if (showQrFailed) {
      return Image.asset(
        'assets/images/qr-gagal.png',
        key: const Key('detail-qr-failed-image'),
        width: 180,
        fit: BoxFit.contain,
        errorBuilder: (_, __, ___) => const _QrUnavailable(),
      );
    }

    return const _QrUnavailable();
  }
}

class _QrUnavailable extends StatelessWidget {
  const _QrUnavailable();

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('detail-qr-unavailable'),
      width: 180,
      height: 180,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppColors.red50,
        borderRadius: BorderRadius.circular(AppTheme.radius),
        border: Border.all(color: AppColors.red500.withValues(alpha: 0.25)),
      ),
      child: const Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.close, size: 42, color: AppColors.red600),
          SizedBox(height: 10),
          Text(
            'QR belum tersedia',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Gilroy',
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.red600,
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.label,
    this.value,
    this.valueWidget,
  });

  final String label;
  final String? value;
  final Widget? valueWidget;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 5,
            child: Text(
              label,
              style: const TextStyle(
                fontFamily: 'Gilroy',
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: AppColors.text,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 6,
            child: valueWidget ??
                Text(
                  value ?? '-',
                  textAlign: TextAlign.right,
                  style: const TextStyle(
                    fontFamily: 'Gilroy',
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textHeading,
                  ),
                ),
          ),
        ],
      ),
    );
  }
}

class _ErrorCard extends StatelessWidget {
  const _ErrorCard({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: PaymentCard(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                message,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontFamily: 'Gilroy',
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: AppColors.text,
                ),
              ),
              const SizedBox(height: 16),
              FilledButton(
                key: const Key('detail-retry-button'),
                onPressed: onRetry,
                child: const Text('Coba lagi'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
