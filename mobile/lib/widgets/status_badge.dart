import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class StatusBadge extends StatelessWidget {
  const StatusBadge({
    super.key,
    required this.status,
    this.variant = 'user-tiket',
    this.onPrimary = false,
  });

  final String status;
  final String variant;
  final bool onPrimary;

  @override
  Widget build(BuildContext context) {
    final (Color background, Color foreground) = _colors();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        status,
        style: TextStyle(
          fontFamily: 'Gilroy',
          fontSize: 11,
          fontWeight: FontWeight.w600,
          height: 1,
          color: foreground,
        ),
      ),
    );
  }

  (Color, Color) _colors() {
    if (onPrimary) return (Colors.white24, AppColors.white);

    final styles = switch (variant) {
      'transaksi' => const <String, (Color, Color)>{
          'Menunggu Pembayaran': (AppColors.amber50, AppColors.amber700),
          'Berhasil': (AppColors.emerald50, AppColors.emerald700),
          'Kadaluwarsa': (AppColors.red50, AppColors.red600),
        },
      'order' => const <String, (Color, Color)>{
          'Menunggu Pembayaran': (AppColors.amber50, AppColors.amber700),
          'Selesai': (AppColors.emerald50, AppColors.emerald700),
          'Kadaluwarsa': (AppColors.red50, AppColors.red600),
          'Kedaluwarsa': (AppColors.red50, AppColors.red600),
          'Gagal': (AppColors.red50, AppColors.red600),
          'Dibatalkan': (AppColors.red50, AppColors.red600),
        },
      _ => const <String, (Color, Color)>{
          'Belum check-in': (AppColors.lightPurple, AppColors.white),
          'Check-in': (AppColors.lightPurple, AppColors.white),
          'Pending': (AppColors.amber50, AppColors.amber700),
          'Berhasil': (AppColors.emerald50, AppColors.emerald700),
          'Menunggu Pembayaran': (AppColors.amber50, AppColors.amber700),
          'Selesai': (AppColors.black5, AppColors.black40),
          'Kadaluwarsa': (AppColors.red50, AppColors.red600),
          'Gagal': (AppColors.red50, AppColors.red600),
          'Dibatalkan': (AppColors.black5, AppColors.black60),
        },
    };

    return styles[status] ?? (AppColors.black5, AppColors.black60);
  }
}
