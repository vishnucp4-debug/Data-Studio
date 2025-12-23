// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.


import 'package:flutter_test/flutter_test.dart';

import 'package:dmaker/main.dart';

void main() {
  testWidgets('App loads correctly', (WidgetTester tester) async {
    // Build our app and trigger a frame.
    await tester.pumpWidget(const MyApp());

    // Verify that the app bar title is present.
    expect(find.text('Dmaker - Dataset Maker'), findsOneWidget);

    // Verify that the form fields are present.
    expect(find.text('Problem Statement / Data Explanation'), findsOneWidget);
    expect(find.text('Preferred Dataset Format'), findsOneWidget);
    expect(find.text('Number of Records'), findsOneWidget);
    expect(find.text('Domain (optional)'), findsOneWidget);
    expect(find.text('Gemini API Key'), findsOneWidget);
  });
}
