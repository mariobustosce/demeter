import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../models/estudio_detalle.dart';
import '../firmamento/tablas.dart';
import 'tonos.dart';

/// Una franja del fondo, rotulada en el borde derecho (las de confort).
typedef Franja = ({double desde, double hasta, String nombre, double alfa});

/// Un rótulo sobre un punto de la línea.
typedef Nota = ({int i, String texto, bool arriba});

/// Una línea foto a foto (4 por día): se corta donde no hubo foto, sin
/// interpolar. Base de los gráficos de presión y de punto de rocío.
class SerieTurnosPainter extends CustomPainter {
  SerieTurnosPainter({
    required this.turnos,
    required this.valor,
    required this.spanMinimo,
    this.franjas = const [],
    this.notas = const [],
    this.decimales = 0,
  });

  final List<TurnoEstudio> turnos;
  final double? Function(TurnoEstudio) valor;

  /// Alto mínimo del eje: un cambio chico no debe parecer un derrumbe.
  final double spanMinimo;
  final List<Franja> franjas;
  final List<Nota> notas;
  final int decimales;

  static const double alto = 180;
  static const double _izq = 38;
  static const double _der = 8;
  static const double _derFranjas = 62; // los nombres de las franjas
  static const double _arriba = 14;
  static const double _altoPlot = 136;
  static const double _yEtiquetas = _arriba + _altoPlot + 14;

