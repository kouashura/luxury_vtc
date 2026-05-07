import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luxury_vtc/main.dart';

void main() {
  testWidgets('Luxury VTC app starts', (WidgetTester tester) async {
    // Build our app and trigger a frame
    await tester.pumpWidget(const LuxuryVTCApp());

    // Verify that the app launches without crashing
    expect(find.byType(MaterialApp), findsOneWidget);
  });
}