import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../theme/app_theme.dart';

enum PaymentModalStatus {
  loading,
  paid,
  pending,
  nomethod,
  expired,
  cancelled,
  failed,
  error,
}

class PaymentCard extends StatelessWidget {
  const PaymentCard({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppTheme.edgePadding),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(AppTheme.radius),
        border: Border.all(color: AppColors.border),
      ),
      child: child,
    );
  }
}

class PaymentSummaryRow extends StatelessWidget {
  const PaymentSummaryRow({
    super.key,
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontFamily: 'Gilroy',
            fontSize: 13,
            fontWeight: FontWeight.w500,
            color: AppColors.text,
          ),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            value,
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
    );
  }
}

class PaymentErrorBanner extends StatelessWidget {
  const PaymentErrorBanner({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.red50,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.red500.withValues(alpha: 0.3)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.error_outline,
            size: 18,
            color: AppColors.red600,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                fontFamily: 'Gilroy',
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: AppColors.red600,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class CountdownPembayaran extends StatelessWidget {
  const CountdownPembayaran({
    super.key,
    required this.secondsLeft,
    this.label = 'Selesaikan pembayaran sebelum',
  });

  final int secondsLeft;
  final String label;

  @override
  Widget build(BuildContext context) {
    final hours = (secondsLeft ~/ 3600).toString().padLeft(2, '0');
    final minutes = ((secondsLeft % 3600) ~/ 60).toString().padLeft(2, '0');
    final seconds = (secondsLeft % 60).toString().padLeft(2, '0');

    return PaymentCard(
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                fontFamily: 'Gilroy',
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.textHeading,
              ),
            ),
          ),
          const SizedBox(width: 8),
          _TimeBox(value: hours),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 3),
            child: Text(
              ':',
              style: TextStyle(
                fontFamily: 'Gilroy',
                fontWeight: FontWeight.w700,
                color: AppColors.textHeading,
              ),
            ),
          ),
          _TimeBox(value: minutes),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 3),
            child: Text(
              ':',
              style: TextStyle(
                fontFamily: 'Gilroy',
                fontWeight: FontWeight.w700,
                color: AppColors.textHeading,
              ),
            ),
          ),
          _TimeBox(value: seconds),
        ],
      ),
    );
  }
}

class _TimeBox extends StatelessWidget {
  const _TimeBox({required this.value});

  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 30,
      height: 26,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppColors.primary,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        value,
        style: const TextStyle(
          fontFamily: 'Gilroy',
          fontSize: 13,
          fontWeight: FontWeight.w700,
          color: AppColors.white,
        ),
      ),
    );
  }
}

class QrisPaymentBox extends StatelessWidget {
  const QrisPaymentBox({
    super.key,
    required this.qrUrl,
    required this.qrString,
    required this.showDebugQrCopy,
    required this.copiedQrUrl,
    required this.onCopyQrUrl,
  });

  final String qrUrl;
  final String qrString;
  final bool showDebugQrCopy;
  final bool copiedQrUrl;
  final VoidCallback onCopyQrUrl;

  @override
  Widget build(BuildContext context) {
    Widget qrContent;
    if (qrUrl.isNotEmpty) {
      qrContent = Image.network(
        qrUrl,
        width: 180,
        height: 180,
        fit: BoxFit.contain,
        errorBuilder: (_, __, ___) => qrString.isNotEmpty
            ? QrImageView(
                data: qrString,
                version: QrVersions.auto,
                size: 180,
                backgroundColor: AppColors.white,
              )
            : const _QrUnavailableBox(),
      );
    } else if (qrString.isNotEmpty) {
      qrContent = QrImageView(
        data: qrString,
        version: QrVersions.auto,
        size: 180,
        backgroundColor: AppColors.white,
      );
    } else {
      qrContent = const _QrUnavailableBox();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.thinPurple,
            borderRadius: BorderRadius.circular(10),
          ),
          alignment: Alignment.center,
          child: qrContent,
        ),
        if (showDebugQrCopy && qrUrl.isNotEmpty) ...[
          const SizedBox(height: 10),
          OutlinedButton.icon(
            key: const Key('copy-qr-url-button'),
            onPressed: onCopyQrUrl,
            icon: Icon(
              copiedQrUrl ? Icons.check : Icons.copy_outlined,
              size: 18,
            ),
            label: Text(copiedQrUrl ? 'URL QR disalin' : 'Salin URL QR'),
          ),
        ],
      ],
    );
  }
}

