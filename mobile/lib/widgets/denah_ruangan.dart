import 'package:flutter/material.dart';

import '../models/ruangan.dart';
import '../theme/app_theme.dart';

const List<({String id, double x, double y})> _individualSeats = [
  // A1 - A7 (x = 8)
  (id: 'A1', x: 8, y: 8.5),
  (id: 'A2', x: 8, y: 21.9),
  (id: 'A3', x: 8, y: 35.3),
  (id: 'A4', x: 8, y: 48.5),
  (id: 'A5', x: 8, y: 61.3),
  (id: 'A6', x: 8, y: 73.3),
  (id: 'A7', x: 8, y: 84),
  // B1 - B4 (y = 8.5)
  (id: 'B1', x: 29, y: 8.5),
  (id: 'B2', x: 43, y: 8.5),
  (id: 'B3', x: 57, y: 8.5),
  (id: 'B4', x: 71, y: 8.5),
  // C1 - C7 (x = 92)
  (id: 'C1', x: 92, y: 8.5),
  (id: 'C2', x: 92, y: 21.9),
  (id: 'C3', x: 92, y: 35.3),
  (id: 'C4', x: 92, y: 48.5),
  (id: 'C5', x: 92, y: 61.3),
  (id: 'C6', x: 92, y: 73.3),
  (id: 'C7', x: 92, y: 84.6),
  // D1 - D5 (x = 26)
  (id: 'D1', x: 26, y: 28),
  (id: 'D2', x: 26, y: 41.2),
  (id: 'D3', x: 26, y: 53.8),
  (id: 'D4', x: 26, y: 66.2),
  (id: 'D5', x: 26, y: 78.7),
  // E1 - E5 (x = 40.7)
  (id: 'E1', x: 40.7, y: 28),
  (id: 'E2', x: 40.7, y: 41.2),
  (id: 'E3', x: 40.7, y: 53.8),
  (id: 'E4', x: 40.7, y: 66.2),
  (id: 'E5', x: 40.7, y: 78.7),
  // F1 - F5 (x = 59.7)
  (id: 'F1', x: 59.7, y: 28),
  (id: 'F2', x: 59.7, y: 41.2),
  (id: 'F3', x: 59.7, y: 53.8),
  (id: 'F4', x: 59.7, y: 66.2),
  (id: 'F5', x: 59.7, y: 78.7),
  // G1 - G5 (x = 74.8)
  (id: 'G1', x: 74.8, y: 28),
  (id: 'G2', x: 74.8, y: 41.2),
  (id: 'G3', x: 74.8, y: 53.8),
  (id: 'G4', x: 74.8, y: 66.2),
  (id: 'G5', x: 74.8, y: 78.7),
];

const List<double> _topVerticalDividers = [21.9, 35.9, 50, 63.9, 78];
const List<double> _sideHorizontalDividers = [15, 28.5, 41.9, 54.7, 67.2, 78.9];
const List<double> _middleHorizontalDividers = [34.8, 47.7, 60, 72.3];

class _RoomBox {
  const _RoomBox({
    required this.code,
    required this.x,
    required this.y,
    required this.w,
    required this.h,
  });

  final String code;
  final double x;
  final double y;
  final double w;
  final double h;
}

class _PlanLabel {
  const _PlanLabel({required this.text, required this.x, required this.y});

  final String text;
  final double x;
  final double y;
}

class _RoomMapConfig {
  const _RoomMapConfig({
    required this.rooms,
    required this.labels,
    required this.entranceX,
    required this.entranceY,
    required this.bottomEntrance,
  });

  final List<_RoomBox> rooms;
  final List<_PlanLabel> labels;
  final double entranceX;
  final double entranceY;
  final bool bottomEntrance;
}

