import 'package:flutter/material.dart';

import '../../models/estudio_detalle.dart';
import '../firmamento/tablas.dart';
import 'fase_luna.dart';

const Map<String, ({String nombre, String glifo})> kAstrosNoche = {
  'moon': (nombre: 'Luna', glifo: '☽'),
  'mercury': (nombre: 'Mercurio', glifo: '☿'),
  'venus': (nombre: 'Venus', glifo: '♀'),
  'mars': (nombre: 'Marte', glifo: '♂'),
  'jupiter': (nombre: 'Júpiter', glifo: '♃'),
  'saturn': (nombre: 'Saturno', glifo: '♄'),
};

/// La altura en palabras: 0° es el horizonte y 90°, sobre la cabeza.
String alturaEnPalabras(int grados) {
  if (grados < 15) return 'bajo, cerca del horizonte';
  if (grados < 45) return 'a media altura';
  if (grados < 75) return 'alto';
  return 'casi sobre tu cabeza';
}

/// `Luna creciente`, `Luna llena`, `Luna cuarto menguante`.
String nombreFase(String fase) =>
    fase.isEmpty ? 'Luna' : (fase.startsWith('Luna') ? fase : 'Luna ${fase.toLowerCase()}');

/// Un cuerpo de esta noche en una línea: dónde está y hasta cuándo, o cuándo sale.
String lineaAstro(AstroEstaNoche a) {
  final nombre = kAstrosNoche[a.clave]?.nombre ?? a.clave;
  if (a.visible && a.altura != null) {
    return [
      '$nombre · al ${a.rumbo ?? '—'}, ${alturaEnPalabras(a.altura!)} (${a.altura}°)',
      if (a.sePone != null) 'se pone a las ${a.sePone}',
    ].join(' · ');
  }
  return a.sale == null ? '$nombre · no sale esta noche' : '$nombre · sale a las ${a.sale}';
}

/// Lo que se ve esta noche: la Luna primero y después los planetas.
class EstaNocheVista extends StatelessWidget {
  const EstaNocheVista({super.key, required this.noche, this.sur = false});

  final EstaNoche noche;
  final bool sur;

  @override
  Widget build(BuildContext context) {
    final luna = noche.luna;
    final arriba = noche.planetas.where((p) => p.visible).toList();
    final salen = noche.planetas.where((p) => !p.visible).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          noche.ahora
              ? 'Ahora (${noche.hora}), si el cielo está despejado:'
              : 'Al anochecer (${noche.hora}), si el cielo está despejado:',
          style: const TextStyle(color: kTexto, fontSize: 13.5, height: 1.4),
        ),
        const SizedBox(height: 10),
        _Fila(
          icono: FaseLuna(ilum: noche.lunaIlum / 100, creciente: noche.lunaCreciente, sur: sur, radio: 9),
          titulo: '${nombreFase(noche.lunaFase)}, iluminada ${noche.lunaIlum} %',
          detalle: luna.visible && luna.altura != null
              ? 'al ${luna.rumbo ?? '—'}, ${alturaEnPalabras(luna.altura!)} (${luna.altura}°)'
                  '${luna.sePone == null ? '' : ' · se pone a las ${luna.sePone}'}'
              : (luna.sale == null ? 'bajo el horizonte' : 'bajo el horizonte · sale a las ${luna.sale}'),
        ),
        for (final p in arriba) _filaPlaneta(p),
        if (arriba.isEmpty)
          const Padding(
            padding: EdgeInsets.only(top: 4),
            child: Text('Ningún planeta a la vista a esa hora.', style: TextStyle(color: kTextoTenue, fontSize: 12.5)),
          ),
        if (salen.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text('Más tarde${noche.alba == null ? '' : ', antes del alba (${noche.alba})'}:',
              style: const TextStyle(color: kTextoTenue, fontSize: 12)),
          for (final p in salen) _filaPlaneta(p),
        ],
      ],
    );
  }

  Widget _filaPlaneta(AstroEstaNoche p) {
    final a = kAstrosNoche[p.clave];
    final partes = lineaAstro(p).split(' · ');
    return _Fila(
      icono: Text(glifoTexto(a?.glifo ?? '•'), style: const TextStyle(color: kTexto, fontSize: 16)),
      titulo: partes.first,
      detalle: partes.skip(1).join(' · '),
    );
  }
}

class _Fila extends StatelessWidget {
  const _Fila({required this.icono, required this.titulo, required this.detalle});

  final Widget icono;
  final String titulo;
  final String detalle;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(width: 26, child: Center(child: icono)),
            const SizedBox(width: 8),
            Expanded(
              child: Text.rich(
                TextSpan(children: [
                  TextSpan(text: titulo, style: const TextStyle(color: kTexto, fontWeight: FontWeight.bold)),
                  if (detalle.isNotEmpty) TextSpan(text: '\n$detalle', style: const TextStyle(color: kTextoTenue)),
                ]),
                style: const TextStyle(fontSize: 12.5, height: 1.35),
              ),
            ),
          ],
        ),
      );
}
