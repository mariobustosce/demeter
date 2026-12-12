import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../models/estudio_detalle.dart';
import '../firmamento/tablas.dart';
import 'tonos.dart';

/// La carrera de la lluvia: lo llovido acumulado día a día contra lo que
/// suele llover en esas mismas fechas. Si la línea queda bajo la normal,
/// faltó agua; si la pasa, sobró. Cada escalón es un día con lluvia, y un
/// punto marca los días de lluvia (1 mm o más).
///
/// La normal suma solo los días con dato medido, como el KPI del servidor:
/// un día sin dato no puede «perder» la carrera.
class CarreraLluvia extends StatelessWidget {
  const CarreraLluvia({super.key, required this.dias, this.umbral = 1.0});

  final List<DiaEstudio> dias;
  final double umbral;

  /// La normal se dibuja solo si todos los días con dato la traen.
  static bool hayNormal(List<DiaEstudio> dias) {
    final conDato = dias.where((d) => d.lluvia != null);
    return conDato.isNotEmpty && conDato.every((d) => d.lluviaNormal != null);
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Lluvia acumulada del período contra la normal',
      child: SizedBox(
        height: 170,
        width: double.infinity,
        child: CustomPaint(painter: CarreraLluviaPainter(dias, umbral: umbral)),
      ),
    );
  }
}

class CarreraLluviaPainter extends CustomPainter {
  CarreraLluviaPainter(this.dias, {this.umbral = 1.0});

  final List<DiaEstudio> dias;
  final double umbral;

  static const double _izq = 34;
  static const double _der = 76; // espacio para los rótulos del final
  static const double _arriba = 12;
  static const double _altoPlot = 126;
  static const double _yEtiquetas = _arriba + _altoPlot + 14;

  void _texto(Canvas c, String t, Offset pos, Color color, double fs, {bool derecha = false, bool centrado = false}) {
    final tp = TextPainter(
      text: TextSpan(text: t, style: TextStyle(color: color, fontSize: fs, height: 1)),
      textDirection: TextDirection.ltr,
    )..layout();
    final dx = derecha ? pos.dx - tp.width : (centrado ? pos.dx - tp.width / 2 : pos.dx);
    tp.paint(c, Offset(dx, pos.dy - tp.height / 2));
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (dias.isEmpty || dias.every((d) => d.lluvia == null)) return;

    final conNormal = CarreraLluvia.hayNormal(dias);
    final medida = <double?>[];
    final normal = <double>[];
    var acc = 0.0, accNormal = 0.0;
    for (final d in dias) {
      if (d.lluvia != null) {
        acc += d.lluvia!;
        accNormal += d.lluviaNormal ?? 0;
        medida.add(acc);
      } else {
        medida.add(null);
      }
      normal.add(accNormal);
    }

    // Eje de al menos 5 mm: una llovizna no debe parecer un temporal.
    final tope = math.max(5.0, math.max(acc, conNormal ? accNormal : 0) * 1.1);
    final base = _arriba + _altoPlot;
    double y(double mm) => base - mm / tope * _altoPlot;

    final anchoPlot = size.width - _izq - _der;
    final ancho = anchoPlot / dias.length;
    // Cada valor es el acumulado al cerrar el día: va al borde derecho de su columna.
    double x(int i) => _izq + ancho * (i + 1);

    final guia = Paint()
      ..color = Colors.white.withValues(alpha: 0.06)
      ..strokeWidth = 1;
    for (final mm in [0.0, tope / 2, tope]) {
      canvas.drawLine(Offset(_izq, y(mm)), Offset(_izq + anchoPlot, y(mm)), guia);
      _texto(canvas, numeroEs(mm, mm < 10 ? 1 : 0), Offset(_izq - 4, y(mm)), kTextoTenue, 10, derecha: true);
    }
    _texto(canvas, 'mm', Offset(_izq - 4, _arriba - 8), kTextoTenue, 9, derecha: true);

    // La normal: escalera discontinua gris clara.
    if (conNormal) {
      final p = Path()..moveTo(_izq, y(0));
      for (var i = 0; i < dias.length; i++) {
        p.lineTo(x(i), y(normal[i]));
      }
      _discontinua(canvas, p, Paint()
        ..color = kColorLluviaNormal
        ..strokeWidth = 1.5
        ..style = PaintingStyle.stroke);
    }

    // Lo medido: línea continua; se corta donde falta el dato.
    final linea = Paint()
      ..color = kColorLluvia
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round;
    final hueco = Paint()
      ..color = kTextoTenue.withValues(alpha: 0.35)
      ..strokeWidth = 1;
    // Con meses de días no caben los puntos ni las marcas de hueco: la línea
    // se corta igual donde falta el dato.
    final denso = dias.length > 31;
    Offset? previo = Offset(_izq, y(0));
    for (var i = 0; i < dias.length; i++) {
      final v = medida[i];
      if (v == null) {
        if (!denso) {
          for (var py = _arriba; py < base; py += 6) {
            canvas.drawLine(Offset(x(i) - ancho / 2, py), Offset(x(i) - ancho / 2, py + 2), hueco);
          }
        }
        previo = null;
        continue;
      }
      final punto = Offset(x(i), y(v));
      if (previo != null) canvas.drawLine(previo, punto, linea);
      previo = punto;
      if (!denso && (dias[i].lluvia ?? 0) >= umbral) {
        canvas.drawCircle(punto, 4, Paint()..color = kTarjeta);
        canvas.drawCircle(punto, 3, Paint()..color = kColorLluvia);
      }
    }

    // Rótulos al final de cada línea, con el texto en su tinta y no en el color de la serie.
    final ultimo = medida.lastIndexWhere((v) => v != null);
    var yMedida = y(medida[ultimo]!);
    var yNormal = conNormal ? y(normal.last) : null;
    if (yNormal != null && (yMedida - yNormal).abs() < 13) {
      // Muy juntos: se separan sin tapar las líneas.
      final medio = (yMedida + yNormal) / 2;
      final arribaEsMedida = acc >= accNormal;
      yMedida = medio + (arribaEsMedida ? -7 : 7);
      yNormal = medio + (arribaEsMedida ? 7 : -7);
    }
    final xr = _izq + anchoPlot + 6;
    _texto(canvas, '${numeroEs(acc)} mm', Offset(xr, yMedida), kTexto, 11);
    if (yNormal != null) {
      _texto(canvas, 'normal ${numeroEs(accNormal)}', Offset(xr, yNormal), kTextoTenue, 10);
    }

    final etiquetas = etiquetasDias([for (final d in dias) d.fecha]);
    for (var i = 0; i < dias.length; i++) {
      if (etiquetas[i] case final e?) {
        _texto(canvas, e, Offset(x(i) - ancho / 2, _yEtiquetas), kTextoTenue, 9.5, centrado: true);
      }
    }
  }

  void _discontinua(Canvas canvas, Path path, Paint paint) {
    for (final m in path.computeMetrics()) {
      for (var d = 0.0; d < m.length; d += 7) {
        canvas.drawPath(m.extractPath(d, math.min(d + 4, m.length)), paint);
      }
    }
  }

  @override
  bool shouldRepaint(CarreraLluviaPainter old) => old.dias != dias || old.umbral != umbral;
}
