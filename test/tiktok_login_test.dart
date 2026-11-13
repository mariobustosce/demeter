import 'dart:convert';

import 'package:demeter/config/app_config.dart';
import 'package:demeter/screens/login_screen.dart';
import 'package:demeter/services/api_client.dart';
import 'package:demeter/services/auth_service.dart';
import 'package:demeter/services/device_name.dart';
import 'package:demeter/services/pkce.dart';
import 'package:demeter/services/token_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  late List<http.Request> requests;
  late List<Uri> opened;

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({'device_name': 'android:abc'});
    DeviceName.resetForTest();
    requests = [];
    opened = [];
  });

  tearDown(() => AuthService.defaultWebAuthenticate = _unused);

  void serverAnswers(int status, Object body) {
    ApiClient.instance = ApiClient(
      httpClient: MockClient((req) async {
        requests.add(req);
        return http.Response(jsonEncode(body), status);
      }),
      baseUrl: 'https://api.test/api',
    );
  }

  /// El navegador falso: anota la URL y responde [result] (o lanza [error]).
  WebAuthenticate browser({String? result, Object? error}) =>
      ({required String url, required String callbackUrlScheme}) async {
        expect(callbackUrlScheme, 'windowsdemeter');
        opened.add(Uri.parse(url));
        if (error != null) throw error;
        return result!;
      };

  const session = {
    'access_token': 'tok-tiktok',
    'token_type': 'Bearer',
    'user': {'id': 9, 'name': 'Astro Fan', 'email': 'tiktok_x@tiktok.invalid', 'celestial_coins': 500},
  };

  group('AuthService.loginWithTikTok', () {
    test('éxito: canjea el código con el verifier y guarda la sesión', () async {
      serverAnswers(200, session);
      final auth = AuthService(
        webAuthenticate: browser(result: 'windowsdemeter://auth/tiktok?code=codigo-1'),
      );

      final response = await auth.loginWithTikTok();

      final url = opened.single;
      expect(url.toString(), startsWith('$kWebBase/auth/tiktok/app?'));
      final challenge = url.queryParameters['challenge']!;

      final sent = jsonDecode(requests.single.body) as Map<String, dynamic>;
      expect(requests.single.url.path, '/api/login/tiktok');
      expect(sent['code'], 'codigo-1');
      expect(sent['device_name'], 'android:abc');
      expect(Pkce.challengeOf(sent['code_verifier'] as String), challenge);

      expect(response.accessToken, 'tok-tiktok');
      expect(await TokenStore().read(), 'tok-tiktok');
    });

    test('si cierra el navegador lanza LoginCancelled y no llama al servidor', () async {
      serverAnswers(200, session);
      final auth = AuthService(
        webAuthenticate: browser(error: PlatformException(code: 'CANCELED')),
      );

      await expectLater(auth.loginWithTikTok(), throwsA(isA<LoginCancelled>()));
      expect(requests, isEmpty);
    });

    test('un error del deep link trae el mensaje del servidor', () async {
      serverAnswers(200, session);
      final auth = AuthService(
        webAuthenticate: browser(
          result: 'windowsdemeter://auth/tiktok?error=cancelado&message=No%20autorizaste%20el%20acceso%20en%20TikTok.',
        ),
      );

      await expectLater(
        auth.loginWithTikTok(),
        throwsA(isA<ApiException>().having((e) => e.message, 'message', 'No autorizaste el acceso en TikTok.')),
      );
      expect(requests, isEmpty);
    });

    test('un 401 del canje trae el message del servidor', () async {
      serverAnswers(401, {'message': 'El inicio de sesión con TikTok venció.'});
      final auth = AuthService(
        webAuthenticate: browser(result: 'windowsdemeter://auth/tiktok?code=viejo'),
      );

      await expectLater(
        auth.loginWithTikTok(),
        throwsA(isA<ApiException>().having((e) => e.message, 'message', 'El inicio de sesión con TikTok venció.')),
      );
      expect(await TokenStore().read(), isNull);
    });
  });

  group('PKCE (RFC 7636)', () {
    test('el vector del apéndice B', () {
      expect(
        Pkce.challengeOf('dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk'),
        'E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM',
      );
    });

    test('verifier y challenge tienen el formato que pide el servidor', () {
      final pkce = Pkce.generate();
      expect(pkce.verifier, matches(RegExp(r'^[A-Za-z0-9_-]{43,128}$')));
      expect(pkce.challenge, matches(RegExp(r'^[A-Za-z0-9_-]{43}$')));
      expect(Pkce.generate().verifier, isNot(pkce.verifier));
    });
  });

  group('Pantalla de login', () {
    Future<void> tapTikTok(WidgetTester tester) async {
      await tester.pumpWidget(MaterialApp(
        home: const LoginScreen(),
        routes: {'/home': (_) => const Text('HOME')},
      ));
      final button = find.text('Continuar con TikTok');
      await tester.ensureVisible(button);
      await tester.tap(button);
      await tester.pumpAndSettle();
    }

    testWidgets('éxito: entra a /home', (tester) async {
      serverAnswers(200, session);
      AuthService.defaultWebAuthenticate =
          browser(result: 'windowsdemeter://auth/tiktok?code=codigo-1');

      await tapTikTok(tester);

      expect(find.text('HOME'), findsOneWidget);
    });

    testWidgets('cancelar no muestra ningún error', (tester) async {
      serverAnswers(200, session);
      AuthService.defaultWebAuthenticate =
          browser(error: PlatformException(code: 'CANCELED'));

      await tapTikTok(tester);

      expect(find.byType(SnackBar), findsNothing);
      expect(find.text('HOME'), findsNothing);
    });

    testWidgets('un error del deep link se muestra', (tester) async {
      serverAnswers(200, session);
      AuthService.defaultWebAuthenticate = browser(
        result: 'windowsdemeter://auth/tiktok?error=sesion_expirada&message=La%20sesi%C3%B3n%20de%20TikTok%20expir%C3%B3.',
      );

      await tapTikTok(tester);

      expect(find.text('La sesión de TikTok expiró.'), findsOneWidget);
    });

    testWidgets('un 401 muestra el message', (tester) async {
      serverAnswers(401, {'message': 'El inicio de sesión con TikTok venció.'});
      AuthService.defaultWebAuthenticate =
          browser(result: 'windowsdemeter://auth/tiktok?code=viejo');

      await tapTikTok(tester);

      expect(find.text('El inicio de sesión con TikTok venció.'), findsOneWidget);
      expect(find.text('HOME'), findsNothing);
    });
  });
}

Future<String> _unused({required String url, required String callbackUrlScheme}) =>
    throw StateError('Ningún test debería abrir el navegador real.');
