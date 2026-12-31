import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/auth_provider.dart';
import '../../providers/beranda_provider.dart';
import '../../theme/app_theme.dart';
import '../../utils/format.dart';
import 'widgets/aksi_cepat.dart';
import 'widgets/kartu_booking.dart';
import 'widgets/kartu_transaksi.dart';
import 'widgets/ringkasan.dart';
import 'widgets/tiket_utama.dart';

class BerandaScreen extends StatelessWidget {
  const BerandaScreen({
    super.key,
    required this.onSwitchTab,
    required this.onComingSoon,
    this.onOpenRiwayat,
  });

  final ValueChanged<int> onSwitchTab;
  final VoidCallback onComingSoon;
  final VoidCallback? onOpenRiwayat;

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final beranda = context.watch<BerandaProvider>();
    final now = DateTime.now();

    return RefreshIndicator(
      onRefresh: beranda.load,
      color: AppColors.brightPurple,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppTheme.edgePadding,
          AppTheme.edgePadding,
          AppTheme.edgePadding,
          24,
        ),
        children: [
          Text(
            '${getGreeting(now.hour)}, ${auth.user?.name ?? 'Pengguna'}',
            style: const TextStyle(
              fontFamily: 'Gilroy',
              fontSize: 22,
              fontWeight: FontWeight.w700,
              color: AppColors.textHeading,
              height: 1.2,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            formatTanggal(now),
            style: const TextStyle(
              fontFamily: 'Gilroy',
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: AppColors.text,
            ),
          ),
          const SizedBox(height: 16),
          _content(context, beranda),
        ],
      ),
    );
  }

  Widget _content(BuildContext context, BerandaProvider beranda) {
    switch (beranda.status) {
      case BerandaStatus.loading:
        return const _LoadingPlaceholder();
      case BerandaStatus.error:
        return _ErrorState(
          message: beranda.errorMessage ?? 'Gagal memuat beranda.',
          onRetry: beranda.load,
        );
      case BerandaStatus.ready:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (beranda.tiketUtama != null)
              TiketUtama(booking: beranda.tiketUtama!)
            else
              _EmptyTiket(onPesanRuangan: () => onSwitchTab(1)),
            const SizedBox(height: 16),
            Ringkasan(
              total: beranda.totalBooking,
              aktif: beranda.bookingAktif,
              belumBayar: beranda.belumBayar,
            ),
            const SizedBox(height: 16),
            AksiCepat(
              onRuangan: () => onSwitchTab(1),
              onMeeFood: () => onSwitchTab(2),
              onRiwayat: onOpenRiwayat ?? onComingSoon,
            ),
            if (beranda.bookingLainnya.isNotEmpty) ...[
              const SizedBox(height: 20),
              const Text(
                'Booking lainnya',
                style: TextStyle(
                  fontFamily: 'Gilroy',
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textHeading,
                ),
              ),
              const SizedBox(height: 10),
              ...beranda.bookingLainnya.map(
                (booking) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: KartuBooking(booking: booking),
                ),
              ),
            ],
            const SizedBox(height: 20),
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Transaksi terbaru',
                    style: TextStyle(
                      fontFamily: 'Gilroy',
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textHeading,
                    ),
                  ),
                ),
                InkWell(
                  onTap: onOpenRiwayat ?? onComingSoon,
                  borderRadius: BorderRadius.circular(8),
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 2, vertical: 16),
                    child: Text(
                      'Lihat semua',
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
            const SizedBox(height: 10),
            if (beranda.transaksiTerbaru.isEmpty)
              const _EmptyTransaksi()
            else
              ...beranda.transaksiTerbaru.map(
                (transaksi) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: KartuTransaksi(transaksi: transaksi),
                ),
              ),
          ],
        );
    }
  }
}

class _LoadingPlaceholder extends StatelessWidget {
  const _LoadingPlaceholder();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _GreyBox(height: 150),
        const SizedBox(height: 16),
        _GreyBox(height: 68),
        const SizedBox(height: 16),
        _GreyBox(height: 64),
      ],
    );
  }
}

class _GreyBox extends StatelessWidget {
  const _GreyBox({required this.height});

  final double height;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      decoration: BoxDecoration(
        color: const Color(0xFFE8E8EE),
        borderRadius: BorderRadius.circular(AppTheme.radius),
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.message, required this.onRetry});

  final String message;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 28),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(AppTheme.radius),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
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
            onPressed: onRetry,
            child: const Text('Coba lagi'),
          ),
        ],
      ),
    );
  }
}

class _EmptyTiket extends StatelessWidget {
  const _EmptyTiket({required this.onPesanRuangan});

  final VoidCallback onPesanRuangan;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(AppTheme.radius),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          Image.asset('assets/images/tiket-gagal.png', width: 160),
          const SizedBox(height: 16),
          const Text(
            'Kamu belum punya tiket aktif',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Gilroy',
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: AppColors.text,
            ),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: onPesanRuangan,
            child: const Text('Pesan ruangan'),
          ),
        ],
      ),
    );
  }
}

class _EmptyTransaksi extends StatelessWidget {
  const _EmptyTransaksi();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(AppTheme.radius),
        border: Border.all(color: AppColors.border),
      ),
      child: const Text(
        'Belum ada transaksi.',
        textAlign: TextAlign.center,
        style: TextStyle(
          fontFamily: 'Gilroy',
          fontSize: 14,
          fontWeight: FontWeight.w500,
          color: AppColors.text,
        ),
      ),
    );
  }
}
