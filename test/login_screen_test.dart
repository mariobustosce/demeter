import 'dart:convert';

import 'package:demeter/screens/login_screen.dart';
import 'package:demeter/services/api_client.dart';
import 'package:demeter/services/device_name.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  late List<http.Request> requests;

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({'device_name': 'android:abc'});
    DeviceName.resetForTest();
    requests = [];
    ApiClient.instance = ApiClient(
      httpClient: MockClient((req) async {
        requests.add(req);
        return http.Response(
          jsonEncode({
            'access_token': 'tok-1',
            'user': {'id': 1, 'name': 'A', 'email': 'a@a.test'},
          }),
          200,
        );
      }),
      baseUrl: 'https://api.test/api',
    );
  });

  Future<void> pumpScreen(WidgetTester tester) => tester.pumpWidget(
        MaterialApp(
          home: const LoginScreen(),
          routes: {
            '/home': (_) => const Text('HOME'),
            '/register': (_) => const Text('REGISTRO'),
          },
        ),
      );

  Future<void> tap(WidgetTester tester, String text) async {
    final target = find.text(text);
    await tester.ensureVisible(target);
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  testWidgets('primero Google y TikTok; el correo está oculto', (tester) async {
    await pumpScreen(tester);

    expect(find.text('Continuar con Google'), findsOneWidget);
    expect(find.text('Continuar con TikTok'), findsOneWidget);
    expect(find.text('Otro método'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
  });

  testWidgets('«Otro método» muestra el formulario y entra con correo',
      (tester) async {
    await pumpScreen(tester);

    await tap(tester, 'Otro método');
    expect(find.byType(TextField), findsNWidgets(2));

    await tester.enterText(find.byType(TextField).at(0), 'a@a.test');
    await tester.enterText(find.byType(TextField).at(1), 'clave-larga-1');
    await tap(tester, 'Entrar');

    expect(requests.single.url.path, '/api/login');
    expect(find.text('HOME'), findsOneWidget);
  });

  testWidgets('desde el formulario se llega a crear cuenta', (tester) async {
    await pumpScreen(tester);

    await tap(tester, 'Otro método');
    await tap(tester, 'Crear cuenta');

    expect(find.text('REGISTRO'), findsOneWidget);
  });

  testWidgets('«Otro método» vuelve a ocultar el formulario', (tester) async {
    await pumpScreen(tester);

    await tap(tester, 'Otro método');
    await tap(tester, 'Otro método');

    expect(find.byType(TextField), findsNothing);
  });
}
