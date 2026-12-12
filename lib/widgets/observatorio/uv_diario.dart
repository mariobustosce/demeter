import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../models/estudio_detalle.dart';
import '../firmamento/tablas.dart';
import 'tonos.dart';

/// El índice UV máximo previsto de cada día, con los colores de la OMS. Las
/// guías marcan dónde empieza cada categoría; solo el día más alto lleva su
/// número.
class UvDiario extends StatelessWidget {
  const UvDiario({super.key, required this.dias});

  final List<DiaEstudio> dias;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Índice UV máximo de cada día',
      child: SizedBox(
        height: UvDiarioPainter.alto,
        width: double.infinity,
        child: CustomPaint(painter: UvDiarioPainter(dias)),
      ),
    );
  }
}

/// El UV del período en palabras, con el consejo de la OMS para el peor día.
String lecturaUv(List<DiaEstudio> dias) {
  final con = dias.where((d) => d.uv != null).toList();
  if (con.isEmpty) return 'Sin datos de UV.';
  final max = con.reduce((a, b) => b.uv! > a.uv! ? b : a);
  final cat = categoriaUv(max.uv!);
  final conProteccion = con.where((d) => d.uv!.round() >= 3).length;
  return [
    'El más alto: ${max.uv!.round()}, ${cat.nombre} (${fechaCorta(max.fecha)}): ${cat.consejo}.',
    if (conProteccion == 0)
      'Ningún día llegó a 3: no hizo falta protección.'
    else
      '${conProteccion == con.length ? 'Todos los días' : '$conProteccion de ${con.length} días'} '
          'llegaron a 3 o más, cuando la OMS aconseja protegerse al mediodía.',
  ].join(' ');
}

class UvDiarioPainter extends CustomPainter {
  UvDiarioPainter(this.dias);

  final List<DiaEstudio> dias;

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
    if (dias.isEmpty) return;

    // Hasta 12 como mínimo: así la categoría «extremo» siempre tiene su lugar.
    final mayor = dias.fold<double>(0, (m, d) => math.max(m, d.uv ?? 0));
    final tope = math.max(12.0, mayor.ceilToDouble() + 1);
    final base = _arriba + _altoPlot;
    double y(double v) => base - v / tope * _altoPlot;

    final ancho = (size.width - _izq) / dias.length;
    double x(int i) => _izq + ancho * (i + 0.5);

    // Una guía donde empieza cada categoría (3, 6, 8 y 11).
    final guia = Paint()
      ..color = Colors.white.withValues(alpha: 0.07)
      ..strokeWidth = 1;
    for (final v in [0.0, 3.0, 6.0, 8.0, 11.0]) {
      canvas.drawLine(Offset(_izq, y(v)), Offset(size.width, y(v)), guia);
      _texto(canvas, v.round().toString(), Offset(_izq - 4, y(v)), kTextoTenue, 10, derecha: true);
    }

    int? masAlto;
    for (var i = 0; i < dias.length; i++) {
      final v = dias[i].uv;
      if (v != null && (masAlto == null || v > dias[masAlto].uv!)) masAlto = i;
    }

    final barra = math.min(18.0, ancho * 0.6);
    for (var i = 0; i < dias.length; i++) {
      final d = dias[i];
      final cx = x(i);
      final v = d.uv;
      if (v == null) {
        final hueco = Paint()
          ..color = kTextoTenue.withValues(alpha: 0.35)
          ..strokeWidth = 1;
        for (var py = base - 20; py < base; py += 5) {
          canvas.drawLine(Offset(cx, py), Offset(cx, py + 2), hueco);
        }
      } else if (v > 0) {
        final rect = Rect.fromLTRB(cx - barra / 2, y(v), cx + barra / 2, base);
        const r = Radius.circular(4);
        canvas.drawRRect(RRect.fromRectAndCorners(rect, topLeft: r, topRight: r), Paint()..color = categoriaUv(v).color);
        if (i == masAlto) _texto(canvas, v.round().toString(), Offset(cx, y(v) - 8), kTexto, 10);
      }

      if (dias.length <= 16 || i.isEven) {
        _texto(canvas, d.fecha.length >= 10 ? d.fecha.substring(8, 10) : d.fecha, Offset(cx, _yEtiquetas),
            kTextoTenue, 9.5);
      }
    }
  }

  @override
  bool shouldRepaint(UvDiarioPainter old) => old.dias != dias;
}
