import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:myamanah/screens/auth/auth_form.dart';

void main() {
  testWidgets('auth panel renders login form', (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(child: AuthPanel()),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Log Masuk'), findsWidgets);
    expect(find.text('Kata Laluan'), findsOneWidget);
  });
}