import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../models/estudio_detalle.dart';
import '../firmamento/tablas.dart';
import 'tonos.dart';

/// Luz y sol de cada día: la pista gris es el día (de la salida a la puesta)
/// y el relleno ámbar, las horas de sol directo que de verdad hubo. Lo que
/// queda gris fueron nubes, o el Sol muy bajo del amanecer y el atardecer.
class LuzYSol extends StatelessWidget {
  const LuzYSol({super.key, required this.sol, required this.dias});

  final List<SolDia> sol;
  final List<DiaEstudio> dias;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Horas de luz y de sol directo de cada día',
      child: SizedBox(
        height: LuzYSolPainter.alto,
        width: double.infinity,
        child: CustomPaint(painter: LuzYSolPainter(sol, horasDeSol(sol, dias))),
      ),
    );
  }
}

/// Las horas de sol directo de cada día de `sol`, emparejadas por fecha.
List<double?> horasDeSol(List<SolDia> sol, List<DiaEstudio> dias) {
  final porFecha = {for (final d in dias) d.fecha: d.solHoras};
  return [for (final s in sol) porFecha[s.fecha]];
}

/// `14 h 22 min`.
String duracion(double horas) {
  var h = horas.floor();
  var m = ((horas - h) * 60).round();
  if (m == 60) {
    h++;
    m = 0;
  }
  return m == 0 ? '$h h' : '$h h $m min';
}

/// El Sol de hoy y hacia dónde va la duración del día.
String lecturaSol(List<SolDia> sol) {
  if (sol.isEmpty) return '';
  final hoy = sol.last;
  final frases = <String>[];

  if (hoy.sal == null) {
    frases.add(hoy.horasLuz >= 24 ? 'Sol de medianoche: hoy no se pone.' : 'Noche polar: hoy el Sol no sale.');
  } else {
    frases.add('Hoy sale a las ${hoy.sal} y se pone a las ${hoy.pue}: ${duracion(hoy.horasLuz)} de luz.');
  }

  if (sol.length >= 2) {
    final porDia = (hoy.horasLuz - sol.first.horasLuz) * 60 / (sol.length - 1);
    if (porDia.abs() < 0.5) {
      frases.add('La duración del día casi no cambia: estamos cerca de un solsticio.');
    } else {
      final min = porDia.abs() < 1.5 ? '${numeroEs(porDia.abs())} min' : '${porDia.abs().round()} min';
      frases.add('Los días se ${porDia > 0 ? 'alargan' : 'acortan'} unos $min por día.');
    }
  }

  if (hoy.altura case final a? when a > 0) {
    frases.add('Al mediodía${hoy.mediodia == null ? '' : ' (${hoy.mediodia})'} el Sol sube a ${a.round()}° '
        'sobre el horizonte: cuanto más alto, más fuerte llega su radiación UV.');
  }
  return frases.join(' ');
}

/// Qué parte de las horas de luz hubo sol directo, sobre los días con dato.
String? lecturaInsolacion(List<SolDia> sol, List<DiaEstudio> dias) {
  final horas = horasDeSol(sol, dias);
  var conSol = 0.0, posibles = 0.0;
  for (var i = 0; i < sol.length; i++) {
    final h = horas[i];
    if (h == null || sol[i].horasLuz <= 0) continue;
    conSol += h;
    posibles += sol[i].horasLuz;
  }
  if (posibles == 0) return null;
  final pct = (conSol / posibles * 100).round();
  final cielo = pct >= 65 ? 'mayormente despejado' : (pct >= 35 ? 'nubes y claros' : 'mayormente nublado');
  return 'Hubo sol directo el $pct % de las horas de luz: $cielo.';
}

class LuzYSolPainter extends CustomPainter {
  LuzYSolPainter(this.sol, this.horasSol);

  final List<SolDia> sol;
  final List<double?> horasSol;

  static const double alto = 170;
  static const double _izq = 26;
  static const double _arriba = 14;
  static const double _altoPlot = 126;
  static const double _yEtiquetas = _arriba + _altoPlot + 14;

  void _texto(Canvas c, String t, Offset pos, Color color, double fs, {bool derecha = false}) {
    final tp = TextPainter(
      text: TextSpan(text: t, style: TextStyle(color: color, fontSize: fs, height: 1)),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(c, Offset(derecha ? pos.dx - tp.width : pos.dx - tp.width / 2, pos.dy - tp.height / 2));
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (sol.isEmpty) return;

    final mayor = sol.fold<double>(0, (m, s) => math.max(m, s.horasLuz));
    final tope = math.max(12.0, (mayor / 6).ceil() * 6.0);
    final base = _arriba + _altoPlot;
    double y(double h) => base - h / tope * _altoPlot;

    final guia = Paint()
      ..color = Colors.white.withValues(alpha: 0.06)
      ..strokeWidth = 1;
    for (var h = 0.0; h <= tope; h += 6) {
      canvas.drawLine(Offset(_izq, y(h)), Offset(size.width, y(h)), guia);
      _texto(canvas, '${h.round()} h', Offset(_izq - 4, y(h)), kTextoTenue, 9.5, derecha: true);
    }

    final ancho = (size.width - _izq) / sol.length;
    // Con meses de días las barras se juntan en un área: sin hueco ni esquinas.
    final denso = sol.length > 31;
    final barra = denso ? ancho : math.min(18.0, ancho * 0.6);
    final r = Radius.circular(denso ? 0 : 4);
    final etiquetas = etiquetasDias([for (final s in sol) s.fecha]);
    for (var i = 0; i < sol.length; i++) {
      final cx = _izq + ancho * (i + 0.5);
      final luz = sol[i].horasLuz;
      if (luz > 0) {
        canvas.drawRRect(
          RRect.fromRectAndCorners(Rect.fromLTRB(cx - barra / 2, y(luz), cx + barra / 2, base), topLeft: r, topRight: r),
          Paint()..color = kColorPistaLuz,
        );
      }
      final h = horasSol[i];
      if (h != null && h > 0) {
        canvas.drawRRect(
          RRect.fromRectAndCorners(
            Rect.fromLTRB(cx - barra / 2, y(math.min(h, luz)), cx + barra / 2, base),
            topLeft: r,
            topRight: r,
          ),
          Paint()..color = kColorSol,
        );
      }
      if (etiquetas[i] case final e?) _texto(canvas, e, Offset(cx, _yEtiquetas), kTextoTenue, 9.5);
    }

    // La duración del último día, sobre su pista.
    final cx = _izq + ancho * (sol.length - 0.5);
    _texto(canvas, '${numeroEs(sol.last.horasLuz)} h', Offset(math.min(cx, size.width - 16), y(sol.last.horasLuz) - 8),
        kTexto, 10);
  }

  @override
  bool shouldRepaint(LuzYSolPainter old) => old.sol != sol || old.horasSol != horasSol;
}
