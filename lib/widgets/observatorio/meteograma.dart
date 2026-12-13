import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../models/estudio_detalle.dart';
import '../firmamento/tablas.dart';
import 'tonos.dart';

const _nombresTurno = {'manana': 'Mañana', 'dia': 'Día', 'tarde': 'Tarde', 'noche': 'Noche'};
const _rumbos = ['N', 'NNE', 'NE', 'ENE', 'E', 'ESE', 'SE', 'SSE', 'S', 'SSO', 'SO', 'OSO', 'O', 'ONO', 'NO', 'NNO'];

/// `vd` (de dónde viene, en grados) → `NNO`.
String rumboDe(double grados) => _rumbos[((grados % 360 + 360) % 360 / 22.5).round() % 16];

/// El meteograma: lluvia, viento, punto de rocío y presión apilados sobre el
/// mismo eje de fotos (4 por día), cada uno con su escala. Son cuatro paneles
/// y no cuatro escalas en un gráfico. Tocar o deslizar mueve un cursor que
/// atraviesa los cuatro y lee esa foto con palabras.
class Meteograma extends StatefulWidget {
  const Meteograma({super.key, required this.turnos, required this.dias});

  final List<TurnoEstudio> turnos;
  final List<DiaEstudio> dias;

  @override
  State<Meteograma> createState() => _MeteogramaState();
}

class _MeteogramaState extends State<Meteograma> {
  int? _elegido;

  void _elegir(double dx, double ancho, {bool alternar = false}) {
    final i = MeteogramaPainter.indiceEn(dx, ancho, widget.turnos.length);
    if (i == null) return;
    setState(() => _elegido = alternar && i == _elegido ? null : i);
  }

  @override
  Widget build(BuildContext context) {
    final turnos = widget.turnos;
    final elegido = _elegido != null && _elegido! < turnos.length ? _elegido : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          label: 'Meteograma: lluvia, viento, punto de rocío y presión de cada foto',
          child: LayoutBuilder(
            builder: (context, c) => GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (e) => _elegir(e.localPosition.dx, c.maxWidth, alternar: true),
              onHorizontalDragUpdate: (e) => _elegir(e.localPosition.dx, c.maxWidth),
              child: SizedBox(
                height: MeteogramaPainter.alto,
                width: double.infinity,
                child: CustomPaint(painter: MeteogramaPainter(turnos: turnos, dias: widget.dias, elegido: elegido)),
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          elegido == null ? 'Toca o desliza para leer cada foto.' : lecturaFoto(turnos[elegido], widget.dias),
          style: TextStyle(color: elegido == null ? kTextoTenue : kTexto, fontSize: 12.5, height: 1.4),
        ),
      ],
    );
  }
}

/// Una foto en palabras: cuándo, la lluvia de su día y lo que marcó.
String lecturaFoto(TurnoEstudio t, List<DiaEstudio> dias) {
  final turno = _nombresTurno[t.turno] ?? t.turno;
  final lineas = ['${fechaCorta(t.fecha)} · $turno${t.hora == null ? '' : ' (${t.hora})'}'];
  final dia = dias.where((d) => d.fecha == t.fecha).firstOrNull;
  lineas.add('Lluvia del día: ${dia?.lluvia == null ? '—' : '${numeroEs(dia!.lluvia)} mm'}');

  final sinFoto = t.vv == null && t.td == null && t.pr == null && t.h == null;
  if (sinFoto) {
    lineas.add(t.futuro ? 'Esta foto todavía no llega.' : 'Sin foto en este turno.');
    return lineas.join('\n');
  }

  if (t.vv != null) {
    lineas.add([
      'Viento ${numeroEs(t.vv, 0)} km/h${t.vd == null ? '' : ' del ${rumboDe(t.vd!)}'}',
      if (t.vr != null) 'ráfagas ${numeroEs(t.vr, 0)} km/h',
    ].join(' · '));
  }
  if (t.td != null || t.h != null) {
    lineas.add([
      if (t.td != null) 'Punto de rocío ${numeroEs(t.td)} °C',
      if (t.h != null) 'humedad ${numeroEs(t.h, 0)} %',
    ].join(' · '));
  }
  if (t.pr != null) lineas.add('Presión ${numeroEs(t.pr)} hPa');
  return lineas.join('\n');
}

/// Un panel: su escala ya resuelta y cómo ubicar un valor.
class _Panel {
  _Panel(this.arriba, this.lo, this.hi, this.guias);

