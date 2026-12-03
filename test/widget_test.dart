// Basic smoke test. The default counter template was removed because this app
// (扬帆) has no counter UI and uses a sqflite-backed app shell that needs platform
// initialization not available in a plain widget test.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('renders a trivial widget', (WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: Text('扬帆'))));
    expect(find.text('扬帆'), findsOneWidget);
  });
}
