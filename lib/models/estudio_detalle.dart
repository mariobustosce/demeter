import 'package:flutter/foundation.dart';

/// Cómo fue un día para la época.
enum ClaseDia { calido, fresco, normal }

/// Un día del resumen (`dias[]`): rango del día y su normal climatológica.
/// Los campos nuevos (extremos reales, percentiles, lluvia normal) faltan
/// si el servidor es anterior: todo cae a lo de antes.
@immutable
class DiaEstudio {
  const DiaEstudio({
    required this.fecha,
    this.n = 0,
    this.extremos,
    this.tmax,
    this.tmaxHora,
    this.tmin,
    this.tminHora,
    this.lluvia,
    this.lluviaAprox = false,
    this.lluviaIncompleta = false,
    this.lluviaNormal,
    this.normal,
    this.anomalia,
    this.clase,
    this.extremoMax,
    this.extremoMin,
    this.uv,
    this.rafaga,
    this.solHoras,
  });

  /// `AAAA-MM-DD`.
  final String fecha;

  /// Turnos con clima ese día.
  final int n;

  /// `dia`: extremos de las 24 horas; `turnos`: de las 4 fotos (orientativo).
  final String? extremos;
  final double? tmax;
  final String? tmaxHora;
  final double? tmin;
  final String? tminHora;
  final double? lluvia;
  final bool lluviaAprox;

  /// Día terminado al que le faltaron fotos: su lluvia se queda corta.
  final bool lluviaIncompleta;

  /// Lluvia media de esa fecha (mm), según la normal.
  final double? lluviaNormal;

  /// `(máx, mín)` normales, o `null` mientras se calcula.
  final (double, double)? normal;

  /// °C sobre (+) o bajo (−) la normal; `null` con menos de 3 turnos.
  final double? anomalia;

  /// La del servidor; sin ella, de la anomalía (±1 °C).
  final ClaseDia? clase;

  /// `alto` / `bajo` / `normal` contra los percentiles 10 y 90 de la fecha.
  final String? extremoMax;
  final String? extremoMin;

  /// Índice UV máximo previsto para el día.
  final double? uv;

  /// Ráfaga máxima (km/h): del registro diario o, sin él, la mayor de las fotos.
  final double? rafaga;

  /// Horas de sol directo (insolación, como la mide la OMM), del registro diario.
  final double? solHoras;

  bool get conDatos => tmax != null && tmin != null;

  /// Extremos de las 24 horas, no de 4 fotos.
  bool get extremosReales => extremos == 'dia';

  /// «Inusual» con respaldo: juzgado contra los percentiles de la normal.
  bool get porPercentiles => extremoMax != null || extremoMin != null;

  /// Cálido, fresco o normal; `null` sin con qué compararlo.
  ClaseDia? get claseEfectiva {
    if (clase != null) return clase;
    final a = anomalia;
    if (a == null) return null;
    return a.abs() < 1 ? ClaseDia.normal : (a > 0 ? ClaseDia.calido : ClaseDia.fresco);
  }

  static DiaEstudio? fromJson(Object? json) {
    if (json is! Map || json['fecha'] is! String) return null;
    final nor = json['normal'];
    final a = nor is List && nor.length == 2 ? _d(nor[0]) : null;
    final b = nor is List && nor.length == 2 ? _d(nor[1]) : null;
    return DiaEstudio(
      fecha: json['fecha'] as String,
      n: _i(json['n']) ?? 0,
      extremos: _s(json['extremos']),
      tmax: _d(json['tmax']),
      tmaxHora: _s(json['tmax_hora']),
      tmin: _d(json['tmin']),
      tminHora: _s(json['tmin_hora']),
      lluvia: _d(json['lluvia']),
      lluviaAprox: json['lluvia_aprox'] == true,
      lluviaIncompleta: json['lluvia_incompleta'] == true,
      lluviaNormal: _d(json['lluvia_normal']),
      normal: a != null && b != null ? (a, b) : null,
      anomalia: _d(json['anomalia']),
      clase: switch (json['clase']) {
        'calido' => ClaseDia.calido,
        'fresco' => ClaseDia.fresco,
        'normal' => ClaseDia.normal,
        _ => null,
      },
      extremoMax: _s(json['extremo_max']),
      extremoMin: _s(json['extremo_min']),
      uv: _d(json['uv']),
      rafaga: _d(json['rafaga']),
      solHoras: _d(json['sol_horas']),
    );
  }
}

