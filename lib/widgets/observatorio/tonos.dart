import 'package:flutter/material.dart';

import '../../models/estudio_detalle.dart';

// Escala divergente de los estudios: rojo cálido, azul fresco y gris en el
// medio (un punto medio con color se leería como un tercer extremo). Rojo y
// azul pasan la banda de luminosidad y la separación para daltonismo sobre
// kTarjeta; igual van siempre con texto, nunca solo con color.
const kTonoCalido = Color(0xFFF0524F);
const kTonoFresco = Color(0xFF3D8FE0);
const kTonoNormal = Color(0xFF7C8699);

/// La lluvia medida y la normal: la normal es una referencia (gris claro,
/// discontinua y rotulada), no una segunda serie.
const kColorLluvia = Color(0xFF3D8FE0);
const kColorLluviaNormal = Color(0xFFC8CDD6);

/// Cálido, fresco o normal según la anomalía (±1 °C), como la web.
Color tonoAnomalia(double? a) => a == null || a.abs() < 1 ? kTonoNormal : (a > 0 ? kTonoCalido : kTonoFresco);

Color tonoClase(ClaseDia? c) => switch (c) {
      ClaseDia.calido => kTonoCalido,
      ClaseDia.fresco => kTonoFresco,
      _ => kTonoNormal,
    };

/// `+2,3` / `−1,4`.
String anomaliaConSigno(double a) =>
    '${a >= 0 ? '+' : '−'}${a.abs().toStringAsFixed(1).replaceAll('.', ',')}';

/// `3,2`; `—` sin dato.
String numeroEs(double? v, [int dec = 1]) => v == null ? '—' : v.toStringAsFixed(dec).replaceAll('.', ',');

const _meses = ['ene', 'feb', 'mar', 'abr', 'may', 'jun', 'jul', 'ago', 'sep', 'oct', 'nov', 'dic'];

/// `2026-11-03` → `3 nov`.
String fechaCorta(String iso) {
  final p = iso.split('-');
  if (p.length != 3) return iso;
  final mes = int.tryParse(p[1]);
  final dia = int.tryParse(p[2]);
  if (mes == null || dia == null || mes < 1 || mes > 12) return iso;
  return '$dia ${_meses[mes - 1]}';
}