  final double arriba;
  final double lo;
  final double hi;
  final List<double> guias;

  double get abajo => arriba + MeteogramaPainter._altoPanel;
  double y(double v) => abajo - (v - lo) / (hi - lo) * MeteogramaPainter._altoPanel;
}

class MeteogramaPainter extends CustomPainter {
  MeteogramaPainter({required this.turnos, required this.dias, this.elegido});

  final List<TurnoEstudio> turnos;
  final List<DiaEstudio> dias;
  final int? elegido;

  static const double _izq = 38;
  static const double _der = 8;
  static const double _altoPanel = 70;
  static const double _hueco = 30; // el título de cada panel va en el hueco
  static const double _arriba = 18;
  static const double alto = _arriba + 4 * _altoPanel + 3 * _hueco + 20;
  static double get _abajo => _arriba + 4 * _altoPanel + 3 * _hueco;

  /// Lo mínimo entre dos flechas: si no caben una por foto, va una por día
  /// (en la foto de más viento) y, si tampoco, una día por medio.
  static const double _aireFlecha = 12;

  static int? indiceEn(double dx, double ancho, int n) {
    if (n == 0) return null;
    final paso = (ancho - _izq - _der) / n;
    if (paso <= 0) return null;
    return ((dx - _izq) / paso).floor().clamp(0, n - 1);
  }

  void _texto(Canvas c, String t, Offset pos, Color color, double fs, {bool derecha = false, bool centrado = false}) {
    final tp = TextPainter(
      text: TextSpan(text: t, style: TextStyle(color: color, fontSize: fs, height: 1)),
      textDirection: TextDirection.ltr,
    )..layout();
    final dx = derecha ? pos.dx - tp.width : (centrado ? pos.dx - tp.width / 2 : pos.dx);
    tp.paint(c, Offset(dx, pos.dy - tp.height / 2));
  }

  /// Guías redondas, pocas: el panel es bajo.
  static List<double> _guias(double lo, double hi) {
    final bruto = (hi - lo) / 2.5;
    final mag = math.pow(10, (math.log(bruto) / math.ln10).floor()).toDouble();
    final paso = [1, 2, 5, 10].map((m) => m * mag).firstWhere((p) => p >= bruto, orElse: () => 10 * mag);
    final inicio = (lo / paso).ceil() * paso;
    return [for (var v = inicio; v <= hi + 1e-9; v += paso) v];
  }

  /// La escala de una serie: al menos `spanMinimo` de alto y, si `desdeCero`,
  /// anclada en 0 (lluvia y viento no tienen negativos).
  static _Panel? _escala(double arriba, Iterable<double> valores, double spanMinimo,
      {bool desdeCero = false, double techo = 1.08}) {
    if (valores.isEmpty) return null;
    var lo = desdeCero ? 0.0 : valores.reduce(math.min);
    var hi = valores.reduce(math.max);
    if (hi - lo < spanMinimo) {
      if (desdeCero) {
        hi = lo + spanMinimo;
      } else {
        final medio = (hi + lo) / 2;
        lo = medio - spanMinimo / 2;
        hi = medio + spanMinimo / 2;
      }
    }
    if (!desdeCero) {
      final pad = (hi - lo) * 0.08;
      lo -= pad;
      hi += pad;
    } else {
      hi *= techo;
    }
    return _Panel(arriba, lo, hi, _guias(lo, hi));
  }

