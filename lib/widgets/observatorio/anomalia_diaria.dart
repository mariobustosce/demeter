import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../models/estudio_detalle.dart';
import '../firmamento/tablas.dart';
import 'tonos.dart';

/// ¿Más cálido o más fresco que lo normal? Una barra por día desde la línea
/// de lo normal (0): hacia arriba, más cálido; hacia abajo, más fresco. El
/// alto es cuánto (°C, la media del día contra la normal) y el color si fue
/// inusual para la fecha. Tocar una barra muestra el día con palabras.
class AnomaliaDiaria extends StatefulWidget {
  const AnomaliaDiaria({super.key, required this.dias});

  final List<DiaEstudio> dias;

  @override
  State<AnomaliaDiaria> createState() => _AnomaliaDiariaState();
}

class _AnomaliaDiariaState extends State<AnomaliaDiaria> {
  int? _elegido;

  @override
  Widget build(BuildContext context) {
    final dias = widget.dias;
    final elegido = _elegido != null && _elegido! < dias.length ? dias[_elegido!] : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          label: 'Diferencia de cada día con la temperatura normal',
          child: LayoutBuilder(
            builder: (context, c) => GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (e) {
                final i = AnomaliaDiariaPainter.indiceEn(e.localPosition.dx, c.maxWidth, dias.length);
                setState(() => _elegido = i == _elegido ? null : i);
              },
              child: SizedBox(
                height: AnomaliaDiariaPainter.alto,
                width: double.infinity,
                child: CustomPaint(painter: AnomaliaDiariaPainter(dias, elegido: _elegido)),
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          elegido == null ? 'Toca una barra para ver el día.' : detalleDia(elegido),
          style: TextStyle(color: elegido == null ? kTextoTenue : kTexto, fontSize: 12.5, height: 1.4),
        ),
      ],
    );
  }
}

/// El día en palabras: extremos con su hora, la normal y qué tan raro fue.
String detalleDia(DiaEstudio d) {
  final partes = <String>[fechaCorta(d.fecha)];
  if (!d.conDatos) return '${partes.first}: sin datos ese día.';

  String conHora(double v, String? h) => '${numeroEs(v)} °C${h == null ? '' : ' ($h)'}';
  partes.add('máx. ${conHora(d.tmax!, d.tmaxHora)} · mín. ${conHora(d.tmin!, d.tminHora)}');

  final lineas = [partes.join(' · ')];
  if (d.normal case final n?) {
    final a = d.anomalia;
    lineas.add('Lo normal: máx. ${numeroEs(n.$1)} · mín. ${numeroEs(n.$2)} °C'
        '${a == null ? ' · con menos de 3 fotos no se compara' : ' · ${anomaliaConSigno(a)} °C'}');
  } else {
    lineas.add('La normal de esta fecha aún no está.');
  }

  if (d.porPercentiles) {
    final raro = [
      if (d.extremoMax == 'alto') 'máxima inusualmente alta',
      if (d.extremoMax == 'bajo') 'máxima inusualmente baja',
      if (d.extremoMin == 'alto') 'mínima inusualmente alta',
      if (d.extremoMin == 'bajo') 'mínima inusualmente baja',
    ];
    lineas.add(raro.isEmpty
        ? 'Dentro de lo habitual para la fecha.'
        : '${_mayuscula(raro.join(' y '))}: pasa 1 de cada 10 años en esta fecha.');
  }
  if (d.extremos == 'turnos') {
    lineas.add('Medido con las 4 fotos del día: la máxima y la mínima reales pueden ser más extremas.');
  }
  return lineas.join('\n');
}

String _mayuscula(String s) => s.isEmpty ? s : '${s[0].toUpperCase()}${s.substring(1)}';

class AnomaliaDiariaPainter extends CustomPainter {
  AnomaliaDiariaPainter(this.dias, {this.elegido});

  final List<DiaEstudio> dias;
  final int? elegido;

  static const double alto = 190;
  static const double _izq = 34;
  static const double _arriba = 16;
  static const double _altoBarras = 146;
  static const double _yEtiquetas = _arriba + _altoBarras + 14;