class _QrUnavailableBox extends StatelessWidget {
  const _QrUnavailableBox();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 140,
      height: 140,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.border),
      ),
      child: const Text(
        'Kode QR\nbelum tersedia',
        textAlign: TextAlign.center,
        style: TextStyle(
          fontFamily: 'Gilroy',
          fontSize: 11,
          fontWeight: FontWeight.w500,
          color: AppColors.text,
        ),
      ),
    );
  }
}

class PaymentStatusOverlay extends StatelessWidget {
  const PaymentStatusOverlay({
    super.key,
    required this.status,
    required this.onClose,
    required this.onRetry,
  });

  final PaymentModalStatus status;
  final VoidCallback onClose;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final isLoading = status == PaymentModalStatus.loading;
    final (
      String title,
      String desc,
      IconData icon,
      Color iconColor,
      Color bgColor,
    ) = switch (status) {
      PaymentModalStatus.loading => (
          'Memeriksa pembayaran...',
          'Mohon tunggu sebentar.',
          Icons.hourglass_top_rounded,
          AppColors.primary,
          AppColors.thinPurple,
        ),
      PaymentModalStatus.paid => (
          'Pembayaran Berhasil',
          'Pembayaran kamu sudah kami terima. Terima kasih!',
          Icons.check_circle_outline,
          AppColors.emerald700,
          AppColors.emerald50,
        ),
      PaymentModalStatus.pending => (
          'Belum Dibayar',
          'Kami belum menerima pembayaran kamu. Selesaikan pembayaran, lalu cek lagi.',
          Icons.access_time,
          AppColors.amber700,
          AppColors.amber50,
        ),
      PaymentModalStatus.nomethod => (
          'Pilih Metode Dulu',
          'Pilih metode pembayaran terlebih dahulu sebelum mengecek status.',
          Icons.info_outline,
          AppColors.primary,
          AppColors.thinPurple,
        ),
      PaymentModalStatus.expired => (
          'Pembayaran Kedaluwarsa',
          'Batas waktu pembayaran sudah habis. Silakan buat pembayaran baru.',
          Icons.access_time,
          AppColors.red600,
          AppColors.red50,
        ),
      PaymentModalStatus.failed => (
          'Pembayaran Gagal',
          'Pembayaran ditolak atau gagal diproses. Silakan coba metode lain.',
          Icons.error_outline,
          AppColors.red600,
          AppColors.red50,
        ),
      PaymentModalStatus.cancelled => (
          'Pembayaran Dibatalkan',
          'Transaksi pembayaran dibatalkan. Silakan buat pembayaran baru bila perlu.',
          Icons.cancel_outlined,
          AppColors.amber700,
          AppColors.amber50,
        ),
      PaymentModalStatus.error => (
          'Gagal Mengecek Status',
          'Terjadi gangguan saat memeriksa status pembayaran. Coba lagi sebentar lagi.',
          Icons.error_outline,
          AppColors.red600,
          AppColors.red50,
        ),
    };

    final canRetry = status == PaymentModalStatus.pending ||
        status == PaymentModalStatus.error;

    return Positioned.fill(
      child: Material(
        color: AppColors.black50,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: isLoading ? null : onClose,
          child: Center(
            child: GestureDetector(
              onTap: () {},
              child: Container(
                margin: const EdgeInsets.all(24),
                constraints: const BoxConstraints(maxWidth: 360),
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: AppColors.white,
                  borderRadius: BorderRadius.circular(AppTheme.radius),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 56,
                      height: 56,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: bgColor,
                        shape: BoxShape.circle,
                      ),
                      child: isLoading
                          ? const SizedBox(
                              width: 24,
                              height: 24,
                              child: CircularProgressIndicator(strokeWidth: 2.5),
                            )
                          : Icon(icon, size: 30, color: iconColor),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      title,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontFamily: 'Gilroy',
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textHeading,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      desc,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontFamily: 'Gilroy',
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: AppColors.text,
                        height: 1.4,
                      ),
                    ),
                    if (!isLoading) ...[
                      const SizedBox(height: 18),
                      Row(
                        children: [
                          if (canRetry) ...[
                            Expanded(
                              child: OutlinedButton(
                                onPressed: onRetry,
                                child: const Text('Cek Lagi'),
                              ),
                            ),
                            const SizedBox(width: 10),
                          ],
                          Expanded(
                            child: FilledButton(
                              onPressed: onClose,
                              child: Text(
                                status == PaymentModalStatus.paid
                                    ? 'Selesai'
                                    : 'Tutup',
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
