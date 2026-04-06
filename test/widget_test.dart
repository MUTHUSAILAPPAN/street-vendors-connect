import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:street_vendors_connect/main.dart';

void main() {
  testWidgets('renders startup error screen', (WidgetTester tester) async {
    await tester.pumpWidget(
      const AppStartupError(errorMessage: 'test error'),
    );

    expect(find.byType(MaterialApp), findsOneWidget);
    expect(find.textContaining('App failed to start:'), findsOneWidget);
    expect(find.textContaining('test error'), findsOneWidget);
  });
}
