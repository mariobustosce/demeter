import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../models/estudio_detalle.dart';
import '../firmamento/tablas.dart';
import 'tonos.dart';

/// El climograma: cada mes, arriba la temperatura y abajo la lluvia, sobre
/// el mismo eje de meses. Son dos paneles y no un gráfico con dos escalas:
/// así ninguna se puede leer contra la otra.
///
/// Arriba, la franja gris es lo normal del mes (de la mínima media a la
/// máxima media) y la barra, lo que hubo, en rojo o azul si el mes se apartó
/// más de 1 °C. Abajo, la lluvia del mes y una raya con la normal. Un mes a
/// medias va más tenue. Tocar un mes lo cuenta con palabras.
class Climograma extends StatefulWidget {
  const Climograma({super.key, required this.meses});

  final List<MesEstudio> meses;

  @override
  State<Climograma> createState() => _ClimogramaState();
}

class _ClimogramaState extends State<Climograma> {
  int? _elegido;

  @override
  Widget build(BuildContext context) {
    final meses = widget.meses;
    final elegido = _elegido != null && _elegido! < meses.length ? meses[_elegido!] : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          label: 'Climograma: temperatura y lluvia de cada mes contra lo normal',
          child: LayoutBuilder(
            builder: (context, c) => GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (e) {
                final i = ClimogramaPainter.indiceEn(e.localPosition.dx, c.maxWidth, meses.length);
                setState(() => _elegido = i == _elegido ? null : i);
              },
              child: SizedBox(
                height: ClimogramaPainter.alto,
                width: double.infinity,
                child: CustomPaint(painter: ClimogramaPainter(meses, elegido: _elegido)),
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          elegido == null ? 'Toca un mes para verlo.' : detalleMes(elegido),
          style: TextStyle(color: elegido == null ? kTextoTenue : kTexto, fontSize: 12.5, height: 1.4),
        ),
      ],
    );
  }
}

/// `nov 2026`.
String nombreMes(String mes) => '${mesCorto(mes)} ${mes.split('-').first}';

/// El mes en palabras.
String detalleMes(MesEstudio m) {
  final lineas = <String>[];
  final cabeza = nombreMes(m.mes);
  if (m.tmax != null && m.tmin != null) {
    final normal = m.normal == null ? '' : ' (normal ${numeroEs(m.normal!.$1)} y ${numeroEs(m.normal!.$2)})';
    final a = m.anomalia;
    lineas.add('$cabeza · máx. media ${numeroEs(m.tmax)} °C · mín. media ${numeroEs(m.tmin)} °C$normal'
        '${a == null ? '' : ' · ${anomaliaConSigno(a)} °C'}');
  } else {
    lineas.add('$cabeza · sin temperatura medida');
  }

  if (m.lluvia != null) {
    final ll = m.lluviaNormal;
    final pct = ll != null && ll >= 1 ? ', el ${(m.lluvia! / ll * 100).round()} % de lo normal (${numeroEs(ll, 0)} mm)' : '';
    lineas.add('Lluvia ${numeroEs(m.lluvia)} mm$pct · '
        '${m.diasLluvia == 1 ? '1 día de lluvia' : '${m.diasLluvia} días de lluvia'}');
  }

  final raros = [
    if (m.calidos > 0) m.calidos == 1 ? '1 día inusualmente cálido' : '${m.calidos} días inusualmente cálidos',
    if (m.frescos > 0) m.frescos == 1 ? '1 día inusualmente fresco' : '${m.frescos} días inusualmente frescos',
  ];
  if (raros.isNotEmpty) lineas.add(raros.join(' · '));
  if (m.incompleto) lineas.add('Mes a medias: ${m.diasConDato} de ${m.diasDelMes} días con temperatura.');
  return lineas.join('\n');
}

