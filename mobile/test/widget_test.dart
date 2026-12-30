import 'package:flutter_test/flutter_test.dart';

import 'package:mobile/main.dart';

void main() {
  testWidgets('MeethinkApp builds', (WidgetTester tester) async {
    await tester.pumpWidget(const MeethinkApp());
    expect(tester.takeException(), isNull);
  });
}
