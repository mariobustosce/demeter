import 'dart:convert';

import 'package:demeter/screens/create_astral_chart_screen.dart';
import 'package:demeter/services/api_client.dart';
import 'package:demeter/services/astral_chart_service.dart';
import 'package:demeter/services/place_search.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const _json = {'content-type': 'application/json; charset=utf-8'};

void main() {
  late List<http.Request> requests;
  late bool zonaFalla;

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({'sanctum_token': 'tok-1'});
    requests = [];
    zonaFalla = false;
  });

  AstralChartService service() => AstralChartService(
        api: ApiClient(
          baseUrl: 'https://windowsdemeter.com/api',
          httpClient: MockClient((req) async {
            requests.add(req);
            if (req.url.path.endsWith('/user/zona')) {
              if (zonaFalla) return http.Response('{"message":"x"}', 500, headers: _json);
              return http.Response(
                jsonEncode({
                  'success': true,
                  'timezone': 'America/Santiago',
                  'desfase': -14400,
                  'rotulo': 'UTC−04:00',
                  'horario_verano': false,
                }),
                200,
                headers: _json,
              );
            }
            return http.Response(
              jsonEncode({'success': true, 'message': 'Firmamento creado.', 'data': {}}),
              201,
              headers: _json,
            );
          }),
        ),
      );

  // Nominatim al apretar buscar; Photon (autocompletar) sin resultados.
  PlaceSearchService nominatim() => PlaceSearchService(
        httpClient: MockClient((req) async => http.Response(
              jsonEncode(req.url.host == 'photon.komoot.io'
                  ? {'features': []}
                  : [
                      {'name': 'Valparaíso', 'display_name': 'Valparaíso, Chile', 'lat': '-33.0472', 'lon': '-71.6127'},
                    ]),
              200,
              headers: _json,
            )),
      );

  Future<void> frames(WidgetTester tester) async {
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  // Monta el alta sobre otra ruta para que el `pop` tras guardar tenga adónde volver.
  Future<void> abrir(WidgetTester tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => CreateAstralChartScreen(service: service(), placeSearch: nominatim()),
              ),
            ),
            child: const Text('abrir'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();
  }

  Future<void> tocar(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.tap(finder);
    await frames(tester);
  }

  /// La fecha y la hora que proponen los selectores: hace 20 años, a las 12:00.
  String fechaPropuesta() {
    final now = DateTime.now();
    final d = DateTime(now.year - 20, now.month, now.day);
    String two(int n) => n.toString().padLeft(2, '0');
    return '${d.year}-${two(d.month)}-${two(d.day)}';
  }

  Future<void> elegirMomento(WidgetTester tester) async {
    await tocar(tester, find.byKey(const ValueKey('firmamento-momento')));
    await tester.tap(find.text('OK')); // la fecha propuesta
    await frames(tester);
    await tester.tap(find.text('OK')); // las 12:00
    await frames(tester);
  }

  Future<void> rellenar(WidgetTester tester) async {
    await tester.enterText(find.widgetWithText(TextField, 'Ej.: Mi carta natal'), 'Mía');
    await tocar(tester, find.text('Coordenadas'));
    await tester.enterText(find.widgetWithText(TextField, 'Latitud'), '-33.4489');
    await tester.enterText(find.widgetWithText(TextField, 'Longitud'), '-70.6693');
    await tocar(tester, find.text('Usar estas coordenadas'));
    await elegirMomento(tester);
  }

  Future<void> guardar(WidgetTester tester) async {
    await tocar(tester, find.text('Crear firmamento'));
  }

  Map<String, dynamic> altaEnviada() {
    final alta = requests.lastWhere((r) => r.method == 'POST');
    expect(alta.url.path, '/api/user/charts');
    return jsonDecode(alta.body) as Map<String, dynamic>;
  }

  testWidgets('muestra la zona del lugar y el alta sin tocarla va sin timezone', (tester) async {
    await abrir(tester);
    await rellenar(tester);

    // Mismo redondeo que «Explorar otro lugar»: dos decimales.
    expect(find.text('-33.45 · -70.67'), findsOneWidget);
    final zona = requests.lastWhere((r) => r.url.path.endsWith('/user/zona'));
    expect(zona.url.queryParameters, {
      'lat': '-33.4500',
      'lon': '-70.6700',
      'fecha': fechaPropuesta(),
      'hora': '12:00',
    });
    expect(find.text('America/Santiago · ese día regía UTC−04:00'), findsOneWidget);

    await guardar(tester);
    final body = altaEnviada();
    expect(body.containsKey('timezone'), isFalse);
    expect(body['birth_lat'], -33.45);
    expect(body['birth_date'], fechaPropuesta());
    expect(body['birth_time'], '12:00');
    expect(find.text('Firmamento creado.'), findsOneWidget);
  });

  testWidgets('el lugar se busca por nombre, como en «Explorar»', (tester) async {
    await abrir(tester);

    await tester.enterText(
        find.widgetWithText(TextField, 'Ciudad donde naciste, ej.: Valparaíso'), 'Valparaíso');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await frames(tester);
    await tocar(tester, find.text('Valparaíso, Chile'));

    expect(find.text('-33.05 · -71.61'), findsOneWidget);
    final zona = requests.lastWhere((r) => r.url.path.endsWith('/user/zona'));
    expect(zona.url.queryParameters['lat'], '-33.0500');
    expect(find.text('America/Santiago · hoy rige UTC−04:00'), findsOneWidget);
  });

  testWidgets('sin lugar o sin fecha no envía el alta', (tester) async {
    await abrir(tester);
    await tester.enterText(find.widgetWithText(TextField, 'Ej.: Mi carta natal'), 'Mía');

    await guardar(tester);

    expect(requests.where((r) => r.method == 'POST'), isEmpty);
    expect(find.text('Completa el nombre, el lugar y la fecha y hora de nacimiento.'), findsOneWidget);
  });

  testWidgets('un cambio manual manda el nombre IANA elegido', (tester) async {
    await abrir(tester);
    await rellenar(tester);

    await tocar(tester, find.text('Cambiar zona'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Buscar, p. ej. Madrid'), 'madrid');
    await tester.pump();
    await tester.tap(find.text('Europe/Madrid'));
    await tester.pumpAndSettle();

    expect(find.text('Europe/Madrid · elegida a mano'), findsOneWidget);

    await guardar(tester);
    expect(altaEnviada()['timezone'], 'Europe/Madrid');
  });

  testWidgets('volver a la zona del lugar deja el alta sin timezone', (tester) async {
    await abrir(tester);
    await rellenar(tester);

    await tocar(tester, find.text('Cambiar zona'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('UTC'));
    await tester.pumpAndSettle();
    await tocar(tester, find.text('Usar la del lugar'));

    await guardar(tester);
    expect(altaEnviada().containsKey('timezone'), isFalse);
  });

  testWidgets('si la zona falla no bloquea: guarda sin timezone', (tester) async {
    zonaFalla = true;
    await abrir(tester);
    await rellenar(tester);

    expect(find.text('No se pudo consultar la zona. Se usará la del lugar al guardar.'),
        findsOneWidget);

    await guardar(tester);
    expect(altaEnviada().containsKey('timezone'), isFalse);
  });
}
