import 'package:flutter/material.dart';

import '../../../theme/app_theme.dart';

class Ringkasan extends StatelessWidget {
  const Ringkasan({
    super.key,
    required this.total,
    required this.aktif,
    required this.belumBayar,
  });

  final int total;
  final int aktif;
  final int belumBayar;

  @override
  Widget build(BuildContext context) {
    final items = <(String, int)>[
      ('Total', total),
      ('Aktif', aktif),
      ('Belum bayar', belumBayar),
    ];

    return Container(
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(AppTheme.radius),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0)
              Container(width: 1, height: 52, color: AppColors.border),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
                child: Column(
                  children: [
                    Text(
                      '${items[i].$2}',
                      style: const TextStyle(
                        fontFamily: 'Gilroy',
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textHeading,
                        height: 1.1,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      items[i].$1,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontFamily: 'Gilroy',
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        color: AppColors.text,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
