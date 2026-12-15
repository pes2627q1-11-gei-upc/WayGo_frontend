import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:waygo/domain/models/review_report.dart';
import 'package:waygo/l10n/app_localizations.dart';
import 'package:waygo/ui/widgets/reviews/review_report_dialog.dart';

Finder reportSheetMaterial() => find.byWidgetPredicate(
  (widget) =>
      widget is Material &&
      widget.borderRadius ==
          const BorderRadius.vertical(top: Radius.circular(24)),
);

void main() {
  testWidgets('el formulario y las acciones se adaptan al teclado', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('es'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: ElevatedButton(
                onPressed: () => showModalBottomSheet<bool>(
                  context: context,
                  isScrollControlled: true,
                  backgroundColor: Colors.transparent,
                  builder: (_) => ReviewReportDialog(
                    reviewId: 1,
                    submit: (_) async => ReviewReportResult.serverError,
                  ),
                ),
                child: const Text('Abrir denuncia'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Abrir denuncia'));
    await tester.pumpAndSettle();

    final initialSheetHeight = tester.getSize(reportSheetMaterial()).height;
    expect(initialSheetHeight, greaterThan(0));
    expect(find.text('Cancelar').hitTestable(), findsOneWidget);

    await tester.tap(find.byType(DropdownButton<ReviewReportReason>));
    await tester.pumpAndSettle();
    await tester.tap(
      find.text('Spam, publicidad o enlaces no relacionados').last,
    );
    await tester.pumpAndSettle();
    final submitButton = find
        .widgetWithText(FilledButton, 'Enviar denuncia')
        .hitTestable();
    expect(submitButton, findsOneWidget);

    await tester.ensureVisible(find.byType(TextFormField));
    await tester.tap(find.byType(TextFormField));
    tester.view.viewInsets = const FakeViewPadding(bottom: 320);
    await tester.pumpAndSettle();

    final keyboardSheetHeight = tester.getSize(reportSheetMaterial()).height;
    expect(keyboardSheetHeight, lessThan(initialSheetHeight));
    expect(find.byType(TextFormField).hitTestable(), findsOneWidget);
    expect(find.text('Cancelar').hitTestable(), findsOneWidget);
    expect(submitButton, findsOneWidget);

    await tester.enterText(
      find.byType(TextFormField),
      List.filled(90, 'Texto largo de prueba. ').join(),
    );
    await tester.pumpAndSettle();
    expect(find.text('Cancelar').hitTestable(), findsOneWidget);
    expect(submitButton, findsOneWidget);

    await tester.drag(find.byType(ListView), const Offset(0, -180));
    await tester.pumpAndSettle();
    expect(find.byType(TextFormField).hitTestable(), findsOneWidget);
    expect(find.text('Cancelar').hitTestable(), findsOneWidget);
    expect(submitButton, findsOneWidget);

    tester.view.viewInsets = FakeViewPadding.zero;
    await tester.pumpAndSettle();
    expect(find.text('Cancelar').hitTestable(), findsOneWidget);

    tester.view.viewInsets = const FakeViewPadding(bottom: 320);
    await tester.pumpAndSettle();
    expect(find.text('Cancelar').hitTestable(), findsOneWidget);

    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(find.byType(ReviewReportDialog), findsNothing);
  });
}
