import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:morci/features/startup/storage_error_app.dart';

void main() {
  testWidgets('si la base no abre, se avisa y no se deja registrar', (tester) async {
    var retries = 0;
    await tester.pumpWidget(StorageErrorApp(
      error: Exception('disco lleno'),
      onRetry: () => retries++,
    ));

    expect(find.text('No se pudieron abrir tus datos'), findsOneWidget);
    expect(find.textContaining('disco lleno'), findsOneWidget,
        reason: 'el detalle del error se ve');
    expect(find.byKey(const ValueKey('save-button')), findsNothing,
        reason: 'sin base de datos no hay pantalla de registro');

    await tester.tap(find.byKey(const ValueKey('retry-button')));
    expect(retries, 1);
  });
}
