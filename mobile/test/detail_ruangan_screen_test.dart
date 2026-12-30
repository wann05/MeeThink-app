import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mobile/models/ruangan.dart';
import 'package:mobile/screens/ruangan/detail_ruangan_screen.dart';
import 'package:mobile/theme/app_theme.dart';

Ruangan _sampleRoom({
  String status = 'tersedia',
  List<String> photos = const [
    'https://example.com/a.jpg',
    'https://example.com/b.jpg',
  ],
}) {
  return Ruangan.fromApi({
    'id': '7',
    'name': 'Ruang Study A',
    'caption': 'Ruang nyaman untuk belajar',
    'description': 'Dilengkapi meja luas dan pencahayaan baik.',
    'capacity_max': 5,
    'price_per_hour': 60000,
    'status': status,
    'category_id': '1',
    'category_name': 'Belajar',
    'jenis_id': '2',
    'jenis_name': 'Study Room',
    'fasilitas': [
      {'id': '1', 'name': 'Free Wi-Fi', 'icon': 'wifi'},
      {'id': '2', 'name': 'AC', 'icon': 'ac'},
    ],
    'photos': [
      for (var i = 0; i < photos.length; i++)
        {'id': '${i + 1}', 'url': photos[i], 'position': i},
    ],
    'aturan_penggunaan': [
      {'id': '1', 'aturan': 'Tidak merokok', 'jenis_id': '2'},
      {'id': '2', 'aturan': 'Jaga kebersihan', 'jenis_id': '2'},
    ],
  });
}

Widget _buildScreen({
  required Ruangan room,
  required Future<void> Function(Ruangan) onPesan,
}) {
  return MaterialApp(
    theme: AppTheme.theme,
    home: DetailRuanganScreen(room: room, onPesan: onPesan),
  );
}

void main() {
  testWidgets('renders full detail at 360px and forwards Pesan Sekarang once', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    var calls = 0;
    await tester.pumpWidget(
      _buildScreen(room: _sampleRoom(), onPesan: (_) async => calls++),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Detail Ruangan'), findsOneWidget);
    expect(find.text('Ruang Study A'), findsOneWidget);
    expect(find.text('Study Room'), findsOneWidget);
    expect(find.text('Tersedia'), findsOneWidget);
    expect(find.text('5 orang'), findsOneWidget);
    expect(find.text('Rp 60.000 / jam'), findsOneWidget);
    expect(find.text('Ruang nyaman untuk belajar'), findsOneWidget);
    expect(find.text('Dilengkapi meja luas dan pencahayaan baik.'), findsOneWidget);
    expect(find.text('Free Wi-Fi'), findsOneWidget);
    expect(find.text('AC'), findsOneWidget);
    expect(find.text('1. Tidak merokok'), findsOneWidget);
    expect(find.text('2. Jaga kebersihan'), findsOneWidget);
    expect(find.byType(PageView), findsOneWidget);

    await tester.tap(find.text('Pesan Sekarang'));
    await tester.pumpAndSettle();
    expect(calls, 1);
  });

  testWidgets('disables booking for tidak_tersedia and dalam_perbaikan', (
    WidgetTester tester,
  ) async {
    for (final status in ['tidak_tersedia', 'dalam_perbaikan']) {
      var calls = 0;
      await tester.pumpWidget(
        _buildScreen(
          room: _sampleRoom(status: status),
          onPesan: (_) async => calls++,
        ),
      );
      await tester.pumpAndSettle();

      final button = tester.widget<FilledButton>(find.byType(FilledButton));
      expect(button.onPressed, isNull);
      expect(find.text('Ruangan ini sedang tidak dapat dipesan.'), findsOneWidget);
      expect(find.text('Pesan Sekarang'), findsOneWidget);

      await tester.tap(find.text('Pesan Sekarang'));
      await tester.pumpAndSettle();
      expect(calls, 0);
    }
  });

  testWidgets('prevents double tap while onPesan is in flight', (
    WidgetTester tester,
  ) async {
    final completer = Completer<void>();
    var calls = 0;

    await tester.pumpWidget(
      _buildScreen(
        room: _sampleRoom(),
        onPesan: (_) async {
          calls++;
          await completer.future;
        },
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byType(FilledButton));
    await tester.pump();
    await tester.tap(find.byType(FilledButton));
    await tester.pump();

    expect(calls, 1);
    expect(find.text('Menyiapkan...'), findsOneWidget);
    final busyButton = tester.widget<FilledButton>(find.byType(FilledButton));
    expect(busyButton.onPressed, isNull);

    completer.complete();
    await tester.pumpAndSettle();
    expect(find.text('Pesan Sekarang'), findsOneWidget);
    final idleButton = tester.widget<FilledButton>(find.byType(FilledButton));
    expect(idleButton.onPressed, isNotNull);
  });

  testWidgets('renders placeholder without photos', (WidgetTester tester) async {
    await tester.pumpWidget(
      _buildScreen(
        room: _sampleRoom(photos: const []),
        onPesan: (_) async {},
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byType(PageView), findsNothing);
    expect(find.byIcon(Icons.meeting_room_outlined), findsOneWidget);
  });
}
