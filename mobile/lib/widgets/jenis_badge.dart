import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class JenisBadge extends StatelessWidget {
  const JenisBadge({super.key, required this.jenis});

  final String jenis;

  @override
  Widget build(BuildContext context) {
    final (Color background, Color foreground) = switch (jenis) {
      'Booking Ruangan' => (
          AppColors.primary.withValues(alpha: 0.1),
          AppColors.primary,
        ),
      'Mee Food' => (
          AppColors.navy.withValues(alpha: 0.1),
          AppColors.navy,
        ),
      _ => (AppColors.black5, AppColors.black60),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        jenis,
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
}