/// El Sol de un día (`cielo.sol[]`): horas locales `HH:MM`.
@immutable
class SolDia {
  const SolDia({required this.fecha, this.sal, this.pue, this.mediodia, this.horasLuz = 0, this.altura});

  final String fecha;

  /// `null` con sol de medianoche o noche polar.
  final String? sal;
  final String? pue;
  final String? mediodia;

  /// De la salida a la puesta civiles.
  final double horasLuz;

  /// Altura del Sol al mediodía (°).
  final double? altura;

  static SolDia? fromJson(Object? json) {
    if (json is! Map || json['fecha'] is! String) return null;
    return SolDia(
      fecha: json['fecha'] as String,
      sal: _s(json['sal']),
      pue: _s(json['pue']),
      mediodia: _s(json['mediodia']),
      horasLuz: _d(json['horas_luz']) ?? 0,
      altura: _d(json['altura']),
    );
  }
}

/// Una noche pasada (`cielo.noches[]`): la que empieza en `fecha`.
@immutable
class NocheEstudio {
  const NocheEstudio({
    required this.fecha,
    this.desde,
    this.hasta,
    this.oscuridad = 0,
    this.lunaIlum,
    this.lunaHoras,
    this.luzLuna,
    this.nubes,
    this.calidad,
  });

  final String fecha;

  /// La noche cerrada (Sol bajo −18°).
  final String? desde;
  final String? hasta;
  final double oscuridad;

  /// Fracción iluminada (0–1).
  final double? lunaIlum;

  /// Horas de la noche cerrada con la Luna arriba.
  final double? lunaHoras;

  /// 0 cielo oscuro, 1 Luna llena toda la noche.
  final double? luzLuna;

  /// Nubosidad (%) de la foto de la 01 h.
  final double? nubes;

  /// `buena`, `regular`, `mala` o `null` sin nubes medidas.
  final String? calidad;

  static NocheEstudio? fromJson(Object? json) {
    if (json is! Map || json['fecha'] is! String) return null;
    return NocheEstudio(
      fecha: json['fecha'] as String,
      desde: _s(json['desde']),
      hasta: _s(json['hasta']),
      oscuridad: _d(json['oscuridad']) ?? 0,
      lunaIlum: _d(json['luna_ilum']),
      lunaHoras: _d(json['luna_horas']),
      luzLuna: _d(json['luz_luna']),
      nubes: _d(json['nubes']),
      calidad: _s(json['calidad']),
    );
  }
}

/// Un cuerpo de esta noche: arriba (`visible`, con altura y rumbo) o por salir.
@immutable
class AstroEstaNoche {
  const AstroEstaNoche({
    required this.clave,
    this.visible = false,
    this.altura,
    this.rumbo,
    this.sePone,
    this.sale,
  });

  final String clave;
  final bool visible;
  final int? altura;
  final String? rumbo;
  final String? sePone;
  final String? sale;

  static AstroEstaNoche fromMap(String clave, Map json) => AstroEstaNoche(
        clave: clave,
        visible: json['visible'] == true || json['arriba'] == true,
        altura: _i(json['altura']),
        rumbo: _s(json['rumbo']),
        sePone: _s(json['se_pone']),
        sale: _s(json['sale']),
      );
}

/// `cielo.esta_noche`.
@immutable
class EstaNoche {
  const EstaNoche({
    required this.hora,
    this.ahora = false,
    this.alba,
    required this.luna,
    this.lunaFase = '',
    this.lunaIlum = 0,
    this.lunaCreciente = true,
    this.planetas = const [],
  });

  /// Ahora si ya está oscuro; si no, cuando termina el crepúsculo náutico.
  final String hora;
  final bool ahora;
  final String? alba;
  final AstroEstaNoche luna;
  final String lunaFase;

  /// % iluminado.
  final int lunaIlum;
  final bool lunaCreciente;
  final List<AstroEstaNoche> planetas;

