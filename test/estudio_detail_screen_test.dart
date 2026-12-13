import 'dart:convert';

import 'package:demeter/models/estudio_detalle.dart';
import 'package:demeter/models/observatorio.dart';
import 'package:demeter/screens/estudio_detail_screen.dart';
import 'package:demeter/services/api_client.dart';
import 'package:demeter/services/coin_balance.dart';
import 'package:demeter/services/observatorio_service.dart';
import 'package:demeter/widgets/observatorio/anomalia_diaria.dart';
import 'package:demeter/widgets/observatorio/carrera_lluvia.dart';
import 'package:demeter/widgets/observatorio/climograma.dart';
import 'package:demeter/widgets/observatorio/esta_noche.dart';
import 'package:demeter/widgets/observatorio/fase_luna.dart';
import 'package:demeter/widgets/observatorio/luz_y_sol.dart';
import 'package:demeter/widgets/observatorio/meteograma.dart';
import 'package:demeter/widgets/observatorio/noches_observar.dart';
import 'package:demeter/widgets/observatorio/rango_diario.dart';
import 'package:demeter/widgets/observatorio/rosa_vientos.dart';
import 'package:demeter/widgets/observatorio/serie_turnos.dart';
import 'package:demeter/widgets/observatorio/uv_diario.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const _json = {'content-type': 'application/json; charset=utf-8'};

Map<String, dynamic> _cabecera({bool activo = true}) => {
      'success': true,
      'estudio': {
        'id': 7,
        'titulo': 'Cerro',
        'activo': activo,
        'desde': '2026-10-01',
        'expira': '2027-10-01T12:00:00+00:00',
        'renovable': false,
        'capturas': 120,
        'lat': -33.45,
        'lon': -70.67,
        'primera_captura': '2026-10-01',
        'ultima_captura': '2026-11-03',
      },
    };

Map<String, dynamic> _dia(String fecha, {double? tmax, double? tmin, List<double>? normal, double? anomalia, double? lluvia}) =>
    {
      'fecha': fecha,
      'n': tmax == null ? 0 : 4,
      'tmax': tmax,
      'tmin': tmin,
      'lluvia': lluvia,
      'lluvia_aprox': false,
      'pr': 1012.0,
      'normal': normal,
      'anomalia': anomalia,
    };

Map<String, dynamic> _resumen({bool conNormal = true}) => {
      'success': true,
      'dias_ventana': 14,
      'hay_clima': true,
      'cobertura': {'n': 50, 'total': 56, 'pct': 89},
      'normal': conNormal ? {'desde': 1991, 'hasta': 2020} : null,
      'kpis': {
        'max': {'v': 24.5, 'fecha': 'lun 2 nov · tarde'},
        'min': {'v': 6.0, 'fecha': 'jue 29 oct · noche'},
        'lluvia': {'mm': 3.2, 'dias': 2, 'aprox': true},
        'presion': {'delta': -2.1, 'dir': 'baja', 'hpa': 1012},
      },
      'resumen': 'Últimos 14 días: más cálido que lo normal para la época (+1,8 °C), sin lluvia.',
      'dias': [
        _dia('2026-11-01', tmax: 22, tmin: 8, normal: conNormal ? [7, 20] : null, anomalia: conNormal ? 1.5 : null),
        _dia('2026-11-02'),
        _dia('2026-11-03', tmax: 24.5, tmin: 9, normal: conNormal ? [7, 20.5] : null, anomalia: conNormal ? 3 : null, lluvia: 1.2),
      ],
    };

/// Un día como lo manda el servidor con registro diario y normal 1991–2020.
Map<String, dynamic> _diaNuevo(String fecha, double tmax, String hmax, double tmin, double anomalia,
        {String clase = 'normal', String extMax = 'normal', double lluvia = 0, double? uv, double? rafaga, double? solHoras}) =>
    {
      'uv': uv,
      'rafaga': rafaga,
      'sol_horas': solHoras,
      'fecha': fecha,
      'n': 4,
      'extremos': 'dia',
      'tmax': tmax,
      'tmax_hora': hmax,
      'tmin': tmin,
      'tmin_hora': '06:00',
      'lluvia': lluvia,
      'lluvia_aprox': false,
      'lluvia_incompleta': false,
      'lluvia_normal': 1.0,
      'lluvia_prob': 0.3,
      'pr': 1012.0,
      'normal': [20.0, 7.0],
      'normal_p': {'x10': 17.0, 'x90': 23.5, 'n10': 4.0, 'n90': 10.0},
      'anomalia': anomalia,
      'clase': clase,
      'extremo_max': extMax,
      'extremo_min': 'normal',
    };

