import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import 'package:vaultkit/ui/entry/password_generator_sheet.dart';
import 'package:vaultkit/ui/splash/splash_screen.dart';
import 'package:vaultkit/ui/widgets/password_strength.dart';

void main() {
  testWidgets('splash shows the brand and the private by design footer', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: SplashScreen()));

    expect(find.text('Vaultkit'), findsOneWidget);
    expect(find.text('PRIVATE BY DESIGN'), findsOneWidget);
    expect(find.byIcon(Symbols.shield_lock_rounded), findsOneWidget);
  });

  testWidgets('strength bar labels a strong password', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: StrengthBar(password: 'Correct-Horse-9!')),
      ),
    );

    expect(find.text('Strong password'), findsOneWidget);
  });

  testWidgets('password generator sheet generates and returns a password', (
    tester,
  ) async {
    String? chosen;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: FilledButton(
                onPressed: () async {
                  chosen = await showPasswordGeneratorSheet(context);
                },
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.text('Password generator'), findsOneWidget);
    expect(find.text('16 characters'), findsOneWidget);
    final first = tester
        .widget<SelectableText>(find.byType(SelectableText))
        .data;
    expect(first, hasLength(16));

    await tester.tap(find.text('Generate'));
    await tester.pump();
    final second = tester
        .widget<SelectableText>(find.byType(SelectableText))
        .data;
    expect(second, hasLength(16));

    await tester.tap(find.text('Use password'));
    await tester.pumpAndSettle();
    expect(chosen, isNotNull);
    expect(chosen, hasLength(16));
  });

  testWidgets('password generator disables actions with no character types', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: PasswordGeneratorSheet())),
    );

    await tester.tap(find.text('Password length'));
    await tester.pumpAndSettle();
    for (final label in ['Uppercase', 'Lowercase', 'Digits', 'Symbols']) {
      await tester.tap(find.text(label));
      await tester.pump();
    }
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(find.text('Select at least one character type.'), findsOneWidget);

    final generate = tester.widget<OutlinedButton>(
      find.ancestor(
        of: find.text('Generate'),
        matching: find.byType(OutlinedButton),
      ),
    );
    expect(generate.onPressed, isNull);
  });
}