  static EstaNoche? fromJson(Object? json) {
    if (json is! Map || json['hora'] is! String || json['luna'] is! Map) return null;
    final luna = json['luna'] as Map;
    return EstaNoche(
      hora: json['hora'] as String,
      ahora: json['ahora'] == true,
      alba: _s(json['alba']),
      luna: AstroEstaNoche.fromMap('moon', luna),
      lunaFase: _s(luna['fase']) ?? '',
      lunaIlum: _i(luna['ilum']) ?? 0,
      lunaCreciente: luna['creciente'] != false,
      planetas: [
        if (json['planetas'] is List)
          for (final p in json['planetas'] as List)
            if (p is Map && p['clave'] is String) AstroEstaNoche.fromMap(p['clave'] as String, p),
      ],
    );
  }
}

/// `cielo`: el Sol de cada día, las noches pasadas y esta noche.
@immutable
class CieloEstudio {
  const CieloEstudio({this.sol = const [], this.noches, this.estaNoche});

  final List<SolDia> sol;

  /// Solo con 14 y 30 días.
  final List<NocheEstudio>? noches;
  final EstaNoche? estaNoche;

  static CieloEstudio? fromJson(Object? json) {
    if (json is! Map) return null;
    return CieloEstudio(
      sol: [
        if (json['sol'] is List)
          for (final s in json['sol'] as List) ?SolDia.fromJson(s),
      ],
      noches: json['noches'] is List
          ? [for (final n in json['noches'] as List) ?NocheEstudio.fromJson(n)]
          : null,
      estaNoche: EstaNoche.fromJson(json['esta_noche']),
    );
  }
}

/// Un mes del climograma (`meses[]`, con 90 y 365 días): medias de máximas y
/// mínimas, lluvia total y sus normales sobre los mismos días con dato.
@immutable
class MesEstudio {
  const MesEstudio({
    required this.mes,
    this.dias = 0,
    this.diasConDato = 0,
    this.tmax,
    this.tmin,
    this.normal,
    this.anomalia,
    this.lluvia,
    this.diasLluvia = 0,
    this.lluviaNormal,
    this.calidos = 0,
    this.frescos = 0,
  });

  /// `AAAA-MM`.
  final String mes;

  /// Días del mes dentro de la ventana y cuántos tuvieron temperatura.
  final int dias;
  final int diasConDato;
  final double? tmax;
  final double? tmin;

  /// `(máx, mín)` normales del mes.
  final (double, double)? normal;
  final double? anomalia;
  final double? lluvia;
  final int diasLluvia;
  final double? lluviaNormal;

  /// Días inusualmente cálidos y frescos (percentiles).
  final int calidos;
  final int frescos;

  bool get conDatos => diasConDato > 0 || lluvia != null;

  /// Al mes le faltan días (el primero o el de hoy, o fotos perdidas).
  bool get incompleto => diasConDato < diasDelMes;

  int get diasDelMes {
    final p = mes.split('-');
    final a = int.tryParse(p.first), m = p.length > 1 ? int.tryParse(p[1]) : null;
    return a == null || m == null ? dias : DateTime(a, m + 1, 0).day;
  }

  static MesEstudio? fromJson(Object? json) {
    if (json is! Map || json['mes'] is! String) return null;
    final nor = json['normal'];
    final a = nor is List && nor.length == 2 ? _d(nor[0]) : null;
    final b = nor is List && nor.length == 2 ? _d(nor[1]) : null;
    return MesEstudio(
      mes: json['mes'] as String,
      dias: _i(json['dias']) ?? 0,
      diasConDato: _i(json['dias_con_dato']) ?? 0,
      tmax: _d(json['tmax']),
      tmin: _d(json['tmin']),
      normal: a != null && b != null ? (a, b) : null,
      anomalia: _d(json['anomalia']),
      lluvia: _d(json['lluvia']),
      diasLluvia: _i(json['dias_lluvia']) ?? 0,
      lluviaNormal: _d(json['lluvia_normal']),
      calidos: _i(json['calidos']) ?? 0,
      frescos: _i(json['frescos']) ?? 0,
    );
  }
}

/// Un rumbo de la rosa: fotos por clase de Beaufort.
@immutable
class SectorViento {
  const SectorViento({
    required this.rumbo,
    required this.grados,
    this.debil = 0,
    this.moderado = 0,
    this.fuerte = 0,
    this.temporal = 0,
  });

  /// `N`, `NE`… de donde viene el viento.
  final String rumbo;
  final double grados;

  /// < 20 km/h · 20–38 · 39–61 · 62 o más.
  final int debil;
  final int moderado;
  final int fuerte;
  final int temporal;

