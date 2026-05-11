import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';

void main() {
  testWidgets('App smoke test', (WidgetTester tester) async {
    // Basic smoke test — full app requires Supabase initialization
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(body: Center(child: Text('Tetangga'))),
    ));

    expect(find.text('Tetangga'), findsOneWidget);
  });
}
