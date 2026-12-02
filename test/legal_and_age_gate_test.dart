import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:web_anime/widgets/age_gate.dart';
import 'package:web_anime/widgets/legal.dart';

Widget app(Widget child) => MaterialApp(home: Scaffold(body: child));

void main() {
  testWidgets('enlaces legales y créditos', (tester) async {
    await tester.pumpWidget(app(const LegalLinks(lead: 'Al continuar aceptas los términos.')));
    expect(find.text('Privacidad'), findsOneWidget);
    expect(find.text('Términos'), findsOneWidget);

    await tester.tap(find.text('Créditos y licencias'));
    await tester.pumpAndSettle();
    expect(find.textContaining('no está afiliado a AniList'), findsOneWidget);
    expect(find.textContaining('pertenecen a sus estudios'), findsOneWidget);
  });

  testWidgets('el contenido sexual explícito no se muestra a nadie', (tester) async {
    var allowed = false;
    await tester.pumpWidget(app(AgeGate(minAge: null, onAllowed: () => allowed = true)));
    await tester.pumpAndSettle();
    expect(find.text('Contenido no disponible'), findsOneWidget);
    expect(allowed, isFalse);
  });

  testWidgets('anime +18 pide la fecha de nacimiento antes de mostrarse', (tester) async {
    var allowed = false;
    await tester.pumpWidget(app(AgeGate(minAge: 18, onAllowed: () => allowed = true)));
    await tester.pumpAndSettle();
    expect(find.text('Contenido +18'), findsOneWidget);
    expect(find.text('Elegir fecha de nacimiento'), findsOneWidget);
    // Sin fecha elegida, "Confirmar" está desactivado.
    final confirm = tester.widget<ElevatedButton>(find.widgetWithText(ElevatedButton, 'Confirmar'));
    expect(confirm.onPressed, isNull);
    expect(allowed, isFalse);
  });
}