Map<String, dynamic> _resumenNuevo() => {
      ..._resumen(),
      'kpis': {
        'max': {'v': 24.5, 'fecha': '3 nov 15:00'},
        'min': {'v': 6.0, 'fecha': '2 nov 06:00'},
        'lluvia': {'mm': 4.8, 'dias': 1, 'aprox': false, 'incompleta': false, 'normal': 3.0, 'pct': 160},
        'presion': {'delta': -9.0, 'dir': 'baja', 'hpa': 1004},
      },
      'umbral_lluvia': 1.0,
      'dias': [
        _diaNuevo('2026-11-01', 22, '14:00', 8, 1.5, uv: 2.4, rafaga: 30, solHoras: 10),
        _diaNuevo('2026-11-02', 20, '15:00', 6, -0.5, lluvia: 4.0, uv: 5.6, rafaga: 58, solHoras: 3),
        _diaNuevo('2026-11-03', 24.5, '15:00', 9, 3.0, clase: 'calido', extMax: 'alto', lluvia: 0.8, uv: 9.2, rafaga: 40),
      ],
      'rosa': {
        'total': 12,
        'calma': 1,
        'sectores': [
          for (final (k, r) in ['N', 'NE', 'E', 'SE', 'S', 'SO', 'O', 'NO'].indexed)
            {
              'rumbo': r,
              'grados': k * 45,
              'debil': r == 'S' ? 5 : (r == 'SO' ? 3 : 0),
              'moderado': r == 'S' ? 2 : 0,
              'fuerte': r == 'SO' ? 1 : 0,
              'temporal': 0,
            },
        ],
      },
      // Una borrasca: la presión cae 10 hPa en 24 h y vuelve a subir; el
      // último turno todavía no llega.
      'turnos': [
        for (final (i, (pr, td)) in [
          (1015, 8), (1016, 9), (1015, 10), (1014, 9),
          (1012, 12), (1010, 14), (1006, 16), (1004, 15),
          (1005, 19), (1008, 18), (1010, 17), (null, null),
        ].indexed)
          _turnoNuevo(i, pr?.toDouble(), td?.toDouble()),
      ],
      'cielo': {
        'sol': [
          {'fecha': '2026-11-01', 'sal': '06:50', 'pue': '20:30', 'mediodia': '13:40', 'horas_luz': 13.667, 'altura': 71.5},
          {'fecha': '2026-11-02', 'sal': '06:49', 'pue': '20:31', 'mediodia': '13:40', 'horas_luz': 13.7, 'altura': 71.8},
          {'fecha': '2026-11-03', 'sal': '06:48', 'pue': '20:32', 'mediodia': '13:40', 'horas_luz': 13.733, 'altura': 72.1},
        ],
        'noches': [
          {'fecha': '2026-11-01', 'desde': '21:55', 'hasta': '05:20', 'oscuridad': 7.42, 'luna_ilum': 0.1,
            'luna_horas': 0.0, 'luz_luna': 0.0, 'nubes': 10, 'calidad': 'buena'},
          {'fecha': '2026-11-02', 'desde': '21:56', 'hasta': '05:19', 'oscuridad': 7.38, 'luna_ilum': 0.18,
            'luna_horas': 1.5, 'luz_luna': 0.04, 'nubes': 90, 'calidad': 'mala'},
        ],
        'esta_noche': {
          'hora': '21:10',
          'ahora': false,
          'alba': '05:40',
          'luna': {'fase': 'Creciente', 'ilum': 22, 'creciente': true, 'arriba': true, 'altura': 30, 'rumbo': 'O',
            'se_pone': '23:50', 'sale': null},
          'planetas': [
            {'clave': 'saturn', 'visible': true, 'altura': 53, 'rumbo': 'NO', 'se_pone': '02:45', 'sale': null},
            {'clave': 'jupiter', 'visible': false, 'altura': null, 'rumbo': null, 'se_pone': null, 'sale': '00:49'},
          ],
        },
      },
    };

Map<String, dynamic> _mes(String mes, int dias, int conDato,
        {double? tmax, double? tmin, List<double>? normal, double? anomalia, double? lluvia, double? lluviaNormal,
        int diasLluvia = 0, int calidos = 0}) =>
    {
      'mes': mes,
      'etiqueta': mes,
      'dias': dias,
      'dias_con_dato': conDato,
      'tmax': tmax,
      'tmin': tmin,
      'normal': normal,
      'anomalia': anomalia,
      'lluvia': lluvia,
      'dias_lluvia': diasLluvia,
      'lluvia_normal': lluviaNormal,
      'calidos': calidos,
      'frescos': 0,
    };

/// El año: un día vacío de antes del estudio, los meses y sin lo de cada foto ni cada noche.
Map<String, dynamic> _resumenAnual() {
  final base = _resumenNuevo();
  return {
    ...base,
    'dias_ventana': 365,
    'turnos': null,
    'dias': [
      {'fecha': '2026-10-31', 'n': 0, 'tmax': null, 'tmin': null, 'lluvia': null},
      ...base['dias'] as List,
    ],
    'meses': [
      _mes('2026-08', 2, 0, normal: [18, 5]),
      _mes('2026-09', 30, 30, tmax: 19.5, tmin: 6.1, normal: [18, 5], anomalia: 1.3, lluvia: 40, lluviaNormal: 50,
          diasLluvia: 5, calidos: 2),
      _mes('2026-10', 31, 31, tmax: 21, tmin: 7.4, normal: [21.2, 7.1], anomalia: 0.1, lluvia: 20, lluviaNormal: 30,
          diasLluvia: 3),
      _mes('2026-11', 3, 3, tmax: 22.2, tmin: 7.7, normal: [20, 7], anomalia: 1.3, lluvia: 4.8, lluviaNormal: 3,
          diasLluvia: 1, calidos: 1),
    ],
    'cielo': {...base['cielo'] as Map, 'noches': null},
  };
}

const _nombresTurno = ['noche', 'manana', 'dia', 'tarde'];
const _horasTurno = ['01:00', '07:00', '13:00', '19:00'];

Map<String, dynamic> _turnoNuevo(int i, double? pr, double? td) => {
      'fecha': '2026-11-0${i ~/ 4 + 1}',
      'turno': _nombresTurno[i % 4],
      'hora': _horasTurno[i % 4],
      'futuro': pr == null,
      't': pr == null ? null : 15.0,
      'h': pr == null ? null : 60.0,
      'vv': pr == null ? null : 10.0,
      'vd': pr == null ? null : 180.0,
      'vr': null,
      'pr': pr,
      'td': td,
    };

Map<String, dynamic> _captura(String fecha, String turno, String hora, {Map<String, dynamic>? clima, bool pluton = false}) => {
      'fecha_local': fecha,
      'turno': turno,
      'capturado_utc': '${fecha}T10:03:00+00:00',
      'hora_local': hora,
      'estacion': 'primavera',
      'punto_rocio': 5.2,
      'clima': clima,
      'astro': {
        'tz': 'America/Santiago',
        'off': -10800,
        'cuerpos': {
          'sun': {'lon': 220.5, 'sg': 7, 'az': 80, 'alt': 25.4, 'sh': 1, 'r': 0, 'v': 1},
          'moon': {'lon': 100, 'sg': 3, 'az': 200, 'alt': -10, 'sh': 0, 'r': 0, 'v': 13},
          'mercury': {'lon': 230, 'sg': 7, 'az': 85, 'alt': 30, 'sh': 1, 'r': 1, 'v': -0.5},
          if (pluton) 'pluto': {'lon': 301, 'sg': 10, 'az': 100, 'alt': 40, 'sh': 1, 'r': 0, 'v': 0.01},
        },
      },
    };

