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

/// Fuerza del viento: un solo tono, de tenue (débil) a claro (temporal).
/// Rampa ordinal validada sobre kTarjeta (luminosidad monótona, pasos
/// visibles); el paso más tenue aún se despega del fondo.
const kVientoClases = [Color(0xFF1E6B78), Color(0xFF2E9AAA), Color(0xFF6CC9D4), Color(0xFFC2EEF2)];
const kVientoNombres = ['débil', 'moderado', 'fuerte', 'temporal'];
const kVientoRangos = ['menos de 20 km/h', '20 a 38 km/h', '39 a 61 km/h', '62 km/h o más'];

/// Las horas de sol directo, sobre la pista gris de las horas de luz.
const kColorSol = Color(0xFFF2B33D);
const kColorPistaLuz = Color(0xFF2A2A33);

/// La calidad de una noche para mirar el cielo: un solo tono (violeta,
/// nocturno), de apagado (mala) a claro (buena). Rampa ordinal validada sobre
/// kTarjeta.
const kNocheMala = Color(0xFF4A4290);
const kNocheRegular = Color(0xFF7D70D8);
const kNocheBuena = Color(0xFFC4BBFA);

Color tonoNoche(String? calidad) => switch (calidad) {
      'buena' => kNocheBuena,
      'regular' => kNocheRegular,
      'mala' => kNocheMala,
      _ => kColorPistaLuz,
    };

/// Una sola serie en línea (presión, punto de rocío).
const kColorLinea = Color(0xFF6CC9D4);

/// Una categoría del índice UV de la OMS: hasta dónde llega, nombre, color y
/// el consejo de la OMS.
typedef CategoriaUv = ({double hasta, String nombre, Color color, String consejo});

/// La escala de la OMS con sus colores de siempre, aclarados para el fondo
/// oscuro: rojo y naranja se separan también con daltonismo. El amarillo
/// queda más claro que el resto por naturaleza de la escala; por eso cada
/// barra va con su categoría escrita.
const List<CategoriaUv> kCategoriasUv = [
  (hasta: 3, nombre: 'bajo', color: Color(0xFF3FA34D), consejo: 'no hace falta protegerse'),
  (hasta: 6, nombre: 'moderado', color: Color(0xFFEFD33A), consejo: 'sombra al mediodía, sombrero y protector'),
  (hasta: 8, nombre: 'alto', color: Color(0xFFEE7F22), consejo: 'protección necesaria; evitar el sol del mediodía'),
  (hasta: 11, nombre: 'muy alto', color: Color(0xFFDA2F45), consejo: 'protección extra; evitar salir al mediodía'),
  (hasta: double.infinity, nombre: 'extremo', color: Color(0xFF9B6BDF), consejo: 'evitar el sol del mediodía'),
];

/// La categoría de un índice UV: bajo hasta 2, moderado 3–5, alto 6–7, muy
/// alto 8–10 y extremo 11 o más (el índice se redondea).
CategoriaUv categoriaUv(double uv) => kCategoriasUv.firstWhere((c) => uv.round() < c.hasta);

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

/// `2026-11` / `2026-11-03` → `nov`.
String mesCorto(String fecha) {
  final p = fecha.split('-');
  final m = p.length > 1 ? int.tryParse(p[1]) : null;
  return m == null || m < 1 || m > 12 ? fecha : _meses[m - 1];
}

/// Las etiquetas del eje de días: cada día hasta 16, día por medio hasta 31
/// y, con más, el nombre del mes donde empieza (el primero solo si a su mes
/// le quedan 8 días o más, para no pisar al siguiente).
List<String?> etiquetasDias(List<String> fechas) {
  final n = fechas.length;
  String dia(String f) => f.length >= 10 ? f.substring(8, 10) : f;
  if (n <= 31) return [for (var i = 0; i < n; i++) n <= 16 || i.isEven ? dia(fechas[i]) : null];

  final salida = List<String?>.filled(n, null);
  for (var i = 1; i < n; i++) {
    if (mesCorto(fechas[i]) != mesCorto(fechas[i - 1])) salida[i] = mesCorto(fechas[i]);
  }
  final siguiente = salida.indexWhere((e) => e != null);
  if (siguiente < 0 || siguiente >= 8) salida[0] = mesCorto(fechas[0]);
  return salida;
}

/// `2026-11-03` → `3 nov`.
String fechaCorta(String iso) {
  final p = iso.split('-');
  if (p.length != 3) return iso;
  final mes = int.tryParse(p[1]);
  final dia = int.tryParse(p[2]);
  if (mes == null || dia == null || mes < 1 || mes > 12) return iso;
  return '$dia ${_meses[mes - 1]}';
}
