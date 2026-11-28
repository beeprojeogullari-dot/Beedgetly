import 'package:beedgetly/core/theme/app_colors.dart';
import 'package:beedgetly/core/widgets/depth_button.dart';
import 'package:beedgetly/features/auth/presentation/consent_checkbox.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('registration needs both required consents and the privacy notice', (tester) async {
    final results = <bool>[];
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(brightness: Brightness.dark, extensions: const [AppColors.darkGold]),
        home: Scaffold(body: _Harness(onResult: results.add)),
      ),
    );

    expect(find.byType(ConsentCheckbox), findsNWidgets(3));

    await tester.tap(find.text('Hesap oluştur'));
    await tester.pumpAndSettle();
    expect(results, [false]);
    expect(find.textContaining('Açık Rıza Metni ve Kullanım Koşulları onaylanmalı'), findsOneWidget);
    expect(find.text('Okudum, onaylıyorum'), findsNothing);

    await tester.tap(find.byType(Checkbox).at(0));
    await tester.pump();
    await tester.tap(find.byType(Checkbox).at(1));
    await tester.pump();
    await tester.tap(find.text('Hesap oluştur'));
    await tester.pumpAndSettle();

    expect(find.text('Aydınlatma Metni'), findsOneWidget);
    DepthButton continueButton() =>
        tester.widget<DepthButton>(find.widgetWithText(DepthButton, 'Devam et'));
    expect(continueButton().onPressed, isNull);

    await tester.tap(find.text('Okudum, onaylıyorum'));
    await tester.pump();
    expect(continueButton().onPressed, isNotNull);

    await tester.tap(find.text('Devam et'));
    await tester.pumpAndSettle();
    expect(results, [false, true]);
    expect(find.text('Aydınlatma Metni'), findsNothing);
  });

  testWidgets('closing the privacy notice cancels registration', (tester) async {
    final results = <bool>[];
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(brightness: Brightness.dark, extensions: const [AppColors.darkGold]),
        home: Scaffold(
          body: _Harness(
            onResult: results.add,
            initial: const ConsentChoices(explicitConsent: true, terms: true),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Hesap oluştur'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Kapat'));
    await tester.pumpAndSettle();
    expect(results, [false]);
  });
}

class _Harness extends StatefulWidget {
  const _Harness({required this.onResult, this.initial = const ConsentChoices()});

  final ValueChanged<bool> onResult;
  final ConsentChoices initial;

  @override
  State<_Harness> createState() => _HarnessState();
}

class _HarnessState extends State<_Harness> {
  late ConsentChoices _choices = widget.initial;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        ConsentChecklist(value: _choices, onChanged: (v) => setState(() => _choices = v)),
        TextButton(
          onPressed: () async => widget.onResult(await confirmRegistrationConsents(context, _choices)),
          child: const Text('Hesap oluştur'),
        ),
      ],
    );
  }
}