void main() {
  late List<http.Request> pedidos;
  late bool conNormal;
  late bool servidorNuevo;
  late bool activo;
  late int estadoExportar;
  late List<(int, String)> compartidos;

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({'sanctum_token': 'tok-1'});
    coinBalance.value = 500;
    pedidos = [];
    conNormal = true;
    servidorNuevo = false;
    activo = true;
    estadoExportar = 200;
    compartidos = [];
  });

  ObservatorioService service() => ObservatorioService(
        api: ApiClient(
          baseUrl: 'https://windowsdemeter.com/api',
          httpClient: MockClient((req) async {
            pedidos.add(req);
            final p = req.url.path;
            Object body;
            if (p.contains('/exportar/')) {
              if (estadoExportar != 200) {
                return http.Response(
                  jsonEncode({'success': false, 'message': 'Te falta Polvo Estelar: la descarga cuesta 25 ✨ y tienes 3.'}),
                  estadoExportar,
                  headers: _json,
                );
              }
              return http.Response('fecha,turno\n2026-11-03,tarde\n', 200, headers: {
                'content-type': 'text/csv; charset=UTF-8',
                'content-disposition': 'attachment; filename=windowsdemeter-estudio-7-2026-11-04.csv',
              });
            }
            if (p == '/api/me') {
              return http.Response(jsonEncode({'id': 1, 'celestial_coins': 475}), 200, headers: _json);
            }
            if (p.endsWith('/resumen')) {
              final dias = req.url.queryParameters['dias'];
              body = servidorNuevo
                  ? (dias == '365' ? _resumenAnual() : _resumenNuevo())
                  : _resumen(conNormal: conNormal);
            } else if (p.endsWith('/capturas')) {
              final pagina = req.url.queryParameters['page'] ?? '1';
              body = {
                'success': true,
                'capturas': pagina == '1'
                    ? [
                        _captura('2026-11-03', 'tarde', '19:02',
                            clima: {'t': 18.5, 'h': 55, 'vv': 12, 'pp': 0, 'pr': 1012, 'wmo': 1, 'dia': 1, 'uv': 7, 'st': 17.9, 'vr': 30, 'p6': 0.4},
                            pluton: true),
                        _captura('2026-11-03', 'dia', '13:01',
                            clima: {'t': 24.5, 'h': 40, 'vv': 20, 'pp': 0, 'pr': 1013, 'wmo': 0, 'dia': 1, 'uv': 7}),
                        _captura('2026-11-03', 'manana', '07:03'),
                        _captura('2026-11-03', 'noche', '01:00',
                            clima: {'t': 9, 'h': 80, 'vv': 3, 'pp': 0.2, 'pr': 1014, 'wmo': 3, 'dia': 0, 'uv': 7}),
                      ]
                    : [
                        _captura('2026-11-02', 'tarde', '19:00',
                            clima: {'t': 16, 'h': 50, 'vv': 8, 'pp': 0, 'pr': 1011, 'wmo': 2, 'dia': 1}),
                      ],
                'paginacion': {'pagina': int.parse(pagina), 'por_pagina': 50, 'total': 5, 'ultima_pagina': 2},
              };
            } else {
              body = _cabecera(activo: activo);
            }
            return http.Response(jsonEncode(body), 200, headers: _json);
          }),
        ),
      );

  Future<void> frames(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> abrir(WidgetTester tester) async {
    tester.view.physicalSize = const Size(420, 9000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      home: EstudioDetailScreen(
        estudio: const Estudio(id: 7, titulo: 'Cerro'),
        precioDescarga: 25,
        service: service(),
        compartir: (d, nombre) async => compartidos.add((d.bytes.length, nombre)),
      ),
    ));
    await frames(tester);
  }

  testWidgets('cabecera, resumen y KPI', (tester) async {
    await abrir(tester);

    expect(pedidos.map((r) => r.url.path).toSet(),
        {'/api/estudios/7', '/api/estudios/7/resumen', '/api/estudios/7/capturas'});
    expect(find.text('Cerro'), findsOneWidget);
    expect(find.textContaining('01/10/2026 – 03/11/2026'), findsOneWidget);
    expect(find.textContaining('120 capturas'), findsOneWidget);
    expect(find.textContaining('renueva para reanudar'), findsNothing);

    expect(find.text('Últimos 14 días: más cálido que lo normal para la época (+1,8 °C), sin lluvia.'), findsOneWidget);
    expect(find.text('24,5 °C'), findsOneWidget); // el KPI; el turno de día va cerrado
    expect(find.text('lun 2 nov · tarde'), findsOneWidget);
    expect(find.text('aprox. 3,2 mm'), findsOneWidget);
    expect(find.text('2 días de lluvia'), findsOneWidget);
    expect(find.text('↓ bajando'), findsOneWidget);
    expect(find.text('-2,1 hPa en 24 h · ahora 1012\nBajando un poco.'), findsOneWidget);
    expect(find.text('50 de 56 turnos con clima (89 %)'), findsOneWidget);
    expect(find.text('La normal del lugar aún se está calculando.'), findsNothing);
    expect(find.textContaining('no de una estación · normal 1991–2020'), findsOneWidget);

    // Servidor anterior: con 2 anomalías no se juzga el período, pero sí cada día.
    expect(find.text('Pocos días para comparar'), findsOneWidget);
    expect(find.text('¿Más cálido o más fresco que lo normal?'), findsOneWidget);
    expect(find.text('Más de 1 °C sobre lo normal'), findsOneWidget);
    // Sin lluvia normal: la carrera va sola.
    expect(find.textContaining('La lluvia normal del lugar aún no está'), findsOneWidget);
    // Sin rosa, turnos ni UV por día: esas secciones no aparecen.
    expect(find.text('¿De dónde vino el viento?'), findsNothing);
    expect(find.text('Presión'), findsNothing);
    expect(find.text('¿Qué tan húmedo se sintió?'), findsNothing);
    expect(find.text('Radiación UV'), findsNothing);
    expect(find.text('El Sol'), findsNothing);
    expect(find.text('Noches para observar'), findsNothing);
    expect(find.text('Esta noche'), findsNothing);
  });

  testWidgets('con el servidor nuevo: el Sol, las noches y lo que se ve esta noche', (tester) async {
    servidorNuevo = true;
    await abrir(tester);

    expect(find.text('El Sol'), findsOneWidget);
    expect(
      find.text('Hoy sale a las 06:48 y se pone a las 20:32: 13 h 44 min de luz. Los días se alargan unos 2 min por '
          'día. Al mediodía (13:40) el Sol sube a 72° sobre el horizonte: cuanto más alto, más fuerte llega su '
          'radiación UV.'),
      findsOneWidget,
    );
    expect(find.text('Hubo sol directo el 48 % de las horas de luz: nubes y claros.'), findsOneWidget);

    expect(find.text('Noches para observar'), findsOneWidget);
    expect(find.text('1 noche buena para mirar el cielo de 2; la mejor, la del 1 al 2 nov.'), findsOneWidget);
    final noches = tester.getRect(find.byType(NochesObservar).first);
    await tester.tapAt(Offset(noches.left + noches.width / 4, noches.top + 40));
    await tester.pump();
    expect(
      find.text('Noche del 1 al 2 nov · noche cerrada de 21:55 a 05:20 (7,4 h).\n'
          'Luna al 10 %, bajo el horizonte · nubes 10 % a la 01 h\n'
          'Buena para mirar el cielo: despejada y oscura.'),
      findsOneWidget,
    );

    expect(find.text('Esta noche'), findsOneWidget);
    expect(find.text('Al anochecer (21:10), si el cielo está despejado:'), findsOneWidget);
    expect(find.textContaining('Luna creciente, iluminada 22 %\nal O, a media altura (30°) · se pone a las 23:50',
        findRichText: true), findsOneWidget);
    expect(find.textContaining('Saturno\nal NO, alto (53°) · se pone a las 02:45', findRichText: true), findsOneWidget);
    expect(find.text('Más tarde, antes del alba (05:40):'), findsOneWidget);
    expect(find.textContaining('Júpiter\nsale a las 00:49', findRichText: true), findsOneWidget);
    expect(find.text('El signo de cada astro y sus retrogradaciones se leen en el Firmamento.'), findsOneWidget);
  });

  testWidgets('el selector pide el año: el climograma reemplaza a lo de cada día', (tester) async {
    servidorNuevo = true;
    await abrir(tester);
    expect(find.text('Últimos 14 días'), findsOneWidget);
    expect(pedidos.where((r) => r.url.path.endsWith('/resumen')).single.url.queryParameters, isEmpty);

    await tester.tap(find.widgetWithText(ChoiceChip, '1 año'));
    await frames(tester);

    expect(pedidos.last.url.queryParameters['dias'], '365');
    expect(find.text('Último año'), findsOneWidget);
    expect(find.text('Mes a mes'), findsOneWidget);
    expect(
      find.text('De los 3 meses, 2 más cálidos de lo normal (más de 1 °C). El que más se apartó: sep 2026, +1,3 °C. '
          'Llovió 65 mm, el 78 % de lo normal (83 mm).'),
      findsOneWidget,
    );
    // Lo de cada día, cada foto y cada noche no va; la lluvia, el viento, el Sol y esta noche, sí.
    expect(find.text('¿Más cálido o más fresco que lo normal?'), findsNothing);
    expect(find.text('Temperatura de cada día'), findsNothing);
    expect(find.text('Radiación UV'), findsNothing);
    expect(find.text('Presión'), findsNothing);
    expect(find.text('Noches para observar'), findsNothing);
    expect(find.text('Lluvia acumulada'), findsOneWidget);
    expect(find.text('El Sol'), findsOneWidget);
    expect(find.text('Esta noche'), findsOneWidget);

    // Tocar noviembre lo cuenta, con el aviso de mes a medias.
    final g = tester.getRect(find.byType(Climograma).first);
    await tester.tapAt(Offset(g.left + 34 + (g.width - 34) / 3 * 2.5, g.top + 60));
    await tester.pump();
    expect(find.textContaining('nov 2026 · máx. media 22,2 °C · mín. media 7,7 °C (normal 20,0 y 7,0) · +1,3 °C'),
        findsOneWidget);
    expect(find.textContaining('Mes a medias: 3 de 30 días con temperatura.'), findsOneWidget);
  });

  testWidgets('con el servidor anterior, otra ventana vuelve a 14 días y lo avisa', (tester) async {
    await abrir(tester);
    await tester.tap(find.widgetWithText(ChoiceChip, '3 meses'));
    await frames(tester);

    expect(pedidos.last.url.queryParameters['dias'], '90');
    expect(find.text('Ver 3 meses llega con la próxima actualización del servidor.'), findsOneWidget);
    expect(tester.widget<ChoiceChip>(find.widgetWithText(ChoiceChip, '14 días')).selected, isTrue);
    expect(find.text('Últimos 14 días'), findsOneWidget);
  });

  test('ventanas largas: sin los días de antes del estudio y con el eje por meses', () {
    final r = ResumenEstudio.fromJson(_resumenAnual());
    expect(r.porMeses, isTrue);
    expect(r.dias, hasLength(4));
    expect(r.diasDelEstudio.first.fecha, '2026-11-01');
    expect(r.mesesDelEstudio.map((m) => m.mes), ['2026-09', '2026-10', '2026-11']);
    expect(r.mesesDelEstudio.last.incompleto, isTrue);
    expect(r.mesesDelEstudio[1].incompleto, isFalse);

    // 40 días desde el 25 de octubre: «oct» no cabe antes de «nov» y se omite.
    final fechas = [
      for (var i = 0; i < 40; i++) DateTime(2026, 10, 25 + i).toIso8601String().substring(0, 10),
    ];
    final e = etiquetasDias(fechas);
    expect(e.first, isNull);
    expect(e[7], 'nov');
    expect(e[37], 'dic');
    expect(e.whereType<String>(), ['nov', 'dic']);
    expect(etiquetasDias(['2026-11-01', '2026-11-02']), ['01', '02']);

    expect(lecturaMeses([const MesEstudio(mes: '2026-11', diasConDato: 30, anomalia: 0.4)]),
        'El mes estuvo cerca de lo normal (+0,4 °C).');
  });

  test('el Sol y las noches en palabras: solsticio, polos, meses y fases', () {
    expect(duracion(13.733), '13 h 44 min');
    expect(duracion(11.999), '12 h');
    expect(rangoNoche('2026-11-30'), 'del 30 nov al 1 dic');

    const quieto = [
      SolDia(fecha: '2026-12-20', sal: '06:29', pue: '20:51', horasLuz: 14.37),
      SolDia(fecha: '2026-12-21', sal: '06:29', pue: '20:51', horasLuz: 14.371),
    ];
    expect(lecturaSol(quieto), contains('casi no cambia: estamos cerca de un solsticio'));
    expect(lecturaSol(const [SolDia(fecha: '2026-06-21', horasLuz: 24, altura: 35)]), startsWith('Sol de medianoche'));
    expect(lecturaSol(const [SolDia(fecha: '2026-12-21', horasLuz: 0, altura: -1.6)]), 'Noche polar: hoy el Sol no sale.');
    expect(lecturaInsolacion(quieto, const []), isNull);

    // La Luna crece si la noche siguiente está más iluminada.
    const lunas = [NocheEstudio(fecha: 'a', lunaIlum: 0.9), NocheEstudio(fecha: 'b', lunaIlum: 0.8)];
    expect(lunaCreciente(lunas, 0), isFalse);
    expect(lunaCreciente(lunas, 1), isFalse);
    expect(detalleNoche(const NocheEstudio(fecha: '2026-06-21')), contains('no hubo noche cerrada'));
    expect(lecturaNoches(const [NocheEstudio(fecha: '2026-11-01', oscuridad: 8, lunaIlum: 0.5)]),
        startsWith('Todavía no hay nubes medidas'));

    expect(alturaEnPalabras(8), 'bajo, cerca del horizonte');
    expect(alturaEnPalabras(80), 'casi sobre tu cabeza');
    expect(nombreFase('Luna llena'), 'Luna llena');
    expect(nombreFase('Cuarto menguante'), 'Luna cuarto menguante');
  });

  testWidgets('la Luna se ilumina del lado que corresponde al hemisferio', (tester) async {
    Future<RenderObject> pintar(bool sur) async {
      await tester.pumpWidget(Center(child: FaseLuna(ilum: 0.3, creciente: true, sur: sur, radio: 20)));
      return tester.renderObject(find.descendant(of: find.byType(FaseLuna), matching: find.byType(CustomPaint)));
    }

    // Una creciente al 30 % (disco de 40 px, centro en 20,20): la luz va a la
    // derecha en el norte y a la izquierda en el sur.
    const derecha = Offset(36, 20), izquierda = Offset(4, 20);
    expect(await pintar(false), paints..circle()..path(includes: [derecha], excludes: [izquierda]));
    expect(await pintar(true), paints..circle()..path(includes: [izquierda], excludes: [derecha]));
  });

  testWidgets('con el servidor nuevo: viento, presión, humedad y UV con palabras', (tester) async {
    servidorNuevo = true;
    await abrir(tester);

    expect(find.text('¿De dónde vino el viento?'), findsOneWidget);
    expect(
      find.text('Vino sobre todo del S y del SO (92 % de las fotos). Sopló fuerte (39 km/h o más) en 1 foto. '
          'En calma el 8 % de las fotos. Ráfaga más fuerte: 58 km/h (2 nov).'),
      findsOneWidget,
    );
    expect(find.text('Fuerte · 39 a 61 km/h'), findsOneWidget);
    expect(find.textContaining('el anillo de afuera marca el 60 % y el del medio, el 30 %'), findsOneWidget);

    expect(find.text('Presión'), findsOneWidget);
    expect(
      find.text('Anduvo entre 1004 y 1016 hPa. La mayor caída en 24 h: −10 hPa (2 nov). '
          'Bajó mucho: suele anunciar mal tiempo.'),
      findsOneWidget,
    );

    expect(find.text('¿Qué tan húmedo se sintió?'), findsOneWidget);
    expect(
      find.text('El aire se sintió seco o agradable el 45 %; algo pegajoso el 36 %; bochornoso el 18 % '
          '(punto de rocío entre 8 y 19 °C).'),
      findsOneWidget,
    );

    expect(find.text('Radiación UV'), findsOneWidget);
    expect(
      find.text('El más alto: 9, muy alto (3 nov): protección extra; evitar salir al mediodía. '
          '2 de 3 días llegaron a 3 o más, cuando la OMS aconseja protegerse al mediodía.'),
      findsOneWidget,
    );
    expect(find.text('Muy alto · 8 a 10'), findsOneWidget);

    // Tocar el pétalo del S (abajo del centro) lo cuenta.
    final rosa = tester.getRect(find.byType(RosaDeVientos).first);
    await tester.tapAt(Offset(rosa.center.dx, rosa.top + RosaVientosPainter.alto / 2 + 60));
    await tester.pump();
    expect(find.text('Del S: 7 fotos (58 %) · 5 débil, 2 moderado.'), findsOneWidget);
  });

  testWidgets('con el servidor nuevo: el meteograma lee cada foto al tocarla', (tester) async {
    servidorNuevo = true;
    await abrir(tester);

    expect(find.text('Meteograma'), findsOneWidget);
    expect(find.text('Ráfagas (línea cortada)'), findsOneWidget);
    expect(find.text('Toca o desliza para leer cada foto.'), findsOneWidget);

    // 12 fotos: la sexta es la mañana del 2 nov.
    final m = tester.getRect(find.byType(Meteograma));
    final paso = (m.width - 46) / 12;
    await tester.tapAt(Offset(m.left + 38 + paso * 5.5, m.top + 120));
    await tester.pump();
    expect(find.textContaining('2 nov · Mañana (07:00)\nLluvia del día:'), findsOneWidget);
    expect(
      find.textContaining('Viento 10 km/h del S\nPunto de rocío 14,0 °C · humedad 60 %\nPresión 1010,0 hPa'),
      findsOneWidget,
    );

    // La última foto todavía no llega.
    await tester.tapAt(Offset(m.left + 38 + paso * 11.5, m.top + 120));
    await tester.pump();
    expect(find.textContaining('3 nov · Tarde (19:00)'), findsOneWidget);
    expect(find.textContaining('Esta foto todavía no llega.'), findsOneWidget);
  });

  test('el meteograma: la foto bajo el dedo y el rumbo del viento', () {
    expect(MeteogramaPainter.indiceEn(0, 446, 12), 0);
    expect(MeteogramaPainter.indiceEn(38 + 35 * 5.5, 446, 12), 5);
    expect(MeteogramaPainter.indiceEn(1000, 446, 12), 11);
    expect(MeteogramaPainter.indiceEn(100, 446, 0), isNull);
    expect(rumboDe(0), 'N');
    expect(rumboDe(200), 'SSO');
    expect(rumboDe(-90), 'O');
    expect(rumboDe(350), 'N');
  });

  test('la rosa: el rumbo bajo el dedo, el tope de la escala y el viento sin rumbo que mande', () {
    const tam = Size(400, RosaVientosPainter.alto);
    const c = Offset(200, RosaVientosPainter.alto / 2);
    expect(RosaVientosPainter.sectorEn(c + const Offset(0, -50), tam, 8), 0); // N
    expect(RosaVientosPainter.sectorEn(c + const Offset(50, 0), tam, 8), 2); // E
    expect(RosaVientosPainter.sectorEn(c + const Offset(0, 50), tam, 8), 4); // S
    expect(RosaVientosPainter.sectorEn(c + const Offset(-35, -35), tam, 8), 7); // NO
    expect(RosaVientosPainter.sectorEn(c + const Offset(0, -200), tam, 8), isNull); // fuera

    final repartido = RosaViento(total: 8, sectores: [
      for (final (k, r) in ['N', 'NE', 'E', 'SE', 'S', 'SO', 'O', 'NO'].indexed)
        SectorViento(rumbo: r, grados: k * 45.0, debil: 1),
    ]);
    expect(RosaVientosPainter.topeDe(repartido), 20);
    expect(lecturaViento(repartido, const []),
        'El viento cambió mucho de rumbo, sin uno que mande. Casi siempre suave, a menos de 20 km/h.');
    expect(lecturaViento(const RosaViento(), const []), 'Todavía no hay fotos con viento.');
  });

  test('la presión: el cambio de 24 h contra el mismo turno de ayer', () {
    final r = ResumenEstudio.fromJson(_resumenNuevo());
    final d = cambios24h(r.turnos);
    expect(d.take(4), everyElement(isNull));
    expect(d[6], -9); // 1006 − 1015, ambos a las 13 h
    expect(d.last, isNull); // el turno que todavía no llega
    final e = extremosPresion(r.turnos);
    expect(e.caida, 7);
    expect(e.subida, 10);

    // Sin cambios de 3 hPa o más, lo dice.
    final calma = [for (var i = 0; i < 8; i++) TurnoEstudio(fecha: '2026-11-0${i ~/ 4 + 1}', turno: 'dia', pr: 1013.0 + i % 2)];
    expect(lecturaPresionPeriodo(calma, lecturaPresion),
        'Anduvo entre 1013 y 1014 hPa. Sin cambios bruscos: nunca varió 3 hPa o más en 24 h.');
  });

  test('el rocío en una sola franja y las categorías del UV de la OMS', () {
    final seco = [for (final td in [4.0, 6.0, 9.5]) TurnoEstudio(fecha: '2026-11-01', turno: 'dia', td: td)];
    expect(lecturaRocio(seco), 'El aire se sintió seco o agradable todo el tiempo (punto de rocío entre 4 y 10 °C).');

    expect(categoriaUv(2.4).nombre, 'bajo');
    expect(categoriaUv(2.5).nombre, 'moderado');
    expect(categoriaUv(5.6).nombre, 'alto');
    expect(categoriaUv(7.5).nombre, 'muy alto');
    expect(categoriaUv(10.4).nombre, 'muy alto');
    expect(categoriaUv(10.6).nombre, 'extremo');
    expect(lecturaUv(const [DiaEstudio(fecha: '2026-06-21', uv: 1.6)]),
        'El más alto: 2, bajo (21 jun): no hace falta protegerse. Ningún día llegó a 3: no hizo falta protección.');
  });

  testWidgets('con el servidor nuevo: período frente a lo normal, lluvia y el día al tocar su barra', (tester) async {
    servidorNuevo = true;
    await abrir(tester);

    expect(find.text('Más cálido de lo normal'), findsOneWidget);
    expect(find.text('+1,3 °C sobre lo normal, de media · 1 día inusualmente cálido'), findsOneWidget);
    expect(find.text('160 % de lo normal (3,0 mm)\n1 día de lluvia'), findsOneWidget);
    expect(find.text('-9,0 hPa en 24 h · ahora 1004\nBajó mucho: suele anunciar mal tiempo.'), findsOneWidget);
    expect(find.text('Inusualmente cálido'), findsNWidgets(2)); // leyenda de anomalías y de rango
    expect(find.textContaining('Si la línea azul queda bajo la normal'), findsOneWidget);

    // Tocar la tercera barra (3 nov) cuenta el día con palabras.
    expect(find.text('Toca una barra para ver el día.'), findsOneWidget);
    final grafico = tester.getRect(find.byType(AnomaliaDiaria).first);
    final x = grafico.left + 34 + (grafico.width - 34) / 3 * 2.5;
    await tester.tapAt(Offset(x, grafico.top + 60));
    await tester.pump();

    expect(find.textContaining('3 nov · máx. 24,5 °C (15:00) · mín. 9,0 °C (06:00)'), findsOneWidget);
    expect(find.textContaining('Lo normal: máx. 20,0 · mín. 7,0 °C · +3,0 °C'), findsOneWidget);
    expect(find.textContaining('Máxima inusualmente alta: pasa 1 de cada 10 años en esta fecha.'), findsOneWidget);
  });

  test('el modelo lee los campos nuevos y, sin ellos, cae a la anomalía', () {
    final nuevo = ResumenEstudio.fromJson(_resumenNuevo());
    final viejo = ResumenEstudio.fromJson(_resumen());

    expect(nuevo.normalDesde, 1991);
    expect(nuevo.lluvia!.pct, 160);
    expect(nuevo.dias.last.extremosReales, isTrue);
    expect(nuevo.dias.last.tmaxHora, '15:00');
    expect(nuevo.dias.last.claseEfectiva, ClaseDia.calido);
    expect(nuevo.inusuales(ClaseDia.calido), 1);
    // +1,5 con percentiles es «dentro de lo habitual»: manda la clase del servidor.
    expect(nuevo.dias.first.claseEfectiva, ClaseDia.normal);

    expect(viejo.dias.first.porPercentiles, isFalse);
    expect(viejo.dias.first.claseEfectiva, ClaseDia.calido); // +1,5 °C
    expect(viejo.dias[1].claseEfectiva, isNull);
    expect(viejo.inusuales(ClaseDia.calido), 0);
    expect(viejo.lluvia!.pct, isNull);
  });

  test('la presión en palabras sigue la regla del barómetro', () {
    expect(lecturaPresion(-9), 'Bajó mucho: suele anunciar mal tiempo.');
    expect(lecturaPresion(-4), 'Bajando: tiempo más inestable.');
    expect(lecturaPresion(-0.5), 'Sin cambios de tiempo a la vista.');
    expect(lecturaPresion(2), 'Subiendo un poco.');
    expect(lecturaPresion(5), 'Subiendo: tiempo más estable.');
  });

  test('un día medido con las 4 fotos lo avisa, y uno sin datos no inventa nada', () {
    const fotos = DiaEstudio(fecha: '2026-11-04', extremos: 'turnos', tmax: 18, tmin: 9, normal: (20, 7), anomalia: 0);
    expect(detalleDia(fotos), contains('Medido con las 4 fotos del día'));
    expect(detalleDia(const DiaEstudio(fecha: '2026-11-05')), '5 nov: sin datos ese día.');
  });

  testWidgets('la carrera de la lluvia dibuja la normal solo si todos los días la traen', (tester) async {
    final nuevo = ResumenEstudio.fromJson(_resumenNuevo());
    final viejo = ResumenEstudio.fromJson(_resumen());
    expect(CarreraLluvia.hayNormal(nuevo.dias), isTrue);
    expect(CarreraLluvia.hayNormal(viejo.dias), isFalse);

    await tester.pumpWidget(MaterialApp(home: Scaffold(body: CarreraLluvia(dias: nuevo.dias))));
    final pintor = find.descendant(of: find.byType(CarreraLluvia), matching: find.byType(CustomPaint));
    // Los tramos de la línea cortada de la normal son paths.
    expect(tester.renderObject(pintor.first), paints..path());

    await tester.pumpWidget(MaterialApp(home: Scaffold(body: CarreraLluvia(dias: viejo.dias))));
    expect(tester.renderObject(pintor.first), isNot(paints..path()));
  });

  testWidgets('en pausa avisa, pero no bloquea nada', (tester) async {
    activo = false;
    await abrir(tester);

    expect(find.textContaining('renueva para reanudar la captura'), findsOneWidget);
    await tester.tap(find.text('03/11/2026'));
    await tester.pumpAndSettle();
    expect(find.text('Mañana (07:03)'), findsOneWidget);
  });

  testWidgets('día a día: cerrado muestra el día; al tocarlo, UV una vez y sin clima con guiones', (tester) async {
    await abrir(tester);

    // Cerrado: la máxima y la mínima del registro de 24 h, no las de las fotos.
    expect(find.text('03/11/2026'), findsOneWidget);
    expect(find.text('24,5° / 9,0°'), findsOneWidget);
    expect(find.text('Día a día'), findsOneWidget);
    expect(find.text('Mañana (07:03)'), findsNothing);
    expect(find.text('🌸 Primavera'), findsNothing);

    await tester.tap(find.text('03/11/2026'));
    await tester.pumpAndSettle();

    expect(find.text('🌸 Primavera'), findsOneWidget);
    // En orden de hora dentro del día.
    final noche = tester.getTopLeft(find.text('Noche (01:00)')).dy;
    final manana = tester.getTopLeft(find.text('Mañana (07:03)')).dy;
    final tarde = tester.getTopLeft(find.text('Tarde (19:02)')).dy;
    expect(noche < manana && manana < tarde, isTrue);

    // El UV va una vez por día, no en las filas (tampoco en la de noche).
    expect(find.text('UV máx. del día 7'), findsOneWidget);
    expect(find.textContaining('UV máx.'), findsOneWidget);

    // Datos nuevos (sensación, ráfagas, lluvia de 6 h) y viejos (lluvia del instante).
    expect(find.text('ST 17,9°'), findsOneWidget);
    expect(find.text('12 km/h · ráf. 30'), findsOneWidget);
    expect(find.text('0,4 mm 6 h'), findsOneWidget);
    expect(find.text('0,2 mm'), findsOneWidget);
    expect(find.text('rocío 5,2°'), findsWidgets);

    expect(find.text('— sin clima'), findsOneWidget);

    // Se vuelve a cerrar.
    await tester.tap(find.text('03/11/2026'));
    await tester.pumpAndSettle();
    expect(find.text('Mañana (07:03)'), findsNothing);
  });

  testWidgets('cargar más pide la página siguiente', (tester) async {
    await abrir(tester);

    await tester.tap(find.text('Cargar más'));
    await frames(tester);

    expect(pedidos.last.url.queryParameters['page'], '2');
    expect(find.text('02/11/2026'), findsOneWidget);
    // Sin máxima ni mínima en el registro: las de las fotos (una sola, a las 19 h).
    expect(find.text('16,0° / 16,0°'), findsOneWidget);
    expect(find.text('Cargar más'), findsNothing);
  });

  testWidgets('los signos ya no van en el estudio: se leen en el Firmamento', (tester) async {
    await abrir(tester);

    expect(find.text('Astros por captura'), findsNothing);
    expect(find.text('♇\u{FE0E}'), findsNothing);
    expect(find.text('Claves del JSON'), findsNothing);
  });

  group('exportación', () {
    Future<void> descargar(WidgetTester tester, String boton) async {
      await tester.tap(find.text(boton));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, 'Descargar'));
      await frames(tester);
    }

    testWidgets('confirma con el precio, baja el archivo y ofrece compartirlo', (tester) async {
      await abrir(tester);

      await tester.tap(find.text('Descargar CSV · 25 ✨'));
      await tester.pumpAndSettle();
      expect(find.text('La descarga CSV cuesta 25 ✨. ¿Descargar?'), findsOneWidget);
      // Qué trae el archivo; las claves cortas son solo del JSON.
      expect(find.textContaining('Una fila por captura'), findsOneWidget);
      expect(find.text('Claves del JSON'), findsNothing);
      await tester.tap(find.widgetWithText(TextButton, 'Descargar'));
      await frames(tester);

      final pago = pedidos.where((r) => r.method == 'POST').single;
      expect(pago.url.path, '/api/estudios/7/exportar/csv');
      expect(compartidos, [(29, 'windowsdemeter-estudio-7-2026-11-04.csv')]);
      // El saldo nuevo lo da el servidor, no una resta local.
      expect(coinBalance.value, 475);
    });

    testWidgets('cada descarga vuelve a pedirse al servidor', (tester) async {
      await abrir(tester);

      await descargar(tester, 'Descargar JSON · 25 ✨');
      await descargar(tester, 'Descargar JSON · 25 ✨');

      final pagos = pedidos.where((r) => r.method == 'POST').map((r) => r.url.path).toList();
      expect(pagos, ['/api/estudios/7/exportar/json', '/api/estudios/7/exportar/json']);
      expect(compartidos, hasLength(2));
    });

    testWidgets('un 422 es «te falta polvo»: el mensaje y nada más', (tester) async {
      estadoExportar = 422;
      await abrir(tester);

      await descargar(tester, 'Descargar CSV · 25 ✨');

      expect(find.text('Te falta Polvo Estelar: la descarga cuesta 25 ✨ y tienes 3.'), findsOneWidget);
      expect(compartidos, isEmpty);
      expect(coinBalance.value, 500);
      expect(pedidos.any((r) => r.url.path == '/api/me'), isFalse);
    });

    testWidgets('el diálogo del JSON trae sus claves, también las de cada día', (tester) async {
      await abrir(tester);

      await tester.tap(find.text('Descargar JSON · 25 ✨'));
      await tester.pumpAndSettle();
      expect(find.textContaining('el registro de 24 h de cada día'), findsOneWidget);

      await tester.tap(find.text('Claves del JSON'));
      await tester.pumpAndSettle();
      expect(find.textContaining('p6 lluvia de las 6 h previas'), findsOneWidget);
      expect(find.textContaining('tmax/tmin °C con su hora'), findsOneWidget);
    });

    testWidgets('cancelar no descarga', (tester) async {
      await abrir(tester);

      await tester.tap(find.text('Descargar CSV · 25 ✨'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();

      expect(pedidos.where((r) => r.method == 'POST'), isEmpty);
    });
  });

  group('rango diario', () {
    testWidgets('con normal pinta la banda y marca la anomalía', (tester) async {
      final r = ResumenEstudio.fromJson(_resumen());
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: RangoDiario(dias: r.dias))));
      final pintor = find.descendant(of: find.byType(RangoDiario), matching: find.byType(CustomPaint));
      // Una banda de normal y dos barras con dato; la lluvia ya no va aquí.
      expect(tester.renderObject(pintor.first), paints..path()..rrect()..rrect());
      expect(tester.renderObject(pintor.first), isNot(paints..path()..rrect()..rrect()..rect()));
      expect(tonoAnomalia(3), kTonoCalido);
      expect(tonoAnomalia(-1.2), kTonoFresco);
      expect(tonoAnomalia(0.5), kTonoNormal);
      expect(anomaliaConSigno(-1.25), '−1,3');
    });

    testWidgets('sin normal no hay banda y la pantalla lo avisa', (tester) async {
      final r = ResumenEstudio.fromJson(_resumen(conNormal: false));
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: RangoDiario(dias: r.dias))));
      final pintor = find.descendant(of: find.byType(RangoDiario), matching: find.byType(CustomPaint));
      expect(tester.renderObject(pintor.first), isNot(paints..path()));

      conNormal = false;
      await abrir(tester);
      expect(find.text('La normal del lugar aún se está calculando.'), findsOneWidget);
    });
  });
}
