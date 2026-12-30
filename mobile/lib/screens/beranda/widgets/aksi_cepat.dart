import 'package:flutter/material.dart';

import '../../../theme/app_theme.dart';

class AksiCepat extends StatelessWidget {
  const AksiCepat({
    super.key,
    required this.onRuangan,
    required this.onMeeFood,
    required this.onRiwayat,
  });

  final VoidCallback onRuangan;
  final VoidCallback onMeeFood;
  final VoidCallback onRiwayat;

  @override
  Widget build(BuildContext context) {
    final items = <(String, IconData, VoidCallback)>[
      ('Ruangan', Icons.meeting_room_outlined, onRuangan),
      ('MeeFood', Icons.restaurant_menu_outlined, onMeeFood),
      ('Riwayat', Icons.history, onRiwayat),
    ];

    return Row(
      children: [
        for (final item in items)
          Expanded(
            child: InkWell(
              onTap: item.$3,
              borderRadius: BorderRadius.circular(AppTheme.radius),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Column(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: AppColors.thinPurple,
                        borderRadius: BorderRadius.circular(AppTheme.radius),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Icon(
                        item.$2,
                        size: 22,
                        color: AppColors.brightPurple,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      item.$1,
                      style: const TextStyle(
                        fontFamily: 'Gilroy',
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: AppColors.textHeading,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}