  int get total => debil + moderado + fuerte + temporal;

  /// Las cuatro clases, de la más débil a la más fuerte.
  List<int> get porClase => [debil, moderado, fuerte, temporal];
}

/// `rosa`: las fotos del período por rumbo y fuerza; `calma` (< 2 km/h) aparte.
@immutable
class RosaViento {
  const RosaViento({this.total = 0, this.calma = 0, this.sectores = const []});

  final int total;
  final int calma;
  final List<SectorViento> sectores;

  static RosaViento? fromJson(Object? json) {
    if (json is! Map || json['sectores'] is! List) return null;
    return RosaViento(
      total: _i(json['total']) ?? 0,
      calma: _i(json['calma']) ?? 0,
      sectores: [
        for (final s in json['sectores'] as List)
          if (s is Map)
            SectorViento(
              rumbo: _s(s['rumbo']) ?? '',
              grados: _d(s['grados']) ?? 0,
              debil: _i(s['debil']) ?? 0,
              moderado: _i(s['moderado']) ?? 0,
              fuerte: _i(s['fuerte']) ?? 0,
              temporal: _i(s['temporal']) ?? 0,
            ),
      ],
    );
  }
}

/// Un turno de la ventana (`turnos[]`): la foto, o `null` en cada valor si
/// no la hubo. No se interpola.
@immutable
class TurnoEstudio {
  const TurnoEstudio({
    required this.fecha,
    required this.turno,
    this.hora,
    this.futuro = false,
    this.t,
    this.h,
    this.vv,
    this.vd,
    this.vr,
    this.pr,
    this.td,
  });

  final String fecha;
  final String turno;
  final String? hora;

  /// Todavía no llega (los turnos de hoy que faltan).
  final bool futuro;
  final double? t;
  final double? h;
  final double? vv;

  /// De dónde viene el viento, en grados (0 = norte).
  final double? vd;
  final double? vr;

  /// Presión a nivel del mar (hPa).
  final double? pr;

  /// Punto de rocío (°C).
  final double? td;

  static TurnoEstudio? fromJson(Object? json) {
    if (json is! Map || json['fecha'] is! String) return null;
    return TurnoEstudio(
      fecha: json['fecha'] as String,
      turno: _s(json['turno']) ?? '',
      hora: _s(json['hora']),
      futuro: json['futuro'] == true,
      t: _d(json['t']),
      h: _d(json['h']),
      vv: _d(json['vv']),
      vd: _d(json['vd']),
      vr: _d(json['vr']),
      pr: _d(json['pr']),
      td: _d(json['td']),
    );
  }
}

/// `GET /api/estudios/{id}/resumen`: los últimos 14 días.
@immutable
class ResumenEstudio {
  const ResumenEstudio({
    this.diasVentana = 14,
    this.hayClima = false,
    this.cobertura,
    this.hayNormal = false,
    this.normalDesde,
    this.normalHasta,
    this.max,
    this.min,
    this.lluvia,
    this.presion,
    this.resumen = '',
    this.umbralLluvia = 1.0,
    this.dias = const [],
    this.rosa,
    this.turnos = const [],
    this.cielo,
    this.meses,
  });

  final int diasVentana;
  final bool hayClima;
  final ({int n, int total, num pct})? cobertura;
  final bool hayNormal;

  /// Años de la normal (1991–2020; las viejas, 10 años recientes).
  final int? normalDesde;
  final int? normalHasta;

  /// `fecha` es una etiqueta lista para mostrar.
  final ({double v, String fecha})? max;
  final ({double v, String fecha})? min;

  /// `normal`: la de los mismos días con dato; `pct` null si es menor de 1 mm.
  final ({double mm, int dias, bool aprox, bool incompleta, double? normal, int? pct})? lluvia;

  /// Un día de lluvia tiene esto o más (mm); menos es llovizna.
  final double umbralLluvia;

  /// `dir`: `sube`, `baja` o `estable`.
  final ({double delta, String dir, double? hpa})? presion;

  /// Texto listo del servidor: se muestra tal cual.
  final String resumen;
  final List<DiaEstudio> dias;

  /// `null` en servidores anteriores.
  final RosaViento? rosa;

  /// Las fotos una a una (solo con 14 y 30 días; vacío si no vienen).
  final List<TurnoEstudio> turnos;