const Map<String, _RoomMapConfig> _roomConfigs = {
  'study': _RoomMapConfig(
    rooms: [
      _RoomBox(code: 'SR01', x: 6, y: 4, w: 28, h: 24),
      _RoomBox(code: 'SR02', x: 36, y: 4, w: 28, h: 24),
      _RoomBox(code: 'SR03', x: 66, y: 4, w: 28, h: 24),
      _RoomBox(code: 'SR04', x: 6, y: 34, w: 28, h: 26),
      _RoomBox(code: 'SR05', x: 36, y: 34, w: 28, h: 26),
    ],
    labels: [
      _PlanLabel(text: 'Lorong', x: 50, y: 31),
      _PlanLabel(text: 'Lobby', x: 80, y: 41),
    ],
    entranceX: 80,
    entranceY: 55,
    bottomEntrance: true,
  ),
  'discussion': _RoomMapConfig(
    rooms: [
      _RoomBox(code: 'DR01', x: 8, y: 4, w: 27, h: 24),
      _RoomBox(code: 'DR02', x: 37, y: 4, w: 27, h: 24),
      _RoomBox(code: 'DR03', x: 66, y: 4, w: 27, h: 24),
      _RoomBox(code: 'DR04', x: 8, y: 36, w: 27, h: 24),
      _RoomBox(code: 'DR05', x: 37, y: 36, w: 27, h: 24),
      _RoomBox(code: 'DR06', x: 66, y: 36, w: 27, h: 24),
    ],
    labels: [_PlanLabel(text: 'Lorong', x: 50, y: 32)],
    entranceX: 12,
    entranceY: 32,
    bottomEntrance: false,
  ),
  'meeting': _RoomMapConfig(
    rooms: [
      _RoomBox(code: 'MR01', x: 6, y: 4, w: 36, h: 22),
      _RoomBox(code: 'MR02', x: 58, y: 4, w: 36, h: 22),
      _RoomBox(code: 'MR03', x: 6, y: 38, w: 36, h: 22),
      _RoomBox(code: 'MR04', x: 58, y: 38, w: 36, h: 22),
    ],
    labels: [_PlanLabel(text: 'Lorong', x: 50, y: 32)],
    entranceX: 50,
    entranceY: 58,
    bottomEntrance: true,
  ),
  'conference': _RoomMapConfig(
    rooms: [
      _RoomBox(code: 'CR01', x: 6, y: 4, w: 38, h: 48),
      _RoomBox(code: 'CR02', x: 56, y: 4, w: 38, h: 48),
    ],
    labels: [_PlanLabel(text: 'Lorong', x: 50, y: 38)],
    entranceX: 50,
    entranceY: 58,
    bottomEntrance: true,
  ),
  'workshop': _RoomMapConfig(
    rooms: [
      _RoomBox(code: 'WR01', x: 4, y: 4, w: 44, h: 48),
      _RoomBox(code: 'WR02', x: 52, y: 4, w: 44, h: 48),
    ],
    labels: [_PlanLabel(text: 'Lorong', x: 28, y: 58)],
    entranceX: 50,
    entranceY: 58,
    bottomEntrance: true,
  ),
};

String _jenisDenahDariRoom(Ruangan room) {
  final raw = room.jenisName.isNotEmpty ? room.jenisName : room.categoryName;
  final lower = raw.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
  if (lower.contains('individual') || lower.contains('individu')) {
    return 'individual';
  }
  if (lower.contains('study')) return 'study';
  if (lower.contains('discussion')) return 'discussion';
  if (lower.contains('meeting')) return 'meeting';
  if (lower.contains('conference')) return 'conference';
  if (lower.contains('workshop')) return 'workshop';

  return switch (room.jenisId) {
    '1' => 'individual',
    '2' => 'study',
    '3' => 'discussion',
    '4' => 'meeting',
    '5' => 'conference',
    '6' => 'workshop',
    _ => 'unknown',
  };
}

class DenahRuanganWidget extends StatelessWidget {
  const DenahRuanganWidget({
    super.key,
    required this.room,
    required this.onSeatSelected,
    required this.occupiedCodes,
    this.selectedSeat,
  });

  final Ruangan room;
  final ValueChanged<String> onSeatSelected;
  final List<String> occupiedCodes;
  final String? selectedSeat;

  static const Color _wallColor = Color(0xFFD9D9D9);
  static const Color _planBg = Color(0xFFF7F7F7);

