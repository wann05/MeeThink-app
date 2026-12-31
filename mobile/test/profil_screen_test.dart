import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mobile/screens/profil/profil_screen.dart';
import 'package:mobile/theme/app_theme.dart';

void main() {
  test('ProfilScreen widget exists', () {
    const widget = ProfilScreen();
    expect(widget, isA<ProfilScreen>());
  });

  testWidgets('ProfilScreen pumps without error', (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.theme, home: ProfilScreen()),
    );
    expect(find.byType(ProfilScreen), findsOneWidget);
    expect(find.text('Profil Saya'), findsOneWidget);
  });
}