  @override
  void paint(Canvas canvas, Size size) {
    final n = turnos.length;
    if (n == 0) return;
    final anchoPlot = size.width - _izq - _der;
    final paso = anchoPlot / n;
    double x(int i) => _izq + paso * (i + 0.5);
    double arribaDe(int k) => _arriba + k * (_altoPanel + _hueco);

    // Los días: dónde empieza cada uno en el eje de fotos.
    final inicios = <int>[];
    for (var i = 0; i < n; i++) {
      if (i == 0 || turnos[i].fecha != turnos[i - 1].fecha) inicios.add(i);
    }
    int finDe(int k) => k + 1 < inicios.length ? inicios[k + 1] : n;
    final porFecha = {for (final d in dias) d.fecha: d};

    final lluvias = [for (final i in inicios) porFecha[turnos[i].fecha]?.lluvia];
    final paneles = <_Panel?>[
      // Aire arriba para el número sobre la barra más alta.
      _escala(arribaDe(0), lluvias.whereType<double>(), 5, desdeCero: true, techo: 1.25),
      _escala(arribaDe(1), [for (final t in turnos) ...[?t.vv, ?t.vr]], 10, desdeCero: true),
      _escala(arribaDe(2), [for (final t in turnos) ?t.td], 4),
      _escala(arribaDe(3), [for (final t in turnos) ?t.pr], 6),
    ];
    const titulos = ['Lluvia · mm por día', 'Viento · km/h (flecha: hacia dónde sopla)', 'Punto de rocío · °C', 'Presión · hPa'];

    final guia = Paint()
      ..color = Colors.white.withValues(alpha: 0.06)
      ..strokeWidth = 1;
    final separador = Paint()..color = Colors.white.withValues(alpha: 0.04);

    for (var k = 0; k < 4; k++) {
      final arriba = arribaDe(k);
      final abajo = arriba + _altoPanel;
      _texto(canvas, titulos[k], Offset(_izq, arriba - 10), kTextoTenue, 10);
      for (final i in inicios.skip(1)) {
        final xd = _izq + paso * i;
        canvas.drawLine(Offset(xd, arriba), Offset(xd, abajo), separador);
      }
      final p = paneles[k];
      if (p == null) {
        canvas.drawRect(Rect.fromLTRB(_izq, arriba, _izq + anchoPlot, abajo), Paint()..color = Colors.white.withValues(alpha: 0.02));
        _texto(canvas, 'sin datos en el período', Offset(_izq + anchoPlot / 2, (arriba + abajo) / 2), kTextoTenue, 10,
            centrado: true);
        continue;
      }
      for (final v in p.guias) {
        canvas.drawLine(Offset(_izq, p.y(v)), Offset(_izq + anchoPlot, p.y(v)), guia);
        _texto(canvas, numeroEs(v, 0), Offset(_izq - 4, p.y(v)), kTextoTenue, 9.5, derecha: true);
      }
    }

    // Lluvia: una barra por día, sobre las 4 fotos de ese día.
    if (paneles[0] case final p?) {
      final denso = inicios.length > 16;
      for (var k = 0; k < inicios.length; k++) {
        final v = lluvias[k];
        if (v == null) continue;
        final x0 = _izq + paso * inicios[k];
        final w = paso * (finDe(k) - inicios[k]);
        final bw = math.min(18.0, w * 0.55);
        final cx = x0 + w / 2;
        if (v > 0) {
          final top = math.min(p.y(v), p.abajo - 1.5);
          canvas.drawRRect(
            RRect.fromRectAndCorners(Rect.fromLTRB(cx - bw / 2, top, cx + bw / 2, p.abajo),
                topLeft: const Radius.circular(3), topRight: const Radius.circular(3)),
            Paint()..color = kColorLluvia,
          );
          if (!denso) _texto(canvas, numeroEs(v, v < 10 ? 1 : 0), Offset(cx, top - 7), kTextoTenue, 9, centrado: true);
        }
      }
    }

    final linea = Paint()
      ..color = kColorLinea
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;

    // Viento: la velocidad, las ráfagas en línea cortada y hacia dónde sopla.
    if (paneles[1] case final p?) {
      _serie(canvas, [for (final t in turnos) t.vr], x, p.y, Paint()
        ..color = kColorLinea.withValues(alpha: 0.55)
        ..strokeWidth = 1.2
        ..style = PaintingStyle.stroke, cortada: true);
      _serie(canvas, [for (final t in turnos) t.vv], x, p.y, linea);

      final conFlecha = <int>[];
      if (paso >= _aireFlecha) {
        for (var i = 0; i < n; i++) {
          if (turnos[i].vv != null && turnos[i].vd != null) conFlecha.add(i);
        }
      } else {
        final cada = paso * 4 >= _aireFlecha ? 1 : 2;
        for (var k = 0; k < inicios.length; k += cada) {
          int? mejor;
          for (var i = inicios[k]; i < finDe(k); i++) {
            if (turnos[i].vv == null || turnos[i].vd == null) continue;
            if (mejor == null || turnos[i].vv! > turnos[mejor].vv!) mejor = i;
          }
          if (mejor != null) conFlecha.add(mejor);
        }
      }
      final flecha = Path()
        ..moveTo(0, -6)
        ..lineTo(3.6, 3.5)
        ..lineTo(0, 1.4)
        ..lineTo(-3.6, 3.5)
        ..close();
      for (final i in conFlecha) {
        // vd es de dónde viene: la flecha apunta hacia donde sopla.
        canvas.save();
        canvas.translate(x(i), p.y(turnos[i].vv!));
        canvas.rotate((turnos[i].vd! + 180) * math.pi / 180);
        canvas.drawPath(flecha, Paint()..color = kTarjeta);
        canvas.drawPath(flecha, Paint()..color = kTexto);
        canvas.restore();
      }
    }

    if (paneles[2] case final p?) _serie(canvas, [for (final t in turnos) t.td], x, p.y, linea);

    // Presión: sombreado donde bajó más de 3 hPa en 24 h (contra la foto de
    // la misma hora del día antes), que suele anticipar un cambio de tiempo.
    if (paneles[3] case final p?) {
      final bajadas = <List<double>>[];
      for (var i = 4; i < n; i++) {
        final v = turnos[i].pr, antes = turnos[i - 4].pr;
        if (v == null || antes == null || v - antes >= -3) continue;
        final x0 = x(i - 4), x1 = x(i);
        if (bajadas.isNotEmpty && bajadas.last[1] >= x0) {
          bajadas.last[1] = x1;
        } else {
          bajadas.add([x0, x1]);
        }
      }
      for (final b in bajadas) {
        canvas.drawRect(Rect.fromLTRB(b[0], p.arriba, b[1], p.abajo), Paint()..color = kColorLinea.withValues(alpha: 0.1));
      }
      _serie(canvas, [for (final t in turnos) t.pr], x, p.y, linea);
    }

    // Los días, una sola vez abajo: el eje es el mismo para los cuatro.
    for (var k = 0; k < inicios.length; k++) {
      if (inicios.length > 16 && k.isOdd) continue;
      final f = turnos[inicios[k]].fecha;
      _texto(canvas, f.length >= 10 ? f.substring(8, 10) : f, Offset(_izq + paso * (inicios[k] + finDe(k)) / 2, _abajo + 12),
          kTextoTenue, 9.5, centrado: true);
    }

    // El cursor atraviesa los cuatro paneles y marca cada valor.
    if (elegido case final i?) {
      canvas.drawLine(Offset(x(i), _arriba - 2), Offset(x(i), _abajo), Paint()
        ..color = kTexto.withValues(alpha: 0.5)
        ..strokeWidth = 1);
      final t = turnos[i];
      final marcas = [(paneles[1], t.vv), (paneles[2], t.td), (paneles[3], t.pr)];
      for (final (p, v) in marcas) {
        if (p == null || v == null) continue;
        canvas.drawCircle(Offset(x(i), p.y(v)), 4, Paint()..color = kTarjeta);
        canvas.drawCircle(Offset(x(i), p.y(v)), 3, Paint()..color = kTexto);
      }
    }
  }

