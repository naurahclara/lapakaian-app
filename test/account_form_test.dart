import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lapakaian_app/widgets.dart';

void main() {
  group('LabeledField', () {
    testWidgets('shows its label and hint', (tester) async {
      final controller = TextEditingController();
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LabeledField(
              label: 'Nama pengguna',
              controller: controller,
              hint: 'Masukkan nama pengguna',
            ),
          ),
        ),
      );

      expect(find.text('Nama pengguna'), findsOneWidget);
      expect(find.byType(TextField), findsOneWidget);
      expect(
        find.byWidgetPredicate(
          (widget) => widget is TextField &&
              widget.decoration?.hintText == 'Masukkan nama pengguna',
        ),
        findsOneWidget,
      );
    });

    testWidgets('can obscure password input', (tester) async {
      final controller = TextEditingController();
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LabeledField(
              label: 'Password',
              controller: controller,
              obscure: true,
            ),
          ),
        ),
      );

      expect(find.text('Password'), findsOneWidget);
      expect(tester.widget<TextField>(find.byType(TextField)).obscureText, isTrue);
    });
  });
}
