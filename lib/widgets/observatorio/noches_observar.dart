import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../models/estudio_detalle.dart';
import '../firmamento/tablas.dart';
import 'fase_luna.dart';
import 'tonos.dart';

/// Noches para observar: cada noche, un casillero con su calidad para mirar
/// el cielo (nubes de la foto de la 01 h y cuánto alumbró la Luna) y, encima,
/// la Luna de esa noche. Tocar una noche la cuenta con palabras.
class NochesObservar extends StatefulWidget {
  const NochesObservar({super.key, required this.noches, this.sur = false});

  final List<NocheEstudio> noches;

  /// Hemisferio sur: la Luna creciente se ilumina por la izquierda.
  final bool sur;

  @override
  State<NochesObservar> createState() => _NochesObservarState();
}

class _NochesObservarState extends State<NochesObservar> {
  int? _elegida;

  @override
  Widget build(BuildContext context) {
    final noches = widget.noches;
    final elegida = _elegida != null && _elegida! < noches.length ? noches[_elegida!] : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          label: 'Calidad de cada noche para mirar el cielo',
          child: LayoutBuilder(
            builder: (context, c) => GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (e) {
                final i = (e.localPosition.dx / (c.maxWidth / noches.length)).floor();
                if (i < 0 || i >= noches.length) return;
                setState(() => _elegida = i == _elegida ? null : i);
              },
              child: SizedBox(
                height: NochesObservarPainter.alto,
                width: double.infinity,
                child: CustomPaint(painter: NochesObservarPainter(noches, sur: widget.sur, elegida: _elegida)),
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          elegida == null ? 'Toca una noche para verla.' : detalleNoche(elegida),
          style: TextStyle(color: elegida == null ? kTextoTenue : kTexto, fontSize: 12.5, height: 1.4),
        ),
      ],
    );
  }
}

/// Si la Luna crecía esa noche: lo dice la iluminación de la noche vecina.
bool lunaCreciente(List<NocheEstudio> noches, int i) {
  final aqui = noches[i].lunaIlum;
  if (aqui == null) return true;
  if (i + 1 < noches.length && noches[i + 1].lunaIlum != null) return noches[i + 1].lunaIlum! > aqui;
  if (i > 0 && noches[i - 1].lunaIlum != null) return noches[i - 1].lunaIlum! < aqui;
  return true;
}

/// `del 3 al 4 nov` / `del 30 nov al 1 dic`.
String rangoNoche(String fecha) {
  final d = DateTime.tryParse(fecha);
  if (d == null) return fecha;
  final s = d.add(const Duration(days: 1));
  final siguiente = '${s.year}-${s.month.toString().padLeft(2, '0')}-${s.day.toString().padLeft(2, '0')}';
  return s.month == d.month ? 'del ${d.day} al ${fechaCorta(siguiente)}' : 'del ${fechaCorta(fecha)} al ${fechaCorta(siguiente)}';
}

/// Por qué la noche fue buena, regular o mala.
String _motivo(NocheEstudio n) => switch (n.calidad) {
      'buena' => 'Buena para mirar el cielo: despejada y oscura.',
      'mala' when (n.nubes ?? 0) >= 75 => 'Mala para mirar el cielo: estaba cubierta.',
      'mala' => 'Mala para mirar el cielo: la Luna alumbró buena parte de la noche.',
      'regular' => 'Regular: algo de nubes o de Luna.',
      _ => 'Sin nubes medidas esa noche: no se juzga.',
    };

/// La noche en palabras.
String detalleNoche(NocheEstudio n) {
  if (n.oscuridad <= 0 || n.desde == null) {
    return 'Noche ${rangoNoche(n.fecha)}: no hubo noche cerrada, el Sol no bajó lo suficiente.';
  }
  final luna = n.lunaIlum == null
      ? null
      : 'Luna al ${(n.lunaIlum! * 100).round()} %'
          '${(n.lunaHoras ?? 0) < 0.1 ? ', bajo el horizonte' : ', arriba ${numeroEs(n.lunaHoras)} h'}';
  return [
    'Noche ${rangoNoche(n.fecha)} · noche cerrada de ${n.desde} a ${n.hasta} (${numeroEs(n.oscuridad)} h).',
    [?luna, n.nubes == null ? 'sin foto de la 01 h' : 'nubes ${n.nubes!.round()} % a la 01 h'].join(' · '),
    _motivo(n),
  ].join('\n');
}

