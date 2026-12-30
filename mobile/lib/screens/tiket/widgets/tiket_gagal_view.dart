import 'package:flutter/material.dart';

import '../../../theme/app_theme.dart';
import '../../../widgets/pembayaran/payment_components.dart';

class TiketGagalView extends StatelessWidget {
  const TiketGagalView({
    super.key,
    required this.onReservasi,
  });

  final VoidCallback onReservasi;

  @override
  Widget build(BuildContext context) {
    return PaymentCard(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Column(
          children: [
            Image.asset(
              'assets/images/tiket-gagal.png',
              width: 180,
              fit: BoxFit.contain,
              errorBuilder: (_, __, ___) => const Icon(
                Icons.confirmation_number_outlined,
                size: 64,
                color: AppColors.text,
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Tidak ada tiket aktif',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Gilroy',
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: AppColors.textHeading,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Maaf, kamu belum memiliki tiket aktif. Yuk, pesan ruangan dan mulai aktivitasmu bersama meeThink!',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Gilroy',
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: AppColors.text,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 18),
            FilledButton(
              key: const Key('tiket-reservasi-button'),
              onPressed: onReservasi,
              child: const Text('Reservasi'),
            ),
          ],
        ),
      ),
    );
  }
}
