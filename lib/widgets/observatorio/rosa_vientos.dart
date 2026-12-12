import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../models/estudio_detalle.dart';
import '../firmamento/tablas.dart';
import 'tonos.dart';

/// La rosa de vientos: de dónde vino el viento en las fotos del período y con
/// qué fuerza. Cada pétalo es un rumbo (de donde viene, como lo da la
/// meteorología); su largo, el % de las fotos; sus tramos, de adentro hacia
/// afuera, de débil a temporal. Tocar un pétalo lo cuenta con palabras.
class RosaDeVientos extends StatefulWidget {
  const RosaDeVientos({super.key, required this.rosa});

  final RosaViento rosa;

  @override
  State<RosaDeVientos> createState() => _RosaDeVientosState();
}

class _RosaDeVientosState extends State<RosaDeVientos> {
  int? _elegido;

  @override
  Widget build(BuildContext context) {
    final rosa = widget.rosa;
    final elegido = _elegido != null && _elegido! < rosa.sectores.length ? rosa.sectores[_elegido!] : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          label: 'Rosa de vientos del período',
          child: LayoutBuilder(
            builder: (context, c) => GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (e) {
                final i = RosaVientosPainter.sectorEn(e.localPosition, Size(c.maxWidth, RosaVientosPainter.alto),
                    rosa.sectores.length);
                setState(() => _elegido = i == _elegido ? null : i);
              },
              child: SizedBox(
                height: RosaVientosPainter.alto,
                width: double.infinity,
                child: CustomPaint(painter: RosaVientosPainter(rosa, elegido: _elegido)),
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          elegido == null ? 'Toca un pétalo para ver ese rumbo.' : detalleSector(elegido, rosa.total),
          style: TextStyle(color: elegido == null ? kTextoTenue : kTexto, fontSize: 12.5, height: 1.4),
        ),
      ],
    );
  }
}

String _pct(int n, int total) => total == 0 ? '0 %' : '${(n * 100 / total).round()} %';

/// Un rumbo en palabras: cuántas fotos y de qué fuerza.
String detalleSector(SectorViento s, int total) {
  if (s.total == 0) return 'Del ${s.rumbo}: ninguna foto.';
  final clases = [
    for (var k = 0; k < 4; k++)
      if (s.porClase[k] > 0) '${s.porClase[k]} ${kVientoNombres[k]}',
  ];
  return 'Del ${s.rumbo}: ${s.total == 1 ? '1 foto' : '${s.total} fotos'} (${_pct(s.total, total)}) · ${clases.join(', ')}.';
}

/// El viento del período en una o dos frases: el rumbo que manda, la fuerza
/// habitual, las calmas y la ráfaga más fuerte.
String lecturaViento(RosaViento rosa, List<DiaEstudio> dias) {
  if (rosa.total == 0) return 'Todavía no hay fotos con viento.';

  final conViento = rosa.total - rosa.calma;
  final frases = <String>[];

  if (conViento > 0) {
    final orden = [...rosa.sectores]..sort((a, b) => b.total.compareTo(a.total));
    final primero = orden.first;
    final segundo = orden.length > 1 ? orden[1] : null;
    if (primero.total * 100 / rosa.total < 20) {
      frases.add('El viento cambió mucho de rumbo, sin uno que mande.');
    } else if (segundo != null && segundo.total * 100 / rosa.total >= 20) {
      frases.add('Vino sobre todo del ${primero.rumbo} y del ${segundo.rumbo} '
          '(${_pct(primero.total + segundo.total, rosa.total)} de las fotos).');
    } else {
      frases.add('Vino sobre todo del ${primero.rumbo} (${_pct(primero.total, rosa.total)} de las fotos).');
    }

    final debil = rosa.sectores.fold<int>(0, (s, x) => s + x.debil);
    final fuertes = rosa.sectores.fold<int>(0, (s, x) => s + x.fuerte + x.temporal);
    if (fuertes > 0) {
      frases.add('Sopló fuerte (39 km/h o más) en ${fuertes == 1 ? '1 foto' : '$fuertes fotos'}.');
    } else if (debil * 100 / conViento >= 80) {
      frases.add('Casi siempre suave, a menos de 20 km/h.');
    }
  }
  if (rosa.calma > 0) frases.add('En calma el ${_pct(rosa.calma, rosa.total)} de las fotos.');

  DiaEstudio? masRafaga;
  for (final d in dias) {
    if (d.rafaga != null && (masRafaga == null || d.rafaga! > masRafaga.rafaga!)) masRafaga = d;
  }
  if (masRafaga != null) {
    frases.add('Ráfaga más fuerte: ${masRafaga.rafaga!.round()} km/h (${fechaCorta(masRafaga.fecha)}).');
  }
  return frases.join(' ');
}