/// Los meses en una o dos frases: cuántos se apartaron de lo normal y cómo
/// fue la lluvia en total.
String lecturaMeses(List<MesEstudio> meses) {
  final conT = meses.where((m) => m.anomalia != null).toList();
  final frases = <String>[];

  if (conT.isNotEmpty) {
    final calidos = conT.where((m) => m.anomalia! >= 1).length;
    final frescos = conT.where((m) => m.anomalia! <= -1).length;
    final extremo = conT.reduce((a, b) => b.anomalia!.abs() > a.anomalia!.abs() ? b : a);

    if (conT.length == 1) {
      final a = extremo.anomalia!;
      frases.add(a.abs() < 1
          ? 'El mes estuvo cerca de lo normal (${anomaliaConSigno(a)} °C).'
          : 'El mes fue más ${a > 0 ? 'cálido' : 'fresco'} de lo normal (${anomaliaConSigno(a)} °C).');
    } else if (calidos == 0 && frescos == 0) {
      frases.add('Los ${conT.length} meses estuvieron cerca de lo normal, a menos de 1 °C.');
    } else {
      final partes = [
        if (calidos > 0) calidos == 1 ? '1 más cálido' : '$calidos más cálidos',
        if (frescos > 0) frescos == 1 ? '1 más fresco' : '$frescos más frescos',
      ];
      frases.add('De los ${conT.length} meses, ${partes.join(' y ')} de lo normal (más de 1 °C). '
          'El que más se apartó: ${nombreMes(extremo.mes)}, ${anomaliaConSigno(extremo.anomalia!)} °C.');
    }
  }

  final conLluvia = meses.where((m) => m.lluvia != null).toList();
  if (conLluvia.isNotEmpty) {
    final mm = conLluvia.fold<double>(0, (s, m) => s + m.lluvia!);
    final normales = conLluvia.map((m) => m.lluviaNormal).toList();
    final normal = normales.contains(null) ? null : normales.fold<double>(0, (s, v) => s + v!);
    frases.add(normal != null && normal >= 1
        ? 'Llovió ${numeroEs(mm, 0)} mm, el ${(mm / normal * 100).round()} % de lo normal (${numeroEs(normal, 0)} mm).'
        : 'Llovió ${numeroEs(mm, 0)} mm.');
  }
  return frases.join(' ');
}

class ClimogramaPainter extends CustomPainter {
  ClimogramaPainter(this.meses, {this.elegido});

  final List<MesEstudio> meses;
  final int? elegido;

  static const double alto = 270;
  static const double _izq = 34;
  static const double _arribaT = 12;
  static const double _altoT = 130;
  static const double _arribaL = _arribaT + _altoT + 22;
  static const double _altoL = 78;
  static const double _yEtiquetas = _arribaL + _altoL + 13;

  static int? indiceEn(double dx, double ancho, int n) {
    if (n == 0 || dx < _izq) return null;
    final i = ((dx - _izq) / ((ancho - _izq) / n)).floor();
    return i >= 0 && i < n ? i : null;
  }