  /// Una línea cortada donde falta la foto; una foto suelta queda como punto.
  void _serie(Canvas canvas, List<double?> valores, double Function(int) x, double Function(double) y, Paint pintura,
      {bool cortada = false}) {
    final tramos = <List<Offset>>[];
    List<Offset>? actual;
    for (var i = 0; i < valores.length; i++) {
      final v = valores[i];
      if (v == null) {
        actual = null;
        continue;
      }
      if (actual == null) {
        actual = [];
        tramos.add(actual);
      }
      actual.add(Offset(x(i), y(v)));
    }
    for (final tramo in tramos) {
      if (tramo.length == 1) {
        if (!cortada) canvas.drawCircle(tramo.first, 2, Paint()..color = pintura.color);
        continue;
      }
      if (!cortada) {
        canvas.drawPath(Path()..addPolygon(tramo, false), pintura);
        continue;
      }
      // Rayas de 4 con 3 de aire a lo largo de cada segmento.
      for (var s = 0; s < tramo.length - 1; s++) {
        final a = tramo[s], b = tramo[s + 1];
        final largo = (b - a).distance;
        if (largo == 0) continue;
        final dir = (b - a) / largo;
        for (var d = 0.0; d < largo; d += 7) {
          canvas.drawLine(a + dir * d, a + dir * math.min(d + 4, largo), pintura);
        }
      }
    }
  }

  @override
  bool shouldRepaint(MeteogramaPainter old) => old.turnos != turnos || old.dias != dias || old.elegido != elegido;
}