  static int? indiceEn(double dx, double ancho, int n) {
    if (n == 0 || dx < _izq) return null;
    final i = ((dx - _izq) / ((ancho - _izq) / n)).floor();
    return i >= 0 && i < n ? i : null;
  }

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

    // Escala simétrica, al menos ±3 °C: un día a +0,4 no debe parecer una ola de calor.
    final anomalias = [for (final d in dias) ?d.anomalia];
    final tope = math.max(3.0, anomalias.fold<double>(0, (m, a) => math.max(m, a.abs())).ceilToDouble());
    final cero = _arriba + _altoBarras / 2;
    double y(double a) => cero - a / tope * (_altoBarras / 2);

    final ancho = (size.width - _izq) / dias.length;
    double x(int i) => _izq + ancho * (i + 0.5);

    if (elegido != null && elegido! < dias.length) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(_izq + ancho * elegido!, _arriba - 6, ancho, _altoBarras + 12),
          const Radius.circular(4),
        ),
        Paint()..color = Colors.white.withValues(alpha: 0.06),
      );
    }

    final guia = Paint()
      ..color = Colors.white.withValues(alpha: 0.06)
      ..strokeWidth = 1;
    for (final a in [tope, -tope]) {
      canvas.drawLine(Offset(_izq, y(a)), Offset(size.width, y(a)), guia);
      _texto(canvas, '${a > 0 ? '+' : '−'}${a.abs().round()}°', Offset(_izq - 4, y(a)), kTextoTenue, 10, derecha: true);
    }
    // La línea de lo normal, más marcada que las guías.
    canvas.drawLine(
      Offset(_izq, cero),
      Offset(size.width, cero),
      Paint()
        ..color = kTextoTenue.withValues(alpha: 0.5)
        ..strokeWidth = 1,
    );
    _texto(canvas, '0', Offset(_izq - 4, cero), kTextoTenue, 10, derecha: true);

    // Rótulos solo en los dos días más extremos.
    int? masCalido, masFresco;
    for (var i = 0; i < dias.length; i++) {
      final a = dias[i].anomalia;
      if (a == null) continue;
      if (a > 0 && (masCalido == null || a > dias[masCalido].anomalia!)) masCalido = i;
      if (a < 0 && (masFresco == null || a < dias[masFresco].anomalia!)) masFresco = i;
    }

    final barra = math.min(18.0, ancho * 0.6);
    for (var i = 0; i < dias.length; i++) {
      final d = dias[i];
      final cx = x(i);
      final a = d.anomalia;

      if (a == null) {
        // Sin dato o sin normal: un hueco visible, nada se inventa.
        final hueco = Paint()
          ..color = kTextoTenue.withValues(alpha: 0.35)
          ..strokeWidth = 1;
        for (var py = cero - 10; py < cero + 10; py += 5) {
          canvas.drawLine(Offset(cx, py), Offset(cx, py + 2), hueco);
        }
      } else {
        final tono = tonoClase(d.claseEfectiva).withValues(alpha: d.extremos == 'turnos' ? 0.55 : 1);
        final extremo = y(a);
        final rect = Rect.fromLTRB(cx - barra / 2, math.min(cero, extremo), cx + barra / 2, math.max(cero, extremo));
        // Esquinas redondeadas solo en la punta del dato; la base queda pegada al 0.
        const r = Radius.circular(4);
        canvas.drawRRect(
          a >= 0
              ? RRect.fromRectAndCorners(rect, topLeft: r, topRight: r)
              : RRect.fromRectAndCorners(rect, bottomLeft: r, bottomRight: r),
          Paint()..color = tono,
        );
        if (i == masCalido || i == masFresco) {
          _texto(canvas, anomaliaConSigno(a), Offset(cx, a >= 0 ? extremo - 8 : extremo + 8), kTexto, 10);
        }
      }

      if (dias.length <= 16 || i.isEven) {
        final dia = d.fecha.length >= 10 ? d.fecha.substring(8, 10) : d.fecha;
        _texto(canvas, dia, Offset(cx, _yEtiquetas), i == elegido ? kTexto : kTextoTenue, 9.5);
      }
    }
  }

  @override
  bool shouldRepaint(AnomaliaDiariaPainter old) => old.dias != dias || old.elegido != elegido;
}