  /// `null` en servidores anteriores.
  final CieloEstudio? cielo;

  /// Solo con 90 y 365 días: el agregado de cada mes.
  final List<MesEstudio>? meses;

  /// Ventana larga: se lee por meses, no día a día.
  bool get porMeses => meses != null;

  /// Los días desde el primero con algún dato: los de antes de que empezara
  /// el estudio no son huecos, es que todavía no se miraba.
  List<DiaEstudio> get diasDelEstudio {
    final i = dias.indexWhere((d) => d.n > 0 || d.tmax != null || d.lluvia != null);
    return i <= 0 ? dias : dias.sublist(i);
  }

  /// Los meses con algún dato, por lo mismo.
  List<MesEstudio> get mesesDelEstudio {
    final m = meses ?? const <MesEstudio>[];
    final i = m.indexWhere((x) => x.conDatos);
    return i < 0 ? const [] : m.sublist(i);
  }

  /// Anomalía media del período; como el servidor, con 3 días o más.
  double? get anomaliaMedia {
    final a = [for (final d in dias) ?d.anomalia];
    return a.length < 3 ? null : a.reduce((x, y) => x + y) / a.length;
  }

  /// Días juzgados contra los percentiles que salieron cálidos o frescos.
  int inusuales(ClaseDia clase) => dias.where((d) => d.porPercentiles && d.clase == clase).length;

  factory ResumenEstudio.fromJson(Object? json) {
    if (json is! Map) return const ResumenEstudio();
    final cob = json['cobertura'];
    final nor = json['normal'];
    final k = json['kpis'] is Map ? json['kpis'] as Map : const {};
    ({double v, String fecha})? extremo(Object? e) => e is Map && _d(e['v']) != null
        ? (v: _d(e['v'])!, fecha: e['fecha'] is String ? e['fecha'] as String : '')
        : null;
    final ll = k['lluvia'];
    final pr = k['presion'];
    return ResumenEstudio(
      diasVentana: _i(json['dias_ventana']) ?? 14,
      hayClima: json['hay_clima'] == true,
      cobertura: cob is Map
          ? (n: _i(cob['n']) ?? 0, total: _i(cob['total']) ?? 0, pct: (cob['pct'] is num ? cob['pct'] as num : 0))
          : null,
      hayNormal: nor is Map,
      normalDesde: nor is Map ? _i(nor['desde']) : null,
      normalHasta: nor is Map ? _i(nor['hasta']) : null,
      max: extremo(k['max']),
      min: extremo(k['min']),
      lluvia: ll is Map
          ? (
              mm: _d(ll['mm']) ?? 0,
              dias: _i(ll['dias']) ?? 0,
              aprox: ll['aprox'] == true,
              incompleta: ll['incompleta'] == true,
              normal: _d(ll['normal']),
              pct: _i(ll['pct']),
            )
          : null,
      umbralLluvia: _d(json['umbral_lluvia']) ?? 1.0,
      presion: pr is Map && _d(pr['delta']) != null
          ? (delta: _d(pr['delta'])!, dir: pr['dir'] is String ? pr['dir'] as String : 'estable', hpa: _d(pr['hpa']))
          : null,
      resumen: json['resumen'] is String ? json['resumen'] as String : '',
      dias: [
        if (json['dias'] is List)
          for (final d in json['dias'] as List) ?DiaEstudio.fromJson(d),
      ],
      rosa: RosaViento.fromJson(json['rosa']),
      turnos: [
        if (json['turnos'] is List)
          for (final t in json['turnos'] as List) ?TurnoEstudio.fromJson(t),
      ],
      cielo: CieloEstudio.fromJson(json['cielo']),
      meses: json['meses'] is List
          ? [for (final m in json['meses'] as List) ?MesEstudio.fromJson(m)]
          : null,
    );
  }
}

/// El clima compacto de una captura. Las capturas viejas no traen `st`,
/// `vr` ni `p6`.
@immutable
class ClimaCaptura {
  const ClimaCaptura({
    this.t,
    this.h,
    this.vv,
    this.pp,
    this.pr,
    this.wmo,
    this.dia = true,
    this.uv,
    this.st,
    this.vr,
    this.p6,
  });