  void _texto(Canvas c, String t, Offset pos, Color color, double fs,
      {bool derecha = false, bool centrado = false, Color? fondo}) {
    final tp = TextPainter(
      text: TextSpan(text: t, style: TextStyle(color: color, fontSize: fs, height: 1)),
      textDirection: TextDirection.ltr,
    )..layout();
    final dx = derecha ? pos.dx - tp.width : (centrado ? pos.dx - tp.width / 2 : pos.dx);
    final o = Offset(dx, pos.dy - tp.height / 2);
    if (fondo != null) {
      c.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(o.dx - 3, o.dy - 2, tp.width + 6, tp.height + 4), const Radius.circular(3)),
        Paint()..color = fondo,
      );
    }
    tp.paint(c, o);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final valores = [for (final t in turnos) valor(t)];
    final con = valores.whereType<double>();
    if (con.isEmpty) return;

    var lo = con.reduce(math.min);
    var hi = con.reduce(math.max);
    if (hi - lo < spanMinimo) {
      final medio = (hi + lo) / 2;
      lo = medio - spanMinimo / 2;
      hi = medio + spanMinimo / 2;
    }
    final pad = (hi - lo) * 0.08;
    lo -= pad;
    hi += pad;

    final base = _arriba + _altoPlot;
    double y(double v) => base - (v - lo) / (hi - lo) * _altoPlot;
    final anchoPlot = size.width - _izq - (franjas.isEmpty ? _der : _derFranjas);
    final paso = anchoPlot / turnos.length;
    double x(int i) => _izq + paso * (i + 0.5);

    // Franjas de fondo, recortadas al eje, con su nombre en el margen derecho
    // (fuera del gráfico: no tapan la línea) y una guía en cada corte.
    final guia = Paint()
      ..color = Colors.white.withValues(alpha: 0.06)
      ..strokeWidth = 1;
    for (final f in franjas) {
      final y1 = y(math.min(f.hasta, hi));
      final y2 = y(math.max(f.desde, lo));
      if (y2 - y1 < 1) continue;
      canvas.drawRect(Rect.fromLTRB(_izq, y1, _izq + anchoPlot, y2), Paint()..color = Colors.white.withValues(alpha: f.alfa));
      if (y2 - y1 >= 12) _texto(canvas, f.nombre, Offset(_izq + anchoPlot + 5, (y1 + y2) / 2), kTextoTenue, 9.5);
    }
    final cortes = {for (final f in franjas) ...[f.desde, f.hasta]}.where((v) => v.isFinite && v > lo && v < hi);

    // Guías con valores redondos; con franjas a la vista, en sus cortes.
    for (final v in cortes.isEmpty ? _guias(lo, hi) : cortes) {
      canvas.drawLine(Offset(_izq, y(v)), Offset(_izq + anchoPlot, y(v)), guia);
      _texto(canvas, numeroEs(v, decimales), Offset(_izq - 4, y(v)), kTextoTenue, 10, derecha: true);
    }

    // Separadores de día, muy suaves.
    final dias = <int>[];
    for (var i = 0; i < turnos.length; i++) {
      if (i == 0 || turnos[i].fecha != turnos[i - 1].fecha) dias.add(i);
    }
    for (final i in dias.skip(1)) {
      final xd = _izq + paso * i;
      canvas.drawLine(Offset(xd, _arriba), Offset(xd, base), Paint()..color = Colors.white.withValues(alpha: 0.03));
    }
    for (var k = 0; k < dias.length; k++) {
      if (dias.length > 16 && k.isOdd) continue;
      final desde = dias[k];
      final hasta = k + 1 < dias.length ? dias[k + 1] : turnos.length;
      final f = turnos[desde].fecha;
      _texto(canvas, f.length >= 10 ? f.substring(8, 10) : f, Offset(_izq + paso * (desde + hasta) / 2, _yEtiquetas),
          kTextoTenue, 9.5, centrado: true);
    }

    // La línea, cortada donde falta la foto.
    final linea = Paint()
      ..color = kColorLinea
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
    Path? tramo;
    var puntos = 0;
    void cerrar(int ultimo) {
      if (tramo != null) {
        if (puntos == 1) {
          // Una foto suelta: un punto, para que no desaparezca.
          canvas.drawCircle(Offset(x(ultimo), y(valores[ultimo]!)), 2, Paint()..color = kColorLinea);
        } else {
          canvas.drawPath(tramo!, linea);
        }
      }
      tramo = null;
      puntos = 0;
    }

    for (var i = 0; i < valores.length; i++) {
      final v = valores[i];
      if (v == null) {
        cerrar(i - 1);
        continue;
      }
      if (tramo == null) {
        tramo = Path()..moveTo(x(i), y(v));
      } else {
        tramo!.lineTo(x(i), y(v));
      }
      puntos++;
    }
    cerrar(valores.length - 1);

    for (final n in notas) {
      final v = n.i >= 0 && n.i < valores.length ? valores[n.i] : null;
      if (v == null) continue;
      final p = Offset(x(n.i), y(v));
      canvas.drawCircle(p, 4, Paint()..color = kTarjeta);
      canvas.drawCircle(p, 3, Paint()..color = kTexto);
      final dy = n.arriba ? -12.0 : 12.0;
      final px = (p.dx).clamp(_izq + 24, _izq + anchoPlot - 24).toDouble();
      _texto(canvas, n.texto, Offset(px, p.dy + dy), kTexto, 10, centrado: true, fondo: kTarjeta.withValues(alpha: 0.85));
    }
  }

  static List<double> _guias(double lo, double hi) {
    final span = hi - lo;
    final bruto = span / 4;
    final mag = math.pow(10, (math.log(bruto) / math.ln10).floor()).toDouble();
    final paso = [1, 2, 5, 10].map((m) => m * mag).firstWhere((p) => p >= bruto, orElse: () => 10 * mag);
    final inicio = (lo / paso).ceil() * paso;
    return [for (var v = inicio; v <= hi; v += paso) v];
  }

  @override
  bool shouldRepaint(SerieTurnosPainter old) =>
      old.turnos != turnos || old.franjas != franjas || old.notas != notas;
}

// --- Presión -------------------------------------------------------------

/// El cambio en 24 h de cada foto: contra la del mismo turno de ayer (4
/// fotos antes), que anula la marea diaria de la presión.
List<double?> cambios24h(List<TurnoEstudio> turnos) => [
      for (var i = 0; i < turnos.length; i++)
        i >= 4 && turnos[i].pr != null && turnos[i - 4].pr != null ? turnos[i].pr! - turnos[i - 4].pr! : null,
    ];

/// La mayor caída y la mayor subida de 24 h, si llegan a 3 hPa.
({int? caida, int? subida}) extremosPresion(List<TurnoEstudio> turnos) {
  final d = cambios24h(turnos);
  int? caida, subida;
  for (var i = 0; i < d.length; i++) {
    final v = d[i];
    if (v == null) continue;
    if (v <= -3 && (caida == null || v < d[caida]!)) caida = i;
    if (v >= 3 && (subida == null || v > d[subida]!)) subida = i;
  }
  return (caida: caida, subida: subida);
}

