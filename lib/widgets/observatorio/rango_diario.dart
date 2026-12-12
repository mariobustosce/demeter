import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../models/estudio_detalle.dart';
import '../firmamento/tablas.dart';
import 'tonos.dart';

export 'tonos.dart';

/// Rango diario contra la normal: una barra de mínima a máxima por día, con
/// la banda de la normal detrás. El color dice cómo fue el día para la época;
/// un día medido solo con las 4 fotos va más tenue (sus extremos reales
/// pueden ser mayores). La lluvia tiene su propio gráfico.
class RangoDiario extends StatelessWidget {
  const RangoDiario({super.key, required this.dias});

  final List<DiaEstudio> dias;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Temperatura: rango de cada día contra la normal',
      child: SizedBox(
        height: 210,
        width: double.infinity,
        child: CustomPaint(painter: RangoDiarioPainter(dias)),
      ),
    );
  }
}

class RangoDiarioPainter extends CustomPainter {
  RangoDiarioPainter(this.dias);

  final List<DiaEstudio> dias;

  static const double _izq = 30;
  static const double _arriba = 14;
  static const double _altoTemp = 170;
  static const double _yEtiquetas = _arriba + _altoTemp + 14;

  void _texto(Canvas c, String t, Offset centro, Color color, double fs, {bool derecha = false}) {
    final tp = TextPainter(
      text: TextSpan(text: t, style: TextStyle(color: color, fontSize: fs, height: 1)),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(c, Offset(derecha ? centro.dx - tp.width : centro.dx - tp.width / 2, centro.dy - tp.height / 2));
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (dias.isEmpty) return;

    // Escala: todos los extremos y las normales, ±1 °C.
    final valores = <double>[
      for (final d in dias) ...[?d.tmax, ?d.tmin, if (d.normal case final n?) ...[n.$1, n.$2]],
    ];
    if (valores.isEmpty) return;
    final lo = valores.reduce(math.min) - 1;
    final hi = valores.reduce(math.max) + 1;
    double y(double t) => _arriba + (hi - t) / (hi - lo) * _altoTemp;

    final ancho = (size.width - _izq) / dias.length;
    double x(int i) => _izq + ancho * (i + 0.5);

    // Guías y eje.
    final guia = Paint()
      ..color = Colors.white.withValues(alpha: 0.06)
      ..strokeWidth = 1;
    for (final t in [hi - 1, (hi + lo) / 2, lo + 1]) {
      canvas.drawLine(Offset(_izq, y(t)), Offset(size.width, y(t)), guia);
      _texto(canvas, '${t.round()}°', Offset(_izq - 4, y(t)), kTextoTenue, 10, derecha: true);
    }

    // Banda de la normal: necesita al menos dos días con normal.
    final conNormal = [for (var i = 0; i < dias.length; i++) if (dias[i].normal != null) i];
    if (conNormal.length >= 2) {
      final banda = Path()..moveTo(x(conNormal.first), y(dias[conNormal.first].normal!.$1));
      for (final i in conNormal.skip(1)) {
        banda.lineTo(x(i), y(dias[i].normal!.$1));
      }
      for (final i in conNormal.reversed) {
        banda.lineTo(x(i), y(dias[i].normal!.$2));
      }
      banda.close();
      canvas.drawPath(banda, Paint()..color = kTextoTenue.withValues(alpha: 0.2));
    }

    for (var i = 0; i < dias.length; i++) {
      final d = dias[i];
      final cx = x(i);

      if (d.conDatos) {
        final tono = tonoClase(d.claseEfectiva);
        final top = y(d.tmax!);
        final alto = math.max(2.0, y(d.tmin!) - top);
        canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromLTWH(cx - ancho * 0.23, top, ancho * 0.46, alto), const Radius.circular(3)),
          Paint()..color = tono.withValues(alpha: d.extremos == 'turnos' ? 0.55 : 1),
        );
      } else {
        // Día sin datos: un hueco visible, sin interpolar.
        final hueco = Paint()
          ..color = kTextoTenue.withValues(alpha: 0.25)
          ..strokeWidth = 1;
        for (var py = _arriba; py < _arriba + _altoTemp; py += 6) {
          canvas.drawLine(Offset(cx, py), Offset(cx, py + 2), hueco);
        }
      }

      // Día del mes.
      final dia = d.fecha.length >= 10 ? d.fecha.substring(8, 10) : d.fecha;
      if (dias.length <= 16 || i.isEven) {
        _texto(canvas, dia, Offset(cx, _yEtiquetas), kTextoTenue, 9.5);
      }
    }
  }

  @override
  bool shouldRepaint(RangoDiarioPainter old) => old.dias != dias;
}
