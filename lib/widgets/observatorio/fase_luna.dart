import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'tonos.dart';

/// La Luna como se ve desde el lugar: la parte iluminada según la fracción
/// y del lado que corresponde. En el hemisferio norte la creciente se
/// ilumina por la derecha; en el sur, por la izquierda.
class FaseLuna extends StatelessWidget {
  const FaseLuna({super.key, required this.ilum, this.creciente = true, this.sur = false, this.radio = 8});

  /// Fracción iluminada, 0–1.
  final double ilum;
  final bool creciente;
  final bool sur;
  final double radio;

  @override
  Widget build(BuildContext context) => SizedBox.square(
        dimension: radio * 2,
        child: CustomPaint(painter: FaseLunaPainter(ilum: ilum, creciente: creciente, sur: sur)),
      );
}

class FaseLunaPainter extends CustomPainter {
  FaseLunaPainter({required this.ilum, this.creciente = true, this.sur = false});

  final double ilum;
  final bool creciente;
  final bool sur;

  static const luz = Color(0xFFE8E4D8);

  /// Dibuja la fase en `c` con radio `r`; la usan también otros pintores.
  static void dibujar(Canvas canvas, Offset c, double r, double ilum, {bool creciente = true, bool sur = false}) {
    canvas.drawCircle(c, r, Paint()..color = kColorPistaLuz);
    final k = ilum.clamp(0.0, 1.0);
    if (k < 0.01) {
      canvas.drawCircle(c, r, Paint()
        ..color = luz.withValues(alpha: 0.35)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1);
      return;
    }
    if (k > 0.99) {
      canvas.drawCircle(c, r, Paint()..color = luz);
      return;
    }

    final derecha = creciente != sur;
    final rx = math.max(0.01, r * (1 - 2 * k).abs());
    final p = Path()
      // El borde iluminado: medio círculo de arriba abajo por el lado de la luz.
      ..addArc(Rect.fromCircle(center: c, radius: r), -math.pi / 2, derecha ? math.pi : -math.pi)
      // El terminador: media elipse de vuelta arriba, hacia la luz si es creciente fina.
      ..arcTo(
        Rect.fromCenter(center: c, width: rx * 2, height: r * 2),
        math.pi / 2,
        (k < 0.5) == derecha ? -math.pi : math.pi,
        false,
      )
      ..close();
    canvas.drawPath(p, Paint()..color = luz);
  }

  @override
  void paint(Canvas canvas, Size size) =>
      dibujar(canvas, size.center(Offset.zero), size.shortestSide / 2, ilum, creciente: creciente, sur: sur);

  @override
  bool shouldRepaint(FaseLunaPainter old) => old.ilum != ilum || old.creciente != creciente || old.sur != sur;
}