  @override
  Widget build(BuildContext context) {
    final jenis = _jenisDenahDariRoom(room);
    if (jenis == 'unknown') {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        decoration: BoxDecoration(
          color: _planBg,
          borderRadius: BorderRadius.circular(AppTheme.radius),
          border: Border.all(color: AppColors.border),
        ),
        child: const Text(
          'Denah untuk jenis ruangan ini belum tersedia.',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: 'Gilroy',
            fontSize: 13,
            fontWeight: FontWeight.w500,
            color: AppColors.text,
          ),
        ),
      );
    }

    final isIndividual = jenis == 'individual';
    final config = isIndividual ? null : _roomConfigs[jenis];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _DenahLegend(),
        const SizedBox(height: 12),
        InteractiveViewer(
          minScale: 1.0,
          maxScale: 2.5,
          child: AspectRatio(
            aspectRatio: isIndividual ? 1240 / 1265 : 100 / 64,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final width = constraints.maxWidth;
                final height = constraints.maxHeight;
                if (isIndividual) {
                  return _buildSeatMap(width, height);
                }
                return _buildRoomMap(config!, width, height);
              },
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSeatMap(double width, double height) {
    final seatSize = width * 0.088;
    const wallThickness = 2.5;

    return Container(
      width: width,
      height: height,
      decoration: const BoxDecoration(
        color: _planBg,
        border: Border(
          left: BorderSide(color: _wallColor, width: wallThickness),
          right: BorderSide(color: _wallColor, width: wallThickness),
          top: BorderSide(color: _wallColor, width: wallThickness),
        ),
      ),
      child: Stack(
        children: [
          for (final left in _topVerticalDividers)
            Positioned(
              left: width * left / 100 - 1,
              top: height * 0.015,
              width: 2,
              height: height * 0.133,
              child: const ColoredBox(color: _wallColor),
            ),
          for (final top in _sideHorizontalDividers)
            Positioned(
              left: 0,
              top: height * top / 100 - 1,
              width: width * 0.148,
              height: 2,
              child: const ColoredBox(color: _wallColor),
            ),
          for (final top in _sideHorizontalDividers)
            Positioned(
              left: width * 0.855,
              top: height * top / 100 - 1,
              width: width * 0.145,
              height: 2,
              child: const ColoredBox(color: _wallColor),
            ),
          for (final top in _middleHorizontalDividers)
            Positioned(
              left: width * 0.192,
              top: height * top / 100 - 1,
              width: width * 0.277,
              height: 2,
              child: const ColoredBox(color: _wallColor),
            ),
          for (final top in _middleHorizontalDividers)
            Positioned(
              left: width * 0.532,
              top: height * top / 100 - 1,
              width: width * 0.278,
              height: 2,
              child: const ColoredBox(color: _wallColor),
            ),
          for (final left in const [33.0, 67.1])
            Positioned(
              left: width * left / 100 - 1,
              top: height * 0.213,
              width: 2,
              height: height * 0.641,
              child: const ColoredBox(color: _wallColor),
            ),
          Positioned(
            left: 0,
            bottom: 0,
            width: width * 0.40,
            height: wallThickness,
            child: const ColoredBox(color: _wallColor),
          ),
          Positioned(
            left: width * 0.595,
            bottom: 0,
            width: width * 0.405,
            height: wallThickness,
            child: const ColoredBox(color: _wallColor),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 6,
            child: const Center(
              child: Text(
                'Pintu',
                style: TextStyle(
                  fontFamily: 'Gilroy',
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: AppColors.text,
                ),
              ),
            ),
          ),
          for (final seat in _individualSeats)
            Positioned(
              left: width * seat.x / 100 - seatSize / 2,
              top: height * seat.y / 100 - seatSize / 2,
              width: seatSize,
              height: seatSize,
              child: _UnitButton(
                code: seat.id,
                occupied: occupiedCodes.contains(seat.id),
                selected: selectedSeat == seat.id,
                fontSize: 9.5,
                onTap: () => onSeatSelected(seat.id),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildRoomMap(_RoomMapConfig config, double width, double height) {
    const wallThickness = 2.5;
    final gapFrom = (config.entranceX - 5).clamp(0.0, 100.0);
    final gapTo = (config.entranceX + 5).clamp(0.0, 100.0);

    return Container(
      width: width,
      height: height,
      decoration: const BoxDecoration(
        color: _planBg,
        border: Border(
          left: BorderSide(color: _wallColor, width: wallThickness),
          right: BorderSide(color: _wallColor, width: wallThickness),
          top: BorderSide(color: _wallColor, width: wallThickness),
        ),
      ),
      child: Stack(
        children: [
          if (config.bottomEntrance) ...[
            Positioned(
              left: 0,
              bottom: 0,
              width: width * gapFrom / 100,
              height: wallThickness,
              child: const ColoredBox(color: _wallColor),
            ),
            Positioned(
              left: width * gapTo / 100,
              bottom: 0,
              width: width * (100 - gapTo) / 100,
              height: wallThickness,
              child: const ColoredBox(color: _wallColor),
            ),
            Positioned(
              left: width * config.entranceX / 100 - 24,
              bottom: 4,
              width: 48,
              child: const Center(
                child: Text(
                  'Pintu',
                  style: TextStyle(
                    fontFamily: 'Gilroy',
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: AppColors.text,
                  ),
                ),
              ),
            ),
          ] else ...[
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: wallThickness,
              child: const ColoredBox(color: _wallColor),
            ),
            Positioned(
              left: width * 0.02,
              top: height * config.entranceY / 64 - 7,
              child: const Text(
                'Pintu',
                style: TextStyle(
                  fontFamily: 'Gilroy',
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: AppColors.text,
                ),
              ),
            ),
          ],
          for (final label in config.labels)
            Positioned(
              left: width * label.x / 100 - 24,
              top: height * label.y / 64 - 7,
              width: 48,
              child: Center(
                child: Text(
                  label.text,
                  style: const TextStyle(
                    fontFamily: 'Gilroy',
                    fontSize: 10,
                    fontWeight: FontWeight.w500,
                    color: AppColors.text,
                  ),
                ),
              ),
            ),
          for (final area in config.rooms)
            Positioned(
              left: width * area.x / 100,
              top: height * area.y / 64,
              width: width * area.w / 100,
              height: height * area.h / 64,
              child: _UnitButton(
                code: area.code,
                occupied: occupiedCodes.contains(area.code),
                selected: selectedSeat == area.code,
                fontSize: 12,
                onTap: () => onSeatSelected(area.code),
              ),
            ),
        ],
      ),
    );
  }
}

class _UnitButton extends StatelessWidget {
  const _UnitButton({
    required this.code,
    required this.occupied,
    required this.selected,
    required this.fontSize,
    required this.onTap,
  });

  final String code;
  final bool occupied;
  final bool selected;
  final double fontSize;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (Color bg, Color border, Color textColor, String statusText) =
        occupied
            ? (
                const Color(0xFFFDE2E2),
                const Color(0xFFF3B9B9),
                const Color(0xFFB45454),
                'Terisi',
              )
            : selected
                ? (
                    const Color(0xFFDDF7E8),
                    const Color(0xFF5FBF8A),
                    const Color(0xFF1F7A4D),
                    'Dipilih',
                  )
                : (
                    AppColors.white,
                    const Color(0xFFD1D5DB),
                    const Color(0xFF4B5563),
                    'Tersedia',
                  );

    return Semantics(
      button: true,
      enabled: !occupied,
      selected: selected,
      label: '$code - $statusText',
      child: Material(
        color: bg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(6),
          side: BorderSide(color: border),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(6),
          onTap: occupied ? null : onTap,
          child: Center(
            child: Text(
              code,
              maxLines: 1,
              overflow: TextOverflow.clip,
              style: TextStyle(
                fontFamily: 'Gilroy',
                fontSize: fontSize,
                fontWeight: FontWeight.w600,
                color: textColor,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DenahLegend extends StatelessWidget {
  const _DenahLegend();

  @override
  Widget build(BuildContext context) {
    return const Wrap(
      spacing: 12,
      runSpacing: 6,
      children: [
        _LegendItem(
          label: 'Tersedia',
          color: AppColors.white,
          borderColor: Color(0xFFD1D5DB),
        ),
        _LegendItem(
          label: 'Dipilih',
          color: Color(0xFFDDF7E8),
          borderColor: Color(0xFF5FBF8A),
        ),
        _LegendItem(
          label: 'Terisi',
          color: Color(0xFFFDE2E2),
          borderColor: Color(0xFFF3B9B9),
        ),
      ],
    );
  }
}

class _LegendItem extends StatelessWidget {
  const _LegendItem({
    required this.label,
    required this.color,
    required this.borderColor,
  });

  final String label;
  final Color color;
  final Color borderColor;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(3),
            border: Border.all(color: borderColor),
          ),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: const TextStyle(
            fontFamily: 'Gilroy',
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: AppColors.text,
          ),
        ),
      ],
    );
  }
}