  final double? t;
  final double? h;
  final double? vv;
  final double? pp;
  final double? pr;
  final int? wmo;
  final bool dia;

  /// Máximo del día (pronóstico): va una vez por día, nunca de noche.
  final double? uv;
  final double? st;
  final double? vr;
  final double? p6;

  static ClimaCaptura? fromJson(Object? json) {
    if (json is! Map) return null;
    return ClimaCaptura(
      t: _d(json['t']),
      h: _d(json['h']),
      vv: _d(json['vv']),
      pp: _d(json['pp']),
      pr: _d(json['pr']),
      wmo: _i(json['wmo']),
      dia: json['dia'] == null || _i(json['dia']) == 1,
      uv: _d(json['uv']),
      st: _d(json['st']),
      vr: _d(json['vr']),
      p6: _d(json['p6']),
    );
  }
}

/// Un cuerpo en el cielo del lugar en una captura.
@immutable
class AstroCaptura {
  const AstroCaptura({required this.signo, this.altura, this.sobreHorizonte = true, this.retrogrado = false});

  final int signo;
  final double? altura;
  final bool sobreHorizonte;
  final bool retrogrado;
}

@immutable
class Captura {
  const Captura({
    required this.fechaLocal,
    required this.turno,
    this.horaLocal,
    this.estacion,
    this.puntoRocio,
    this.clima,
    this.astros = const {},
  });

  /// `AAAA-MM-DD` en la hora del lugar.
  final String fechaLocal;

  /// `manana`, `dia`, `tarde` o `noche`.
  final String turno;
  final String? horaLocal;

  /// `primavera`, `verano`, `otono`, `invierno` o `null`.
  final String? estacion;
  final double? puntoRocio;

  /// `null`: el turno no tiene clima (se muestra con guiones).
  final ClimaCaptura? clima;

  /// Por clave de cuerpo; Plutón y Quirón solo desde noviembre de 2026.
  final Map<String, AstroCaptura> astros;

  static Captura? fromJson(Object? json) {
    if (json is! Map || json['fecha_local'] is! String) return null;
    final astro = json['astro'];
    final cuerpos = astro is Map && astro['cuerpos'] is Map ? astro['cuerpos'] as Map : const {};
    return Captura(
      fechaLocal: json['fecha_local'] as String,
      turno: json['turno'] is String ? json['turno'] as String : '',
      horaLocal: json['hora_local'] is String ? json['hora_local'] as String : null,
      estacion: json['estacion'] is String ? json['estacion'] as String : null,
      puntoRocio: _d(json['punto_rocio']),
      clima: ClimaCaptura.fromJson(json['clima']),
      astros: {
        for (final e in cuerpos.entries)
          if (e.value is Map && _i(e.value['sg']) != null)
            '${e.key}': AstroCaptura(
              signo: _i(e.value['sg'])!,
              altura: _d(e.value['alt']),
              sobreHorizonte: _i(e.value['sh']) != 0,
              retrogrado: _i(e.value['r']) == 1,
            ),
      },
    );
  }
}

/// Una página de `GET /api/estudios/{id}/capturas`, la más reciente primero.
@immutable
class PaginaCapturas {
  const PaginaCapturas({this.capturas = const [], this.pagina = 1, this.ultimaPagina = 1, this.total = 0});

  final List<Captura> capturas;
  final int pagina;
  final int ultimaPagina;
  final int total;

  bool get hayMas => pagina < ultimaPagina;

  factory PaginaCapturas.fromJson(Object? json) {
    if (json is! Map) return const PaginaCapturas();
    final p = json['paginacion'] is Map ? json['paginacion'] as Map : const {};
    return PaginaCapturas(
      capturas: [
        if (json['capturas'] is List)
          for (final c in json['capturas'] as List) ?Captura.fromJson(c),
      ],
      pagina: _i(p['pagina']) ?? 1,
      ultimaPagina: _i(p['ultima_pagina']) ?? 1,
      total: _i(p['total']) ?? 0,
    );
  }
}

int? _i(Object? v) {
  if (v is int) return v;
  if (v is num) return v.toInt();
  if (v is String) return int.tryParse(v);
  return null;
}

String? _s(Object? v) => v is String && v.isNotEmpty ? v : null;

double? _d(Object? v) {
  if (v is num) return v.toDouble();
  if (v is String) return double.tryParse(v);
  return null;
}