class PresionTurnos extends StatelessWidget {
  const PresionTurnos({super.key, required this.turnos});

  final List<TurnoEstudio> turnos;

  @override
  Widget build(BuildContext context) {
    final d = cambios24h(turnos);
    final e = extremosPresion(turnos);
    String hpa(double v) => '${v > 0 ? '+' : '−'}${v.abs().round()} hPa';
    return Semantics(
      label: 'Presión a nivel del mar, foto a foto',
      child: SizedBox(
        height: SerieTurnosPainter.alto,
        width: double.infinity,
        child: CustomPaint(
          painter: SerieTurnosPainter(
            turnos: turnos,
            valor: (t) => t.pr,
            spanMinimo: 12,
            notas: [
              if (e.caida case final i?) (i: i, texto: hpa(d[i]!), arriba: false),
              if (e.subida case final i?) (i: i, texto: hpa(d[i]!), arriba: true),
            ],
          ),
        ),
      ),
    );
  }
}

/// El período en palabras: entre qué valores anduvo y el cambio más brusco.
String lecturaPresionPeriodo(List<TurnoEstudio> turnos, String Function(double) regla) {
  final con = [for (final t in turnos) ?t.pr];
  if (con.isEmpty) return 'Sin fotos con presión.';
  final frases = ['Anduvo entre ${con.reduce(math.min).round()} y ${con.reduce(math.max).round()} hPa.'];
  final d = cambios24h(turnos);
  final e = extremosPresion(turnos);
  final i = e.caida ?? e.subida;
  if (i == null) {
    frases.add('Sin cambios bruscos: nunca varió 3 hPa o más en 24 h.');
  } else {
    final v = d[i]!;
    frases.add('${v < 0 ? 'La mayor caída' : 'La mayor subida'} en 24 h: '
        '${v > 0 ? '+' : '−'}${v.abs().round()} hPa (${fechaCorta(turnos[i].fecha)}). ${regla(v)}');
  }
  return frases.join(' ');
}

// --- Punto de rocío ------------------------------------------------------

/// Cómo se siente el aire según el punto de rocío, con los cortes del
/// Servicio Meteorológico de EE. UU. (55 °F y 65 °F). A diferencia de la
/// humedad relativa, no depende de la temperatura del momento.
/// `corto` es el rótulo en el gráfico.
const List<({double desde, double hasta, String nombre, String corto})> kConfortRocio = [
  (desde: double.negativeInfinity, hasta: 13, nombre: 'seco o agradable', corto: 'agradable'),
  (desde: 13, hasta: 18, nombre: 'algo pegajoso', corto: 'pegajoso'),
  (desde: 18, hasta: double.infinity, nombre: 'bochornoso', corto: 'bochornoso'),
];

class RocioTurnos extends StatelessWidget {
  const RocioTurnos({super.key, required this.turnos});

  final List<TurnoEstudio> turnos;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Punto de rocío, foto a foto, sobre las franjas de confort',
      child: SizedBox(
        height: SerieTurnosPainter.alto,
        width: double.infinity,
        child: CustomPaint(
          painter: SerieTurnosPainter(
            turnos: turnos,
            valor: (t) => t.td,
            spanMinimo: 8,
            decimales: 0,
            franjas: [
              for (var k = 0; k < kConfortRocio.length; k++)
                (
                  desde: kConfortRocio[k].desde,
                  hasta: kConfortRocio[k].hasta,
                  nombre: kConfortRocio[k].corto,
                  alfa: 0.03 * k,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Cuánto del tiempo el aire estuvo en cada franja.
String lecturaRocio(List<TurnoEstudio> turnos) {
  final con = [for (final t in turnos) ?t.td];
  if (con.isEmpty) return 'Sin fotos con punto de rocío.';
  final franjas = [
    for (final f in kConfortRocio) (nombre: f.nombre, n: con.where((v) => v >= f.desde && v < f.hasta).length),
  ].where((f) => f.n > 0).toList();
  final como = franjas.length == 1
      ? '${franjas.first.nombre} todo el tiempo'
      : franjas.map((f) => '${f.nombre} el ${(f.n * 100 / con.length).round()} %').join('; ');
  return 'El aire se sintió $como '
      '(punto de rocío entre ${con.reduce(math.min).round()} y ${con.reduce(math.max).round()} °C).';
}