  void _texto(Canvas c, String t, Offset pos, Color color, double fs, {bool derecha = false, bool izquierda = false}) {
    final tp = TextPainter(
      text: TextSpan(text: t, style: TextStyle(color: color, fontSize: fs, height: 1)),
      textDirection: TextDirection.ltr,
    )..layout();
    final dx = derecha ? pos.dx - tp.width : (izquierda ? pos.dx : pos.dx - tp.width / 2);
    tp.paint(c, Offset(dx, pos.dy - tp.height / 2));
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (meses.isEmpty) return;
    final ancho = (size.width - _izq) / meses.length;
    double cx(int i) => _izq + ancho * (i + 0.5);
    final guia = Paint()
      ..color = Colors.white.withValues(alpha: 0.06)
      ..strokeWidth = 1;

    if (elegido != null && elegido! < meses.length) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(_izq + ancho * elegido!, 0, ancho, _arribaL + _altoL + 4), const Radius.circular(4)),
        Paint()..color = Colors.white.withValues(alpha: 0.06),
      );
    }

    // ── Temperatura ──
    final valores = [
      for (final m in meses) ...[?m.tmax, ?m.tmin, ?m.normal?.$1, ?m.normal?.$2],
    ];
    if (valores.isNotEmpty) {
      var lo = (valores.reduce(math.min) - 2).floorToDouble();
      var hi = (valores.reduce(math.max) + 2).ceilToDouble();
      if (hi - lo < 10) {
        final medio = (hi + lo) / 2;
        lo = (medio - 5).floorToDouble();
        hi = lo + 10;
      }
      double y(double t) => _arribaT + (hi - t) / (hi - lo) * _altoT;

      final paso = (hi - lo) > 24 ? 10.0 : 5.0;
      for (var t = (lo / paso).ceil() * paso; t <= hi; t += paso) {
        canvas.drawLine(Offset(_izq, y(t)), Offset(size.width, y(t)), guia);
        _texto(canvas, '${t.round()}°', Offset(_izq - 4, y(t)), kTextoTenue, 10, derecha: true);
      }

      final franja = math.min(28.0, ancho * 0.7);
      final barra = math.min(12.0, ancho * 0.36);
      for (var i = 0; i < meses.length; i++) {
        final m = meses[i];
        if (m.normal case final n?) {
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTRB(cx(i) - franja / 2, y(n.$1), cx(i) + franja / 2, y(n.$2)),
              const Radius.circular(3),
            ),
            Paint()..color = Colors.white.withValues(alpha: 0.09),
          );
        }
        if (m.tmax != null && m.tmin != null) {
          final tono = tonoAnomalia(m.anomalia).withValues(alpha: m.incompleto ? 0.55 : 1);
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTRB(cx(i) - barra / 2, y(m.tmax!), cx(i) + barra / 2, math.max(y(m.tmin!), y(m.tmax!) + 2)),
              const Radius.circular(4),
            ),
            Paint()..color = tono,
          );
        }
      }
    }

    // ── Lluvia ──
    final mayor = meses.fold<double>(0, (t, m) => math.max(t, math.max(m.lluvia ?? 0, m.lluviaNormal ?? 0)));
    final tope = _redondo(math.max(10.0, mayor * 1.1));
    final base = _arribaL + _altoL;
    double yl(double mm) => base - mm / tope * _altoL;
    for (final mm in [0.0, tope]) {
      canvas.drawLine(Offset(_izq, yl(mm)), Offset(size.width, yl(mm)), guia);
      _texto(canvas, numeroEs(mm, 0), Offset(_izq - 4, yl(mm)), kTextoTenue, 10, derecha: true);
    }
    _texto(canvas, 'mm', Offset(_izq - 4, _arribaL - 9), kTextoTenue, 9, derecha: true);

    final barraL = math.min(18.0, ancho * 0.55);
    final raya = math.min(26.0, ancho * 0.8);
    for (var i = 0; i < meses.length; i++) {
      final m = meses[i];
      if (m.lluvia case final mm? when mm > 0) {
        const r = Radius.circular(4);
        canvas.drawRRect(
          RRect.fromRectAndCorners(Rect.fromLTRB(cx(i) - barraL / 2, yl(mm), cx(i) + barraL / 2, base), topLeft: r, topRight: r),
          Paint()..color = kColorLluvia.withValues(alpha: m.incompleto ? 0.55 : 1),
        );
      }
      if (m.lluviaNormal case final n?) {
        // La normal: una raya clara con un borde del fondo, para que se lea sobre la barra.
        canvas.drawLine(Offset(cx(i) - raya / 2, yl(n)), Offset(cx(i) + raya / 2, yl(n)), Paint()
          ..color = kTarjeta
          ..strokeWidth = 4);
        canvas.drawLine(Offset(cx(i) - raya / 2, yl(n)), Offset(cx(i) + raya / 2, yl(n)), Paint()
          ..color = kColorLluviaNormal
          ..strokeWidth = 2);
      }

      // El año bajo el primer mes y bajo cada enero.
      final mes = mesCorto(m.mes);
      final anio = i == 0 || m.mes.endsWith('-01') ? m.mes.split('-').first : null;
      _texto(canvas, mes, Offset(cx(i), _yEtiquetas), i == elegido ? kTexto : kTextoTenue, 9.5);
      if (anio != null && ancho >= 22) _texto(canvas, anio, Offset(cx(i), _yEtiquetas + 11), kTextoTenue, 8.5);
    }
  }

  static double _redondo(double v) {
    for (final p in [10, 20, 50, 100, 200, 500, 1000]) {
      if (v <= p * 5) return (v / p).ceil() * p.toDouble();
    }
    return v.ceilToDouble();
  }

  @override
  bool shouldRepaint(ClimogramaPainter old) => old.meses != meses || old.elegido != elegido;
}