class RosaVientosPainter extends CustomPainter {
  RosaVientosPainter(this.rosa, {this.elegido});

  final RosaViento rosa;
  final int? elegido;

  static const double alto = 250;
  static const double _hueco = 16; // el centro vacío: ahí los pétalos se separan
  static const double _margen = 26; // los rumbos alrededor
  static const double _medioPetalo = 19; // grados a cada lado del rumbo

  static Offset _centro(Size s) => Offset(s.width / 2, s.height / 2);
  static double _radio(Size s) => math.min(s.width, s.height) / 2 - _margen;

  /// El tope de la escala: un valor redondo sobre el pétalo más largo.
  static double topeDe(RosaViento rosa) {
    if (rosa.total == 0) return 10;
    final mayor = rosa.sectores.fold<int>(0, (m, s) => math.max(m, s.total)) * 100 / rosa.total;
    for (final t in [10, 20, 30, 40, 50, 60, 80, 100]) {
      if (mayor <= t) return t.toDouble();
    }
    return 100;
  }

  /// El pétalo bajo el dedo: por el ángulo, dentro del círculo y sus rótulos.
  static int? sectorEn(Offset p, Size size, int n) {
    if (n == 0) return null;
    final d = p - _centro(size);
    if (d.distance > _radio(size) + _margen || d.distance < 4) return null;
    // Rumbo de brújula: 0 arriba, en sentido horario.
    final rumbo = (math.atan2(d.dx, -d.dy) * 180 / math.pi + 360) % 360;
    return (rumbo / (360 / n)).round() % n;
  }

  static double _rad(double rumbo) => (rumbo - 90) * math.pi / 180;

  Path _tramo(Offset c, double r1, double r2, double rumbo) {
    final a1 = _rad(rumbo - _medioPetalo);
    final barrido = _medioPetalo * 2 * math.pi / 180;
    return Path()
      ..arcTo(Rect.fromCircle(center: c, radius: r2), a1, barrido, true)
      ..arcTo(Rect.fromCircle(center: c, radius: r1), a1 + barrido, -barrido, false)
      ..close();
  }

  void _texto(Canvas c, String t, Offset centro, Color color, double fs, {bool negrita = false}) {
    final tp = TextPainter(
      text: TextSpan(
        text: t,
        style: TextStyle(color: color, fontSize: fs, height: 1, fontWeight: negrita ? FontWeight.bold : null),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(c, centro - Offset(tp.width / 2, tp.height / 2));
  }

  @override
  void paint(Canvas canvas, Size size) {
    final c = _centro(size);
    final radio = _radio(size);
    final tope = topeDe(rosa);
    double r(double pct) => _hueco + pct / tope * (radio - _hueco);

    // Anillos de referencia (el tope y su mitad) y los ejes de la brújula.
    final guia = Paint()
      ..color = Colors.white.withValues(alpha: 0.08)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    canvas.drawCircle(c, r(tope), guia);
    canvas.drawCircle(c, r(tope / 2), guia);
    canvas.drawCircle(c, _hueco, guia);

    final n = rosa.sectores.length;
    if (n == 0 || rosa.total == 0) return;

    if (elegido != null && elegido! < n) {
      final s = rosa.sectores[elegido!];
      canvas.drawPath(_tramo(c, _hueco, radio + 2, s.grados), Paint()..color = Colors.white.withValues(alpha: 0.06));
    }

    for (var i = 0; i < n; i++) {
      final s = rosa.sectores[i];
      var acumulado = 0.0;
      for (var k = 0; k < 4; k++) {
        final v = s.porClase[k];
        if (v == 0) continue;
        final desde = r(acumulado * 100 / rosa.total);
        acumulado += v;
        final hasta = r(acumulado * 100 / rosa.total);
        // 1 px de fondo entre tramos: se leen como pasos, no como un bloque.
        final r1 = desde == _hueco ? desde : desde + 1;
        if (hasta - r1 < 1) continue;
        canvas.drawPath(_tramo(c, r1, hasta, s.grados), Paint()..color = kVientoClases[k]);
      }

      final a = _rad(s.grados);
      final pos = c + Offset(math.cos(a), math.sin(a)) * (radio + 13);
      final norte = s.grados == 0;
      _texto(canvas, s.rumbo, pos, i == elegido || norte ? kTexto : kTextoTenue, norte ? 12 : 11, negrita: norte);
    }
  }

  @override
  bool shouldRepaint(RosaVientosPainter old) => old.rosa != rosa || old.elegido != elegido;
}