/// Cuántas noches fueron buenas y cuál fue la mejor.
String lecturaNoches(List<NocheEstudio> noches) {
  final juzgadas = noches.where((n) => n.calidad != null).toList();
  if (juzgadas.isEmpty) return 'Todavía no hay nubes medidas de noche: solo se ve la Luna de cada una.';
  final buenas = juzgadas.where((n) => n.calidad == 'buena').toList();
  final total = juzgadas.length;
  if (buenas.isEmpty) {
    return 'Ninguna de las $total noches fue buena para mirar el cielo: '
        '${juzgadas.where((n) => n.calidad == 'mala').length} malas por nubes o Luna.';
  }
  // La mejor: la de menos nubes y menos Luna.
  final mejor = buenas.reduce((a, b) => (a.nubes ?? 0) / 100 + (a.luzLuna ?? 0) <= (b.nubes ?? 0) / 100 + (b.luzLuna ?? 0) ? a : b);
  final cuantas = buenas.length == 1 ? '1 noche buena' : '${buenas.length} noches buenas';
  return '$cuantas para mirar el cielo de $total; la mejor, la ${rangoNoche(mejor.fecha)}.';
}

class NochesObservarPainter extends CustomPainter {
  NochesObservarPainter(this.noches, {this.sur = false, this.elegida});

  final List<NocheEstudio> noches;
  final bool sur;
  final int? elegida;

  static const double alto = 84;
  static const double _yLuna = 12;
  static const double _yCasilla = 28;
  static const double _altoCasilla = 30;
  static const double _yEtiquetas = _yCasilla + _altoCasilla + 14;

  @override
  void paint(Canvas canvas, Size size) {
    if (noches.isEmpty) return;
    final ancho = size.width / noches.length;
    final lado = math.min(22.0, ancho - 3);
    final radioLuna = math.min(7.0, ancho / 2 - 2);

    if (elegida != null && elegida! < noches.length) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(ancho * elegida!, 0, ancho, _yCasilla + _altoCasilla + 4), const Radius.circular(4)),
        Paint()..color = Colors.white.withValues(alpha: 0.06),
      );
    }

    for (var i = 0; i < noches.length; i++) {
      final n = noches[i];
      final cx = ancho * (i + 0.5);
      if (n.lunaIlum != null) {
        FaseLunaPainter.dibujar(canvas, Offset(cx, _yLuna), radioLuna, n.lunaIlum!,
            creciente: lunaCreciente(noches, i), sur: sur);
      }

      final casilla = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(cx, _yCasilla + _altoCasilla / 2), width: lado, height: _altoCasilla),
        const Radius.circular(4),
      );
      if (n.calidad == null) {
        // Sin nubes medidas: solo el contorno, sin juzgar.
        canvas.drawRRect(casilla, Paint()
          ..color = kTextoTenue.withValues(alpha: 0.4)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1);
      } else {
        canvas.drawRRect(casilla, Paint()..color = tonoNoche(n.calidad));
      }

      if (noches.length <= 16 || i.isEven) {
        final f = n.fecha;
        final tp = TextPainter(
          text: TextSpan(
            text: f.length >= 10 ? f.substring(8, 10) : f,
            style: TextStyle(color: i == elegida ? kTexto : kTextoTenue, fontSize: 9.5, height: 1),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, Offset(cx - tp.width / 2, _yEtiquetas - tp.height / 2));
      }
    }
  }

  @override
  bool shouldRepaint(NochesObservarPainter old) => old.noches != noches || old.elegida != elegida || old.sur != sur;
}
