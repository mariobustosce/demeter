import 'package:flutter/material.dart';

import '../models/estudio_detalle.dart';
import '../models/observatorio.dart';
import '../services/api_client.dart';
import '../services/compartir_archivo.dart';
import '../services/observatorio_service.dart';
import '../widgets/firmamento/tablas.dart';
import '../widgets/observatorio/anomalia_diaria.dart';
import '../widgets/observatorio/carrera_lluvia.dart';
import '../widgets/observatorio/climograma.dart';
import '../widgets/observatorio/esta_noche.dart';
import '../widgets/observatorio/luz_y_sol.dart';
import '../widgets/observatorio/meteograma.dart';
import '../widgets/observatorio/noches_observar.dart';
import '../widgets/observatorio/rango_diario.dart';
import '../widgets/observatorio/rosa_vientos.dart';
import '../widgets/observatorio/serie_turnos.dart';
import '../widgets/observatorio/uv_diario.dart';
import '../widgets/observatorio/wmo.dart';

const Map<String, String> _turnos = {
  'manana': 'Mañana',
  'dia': 'Día',
  'tarde': 'Tarde',
  'noche': 'Noche',
};

const Map<String, ({String icono, String nombre})> _estaciones = {
  'primavera': (icono: '🌸', nombre: 'Primavera'),
  'verano': (icono: '☀️', nombre: 'Verano'),
  'otono': (icono: '🍂', nombre: 'Otoño'),
  'invierno': (icono: '❄️', nombre: 'Invierno'),
};

/// Detalle de un Estudio del cielo: cabecera, el resumen de la ventana
/// elegida (14 días a un año), el cielo del lugar y el día a día con sus
/// fotos. Los signos y las retrogradaciones se leen en el Firmamento.
/// Uno en pausa o huérfano se lee igual.
class EstudioDetailScreen extends StatefulWidget {
  const EstudioDetailScreen({
    super.key,
    required this.estudio,
    this.precioDescarga = 0,
    this.service,
    this.compartir = compartirArchivo,
  });

  /// El de la tarjeta: se muestra mientras carga la cabecera completa.
  final Estudio estudio;

  /// De `precios.descarga`; en 0 los botones van sin precio.
  final int precioDescarga;
  final ObservatorioService? service;

  /// Entrega el archivo descargado (por defecto, la hoja de compartir).
  final CompartirArchivo compartir;

  @override
  State<EstudioDetailScreen> createState() => _EstudioDetailScreenState();
}

class _EstudioDetailScreenState extends State<EstudioDetailScreen> {
  late final ObservatorioService _service = widget.service ?? ObservatorioService();

  late Estudio _estudio = widget.estudio;
  ResumenEstudio? _resumen;

  /// La ventana del resumen (14, 30, 90 o 365 días) y si se está pidiendo otra.
  int _ventana = 14;
  bool _cambiandoVentana = false;
  final List<Captura> _capturas = [];

  /// Los días del día a día que el usuario abrió (`AAAA-MM-DD`).
  final Set<String> _diasAbiertos = {};
  PaginaCapturas? _pagina;
  String? _error;
  bool _cargandoMas = false;

  /// `csv` o `json` mientras se descarga (el servidor admite 6 por minuto).
  String? _descargando;

  Future<void> _exportar(String formato) async {
    final etiqueta = formato.toUpperCase();
    final precio = widget.precioDescarga;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xEF0F172A),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text('Descargar $etiqueta', style: const TextStyle(color: kTexto)),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                precio > 0
                    ? 'La descarga $etiqueta cuesta $precio ✨. ¿Descargar?'
                    : 'Se descarga un archivo $etiqueta con todas las capturas. ¿Descargar?',
                style: const TextStyle(color: kTexto, fontSize: 14),
              ),
              const SizedBox(height: 10),
              _Tenue(formato == 'json'
                  ? 'Trae las capturas en claves cortas, el registro de 24 h de cada día y la leyenda de las '
                      'claves dentro del propio archivo.'
                  : 'Una fila por captura, con columnas con nombre: fecha y turno, el clima de la foto, el Sol, '
                      'la Luna y la estación. Se abre en cualquier planilla.'),
              if (formato == 'json')
                Theme(
                  data: Theme.of(ctx).copyWith(dividerColor: Colors.transparent),
                  child: const ExpansionTile(
                    tilePadding: EdgeInsets.zero,
                    childrenPadding: EdgeInsets.only(bottom: 4),
                    iconColor: kTextoTenue,
                    collapsedIconColor: kTextoTenue,
                    title: Text('Claves del JSON', style: TextStyle(color: kCian, fontSize: 13)),
                    children: [_Leyenda()],
                  ),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancelar', style: TextStyle(color: kTextoTenue)),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Descargar', style: TextStyle(color: kCian)),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    setState(() => _descargando = formato);
    try {
      final d = await _service.exportar(widget.estudio.id, formato);
      final nombre = d.nombre ?? 'windowsdemeter-estudio-${widget.estudio.id}.$formato';
      await widget.compartir(d, nombre);
    } on ApiException catch (e) {
      // 422: te falta polvo. No se descuenta nada aquí: el saldo es el del servidor.
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message), backgroundColor: Colors.redAccent),
        );
      }
    } on Exception catch (e) {
      // Falló guardar o compartir: el tipo de error, sin rutas.
      debugPrint('Compartir la descarga falló (${e.runtimeType}).');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No se pudo guardar el archivo.'), backgroundColor: Colors.redAccent),
        );
      }
    } finally {
      if (mounted) setState(() => _descargando = null);
    }
  }

  Widget _archivo() {
    final precio = widget.precioDescarga;
    Widget boton(String formato, String texto) => OutlinedButton.icon(
          onPressed: _descargando == null ? () => _exportar(formato) : null,
          style: OutlinedButton.styleFrom(
            foregroundColor: kCian,
            side: BorderSide(color: kCian.withValues(alpha: 0.3)),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          ),
          icon: _descargando == formato
              ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: kCian))
              : const Icon(Icons.download, size: 18),
          label: Text(precio > 0 ? '$texto · $precio ✨' : texto, style: const TextStyle(fontWeight: FontWeight.bold)),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _Tenue('Todas las capturas en un archivo, para estudiarlas fuera. Cada descarga se cobra aparte.'),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [boton('csv', 'Descargar CSV'), boton('json', 'Descargar JSON')],
        ),
      ],
    );
  }

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    setState(() => _error = null);
    try {
      final id = widget.estudio.id;
      final r = await Future.wait(
          [_service.estudio(id), _service.resumenEstudio(id, dias: _ventana), _service.capturas(id)]);
      if (!mounted) return;
      final pagina = r[2] as PaginaCapturas;
      setState(() {
        _estudio = r[0] as Estudio;
        _resumen = r[1] as ResumenEstudio;
        _ventana = _resumen!.diasVentana;
        _pagina = pagina;
        _capturas
          ..clear()
          ..addAll(pagina.capturas);
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.statusCode == 404 ? 'Ese estudio no existe.' : e.message);
    }
  }

  Future<void> _cargarMas() async {
    final p = _pagina;
    if (p == null || !p.hayMas || _cargandoMas) return;
    setState(() => _cargandoMas = true);
    try {
      final sig = await _service.capturas(widget.estudio.id, pagina: p.pagina + 1);
      if (!mounted) return;
      setState(() {
        _pagina = sig;
        _capturas.addAll(sig.capturas);
      });
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) setState(() => _cargandoMas = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kFondo,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: kTexto,
        title: const Text('Estudio del cielo', style: TextStyle(color: kCian, fontWeight: FontWeight.bold)),
      ),
      body: _resumen == null
          ? (_error == null
              ? const Center(child: CircularProgressIndicator(color: kCian))
              : _Mensaje(texto: _error!, onReintentar: _cargar))
          : RefreshIndicator(
              color: kCian,
              onRefresh: _cargar,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                children: [
                  _cabecera(),
                  _Seccion(titulo: 'Archivo del estudio', child: _archivo()),
                  _selectorVentana(),
                  ..._secciones(_resumen!),
                  _Seccion(
                    titulo: 'Día a día',
                    subtitulo: 'toca un día para ver sus 4 fotos · hora local del lugar',
                    child: _listaCapturas(),
                  ),
                ],
              ),
            ),
    );
  }

  // --- Ventana ------------------------------------------------------------

  static const Map<int, String> _nombresVentana = {14: '14 días', 30: '30 días', 90: '3 meses', 365: '1 año'};

  static String _tituloVentana(int dias) => switch (dias) {
        90 => 'Últimos 3 meses',
        365 => 'Último año',
        _ => 'Últimos $dias días',
      };

  Future<void> _cambiarVentana(int dias) async {
    if (dias == _ventana || _cambiandoVentana) return;
    final antes = _ventana;
    setState(() {
      _ventana = dias;
      _cambiandoVentana = true;
    });
    try {
      final r = await _service.resumenEstudio(widget.estudio.id, dias: dias);
      if (!mounted) return;
      setState(() {
        _resumen = r;
        // Un servidor anterior responde siempre 14 días: el selector lo sigue.
        _ventana = r.diasVentana;
      });
      if (r.diasVentana != dias) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Ver ${_nombresVentana[dias]} llega con la próxima actualización del servidor.')),
        );
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _ventana = antes);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _cambiandoVentana = false);
    }
  }

  Widget _selectorVentana() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final dias in ObservatorioService.ventanas)
                ChoiceChip(
                  label: Text(_nombresVentana[dias] ?? '$dias días'),
                  selected: _ventana == dias,
                  onSelected: _cambiandoVentana ? null : (_) => _cambiarVentana(dias),
                  showCheckmark: false,
                  backgroundColor: kTarjeta,
                  selectedColor: kCian.withValues(alpha: 0.18),
                  side: BorderSide(color: _ventana == dias ? kCian : Colors.white.withValues(alpha: 0.1)),
                  labelStyle: TextStyle(color: _ventana == dias ? kCian : kTextoTenue, fontSize: 13),
                ),
            ],
          ),
          if (_cambiandoVentana)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: LinearProgressIndicator(minHeight: 2, color: kCian, backgroundColor: Colors.transparent),
            ),
        ],
      ),
    );
  }

  /// Las secciones del resumen. Con 14 y 30 días, día a día; con 3 meses y
  /// un año, el climograma reemplaza a las barras de cada día (que no caben)
  /// y lo de cada foto o cada noche no viene.
  List<Widget> _secciones(ResumenEstudio r) {
    final dias = r.diasDelEstudio;
    final desde = dias.isEmpty ? null : dias.first.fecha;
    final sol = [
      for (final s in r.cielo?.sol ?? const <SolDia>[])
        if (desde == null || s.fecha.compareTo(desde) >= 0) s,
    ];
    final meses = r.mesesDelEstudio;

    return [
      _Seccion(titulo: _tituloVentana(r.diasVentana), child: _resumenDe(r)),
      if (r.porMeses && meses.isNotEmpty)
        _Seccion(
          titulo: 'Mes a mes',
          subtitulo: 'temperatura y lluvia de cada mes contra lo normal',
          child: _climograma(meses),
        ),
      if (!r.porMeses && dias.any((d) => d.anomalia != null))
        _Seccion(
          titulo: '¿Más cálido o más fresco que lo normal?',
          subtitulo: 'cada día contra la temperatura normal de su fecha',
          child: _anomalias(dias),
        ),
      if (!r.porMeses && dias.isNotEmpty)
        _Seccion(
          titulo: 'Temperatura de cada día',
          subtitulo: 'de la mínima a la máxima, sobre la franja normal',
          child: _rango(r, dias),
        ),
      if (dias.any((d) => d.lluvia != null))
        _Seccion(
          titulo: 'Lluvia acumulada',
          subtitulo: 'lo que llovió contra lo que suele llover en estas fechas',
          child: _lluvia(dias, r.umbralLluvia),
        ),
      if (r.turnos.any((t) => t.vv != null || t.td != null || t.pr != null))
        _Seccion(
          titulo: 'Meteograma',
          subtitulo: 'lluvia, viento, punto de rocío y presión sobre el mismo eje, foto a foto',
          child: _meteograma(r.turnos, dias),
        ),
      if (r.rosa case final rosa? when rosa.total > 0)
        _Seccion(
          titulo: '¿De dónde vino el viento?',
          subtitulo: 'cada pétalo apunta al rumbo de donde sopla',
          child: _viento(rosa, dias),
        ),
      if (r.turnos.any((t) => t.pr != null))
        _Seccion(titulo: 'Presión', subtitulo: 'a nivel del mar, foto a foto', child: _presion(r.turnos)),
      if (r.turnos.any((t) => t.td != null))
        _Seccion(
          titulo: '¿Qué tan húmedo se sintió?',
          subtitulo: 'el punto de rocío, foto a foto',
          child: _humedad(r.turnos),
        ),
      if (!r.porMeses && dias.any((d) => d.uv != null))
        _Seccion(
          titulo: 'Radiación UV',
          subtitulo: 'el máximo previsto de cada día, con las nubes del pronóstico',
          child: _uv(dias),
        ),
      if (sol.isNotEmpty)
        _Seccion(
          titulo: 'El Sol',
          subtitulo: 'las horas de luz de cada día y cuántas tuvieron sol directo',
          child: _sol(sol, dias),
        ),
      if (r.cielo?.noches case final noches? when noches.isNotEmpty)
        _Seccion(titulo: 'Noches para observar', subtitulo: 'las nubes y la Luna de cada noche', child: _noches(noches)),
      if (r.cielo?.estaNoche case final noche?)
        _Seccion(titulo: 'Esta noche', subtitulo: 'la Luna y los planetas a simple vista', child: _estaNoche(noche)),
    ];
  }

  Widget _climograma(List<MesEstudio> meses) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Lectura(lecturaMeses(meses)),
        const SizedBox(height: 10),
        Climograma(meses: meses),
        const SizedBox(height: 8),
        Wrap(
          spacing: 12,
          runSpacing: 4,
          children: [
            _Leyendita(Colors.white.withValues(alpha: 0.18), 'Temperatura normal del mes'),
            const _Leyendita(kTonoCalido, 'Más de 1 °C sobre lo normal'),
            const _Leyendita(kTonoFresco, 'Más de 1 °C bajo lo normal'),
            const _Leyendita(kTonoNormal, 'Cerca de lo normal'),
            const _Leyendita(kColorLluvia, 'Lluvia del mes'),
            const _Leyendita(kColorLluviaNormal, 'Lluvia normal (raya)'),
          ],
        ),
        const SizedBox(height: 6),
        const _Tenue('Arriba, la barra va de la mínima media a la máxima media del mes; abajo, la lluvia total. '
            'Más tenue: mes a medias (el primero, el actual o con días sin dato).'),
      ],
    );
  }

  // --- Cabecera -----------------------------------------------------------

  Widget _cabecera() {
    final e = _estudio;
    final rango = e.primeraCaptura == null
        ? null
        : '${_fechaIso(e.primeraCaptura!)} – ${_fechaIso(e.ultimaCaptura ?? e.primeraCaptura!)}';
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(e.titulo, style: const TextStyle(color: kTexto, fontSize: 22, fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          Text(
            [
              e.activo ? 'Activo · capturando hasta el ${_fecha(e.expira)}' : 'En pausa',
              ?rango,
              e.capturas == 1 ? '1 captura' : '${e.capturas} capturas',
            ].join(' · '),
            style: const TextStyle(color: kTextoTenue, fontSize: 13),
          ),
          if (!e.activo) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: kAmbar.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: kAmbar.withValues(alpha: 0.4)),
              ),
              child: const Text(
                '⏸️ La captura está en pausa: renueva para reanudar la captura. Todo lo capturado '
                'sigue aquí, legible y descargable.',
                style: TextStyle(color: kTexto, fontSize: 13, height: 1.4),
              ),
            ),
          ],
        ],
      ),
    );
  }

  // --- Resumen de 14 días -------------------------------------------------

  Widget _resumenDe(ResumenEstudio r) {
    final ll = r.lluvia;
    final pr = r.presion;
    final flecha = switch (pr?.dir) { 'sube' => '↑ subiendo', 'baja' => '↓ bajando', _ => '→ estable' };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (r.resumen.isNotEmpty)
          Text(r.resumen, style: const TextStyle(color: kTexto, fontSize: 14, height: 1.4)),
        if (!r.hayClima)
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: _Tenue('Todavía no hay clima capturado en estos días: los gráficos aparecen con la primera captura.'),
          ),
        const SizedBox(height: 12),
        _TarjetaTemperatura(r),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _Kpi('Máxima', r.max == null ? '—' : '${numeroEs(r.max!.v)} °C', r.max?.fecha),
            _Kpi('Mínima', r.min == null ? '—' : '${numeroEs(r.min!.v)} °C', r.min?.fecha),
            _Kpi(
              'Lluvia total',
              ll == null ? '—' : '${ll.aprox ? 'aprox. ' : ''}${numeroEs(ll.mm)} mm',
              ll == null
                  ? null
                  : [
                      if (ll.pct != null) '${ll.pct} % de lo normal (${numeroEs(ll.normal)} mm)',
                      ll.dias == 1 ? '1 día de lluvia' : '${ll.dias} días de lluvia',
                      if (ll.incompleta) 'faltan fotos: puede ser más',
                    ].join('\n'),
            ),
            _Kpi(
              'Presión · 24 h',
              pr == null ? '—' : flecha,
              pr == null
                  ? 'sin datos suficientes'
                  : '${pr.delta >= 0 ? '+' : ''}${numeroEs(pr.delta)} hPa en 24 h'
                      '${pr.hpa == null ? '' : ' · ahora ${pr.hpa!.round()}'}\n${lecturaPresion(pr.delta)}',
            ),
          ],
        ),
        if (r.cobertura case final c?) ...[
          const SizedBox(height: 10),
          _Tenue('${c.n} de ${c.total} turnos con clima (${c.pct} %)'),
        ],
        const SizedBox(height: 4),
        _Tenue('Datos del modelo meteorológico de Open-Meteo para este punto, no de una estación'
            '${r.normalDesde == null ? '' : ' · normal ${r.normalDesde}–${r.normalHasta}'}.'),
      ],
    );
  }

  Widget _anomalias(List<DiaEstudio> dias) {
    final conPercentiles = dias.any((d) => d.porPercentiles);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AnomaliaDiaria(dias: dias),
        const SizedBox(height: 10),
        Wrap(
          spacing: 12,
          runSpacing: 4,
          children: [
            _Leyendita(kTonoCalido, conPercentiles ? 'Inusualmente cálido' : 'Más de 1 °C sobre lo normal'),
            _Leyendita(kTonoFresco, conPercentiles ? 'Inusualmente fresco' : 'Más de 1 °C bajo lo normal'),
            _Leyendita(kTonoNormal, conPercentiles ? 'Dentro de lo habitual' : 'Cerca de lo normal'),
          ],
        ),
        const SizedBox(height: 6),
        _Tenue(conPercentiles
            ? 'Arriba de la línea, más cálido que lo normal; abajo, más fresco. «Inusual» es lo que pasa 1 de cada '
                '10 años en esa fecha.'
            : 'Arriba de la línea, más cálido que lo normal; abajo, más fresco.'),
        if (dias.any((d) => d.extremos == 'turnos'))
          const _Tenue('Más tenue: día medido solo con las 4 fotos, orientativo.'),
      ],
    );
  }

  Widget _lluvia(List<DiaEstudio> dias, double umbral) {
    final conNormal = CarreraLluvia.hayNormal(dias);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CarreraLluvia(dias: dias, umbral: umbral),
        const SizedBox(height: 8),
        Wrap(
          spacing: 12,
          runSpacing: 4,
          children: [
            const _Leyendita(kColorLluvia, 'Lo que llovió'),
            if (conNormal) const _Leyendita(kColorLluviaNormal, 'Lo normal (línea cortada)'),
            // Con meses de días los puntos no se dibujan.
            if (dias.length <= 31)
              _Leyendita(kColorLluvia, 'Día de lluvia (${numeroEs(umbral, 0)} mm o más)', punto: true),
          ],
        ),
        const SizedBox(height: 6),
        _Tenue(conNormal
            ? 'Si la línea azul queda bajo la normal, faltó agua; si la pasa, llovió más de lo habitual.'
            : 'La lluvia normal del lugar aún no está: por ahora solo se ve lo que llovió.'),
        if (dias.any((d) => d.lluviaAprox))
          const _Tenue('Las capturas antiguas solo traen la lluvia del instante: su total es aproximado.'),
      ],
    );
  }

  Widget _rango(ResumenEstudio r, List<DiaEstudio> dias) {
    final conPercentiles = dias.any((d) => d.porPercentiles);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        RangoDiario(dias: dias),
        const SizedBox(height: 6),
        Wrap(
          spacing: 12,
          runSpacing: 4,
          children: [
            const _Leyendita(kTonoNormal, 'Mín. a máx. del día'),
            if (r.hayNormal) ...[
              _Leyendita(kTextoTenue.withValues(alpha: 0.4), 'Normal'),
              _Leyendita(kTonoCalido, conPercentiles ? 'Inusualmente cálido' : 'Sobre lo normal'),
              _Leyendita(kTonoFresco, conPercentiles ? 'Inusualmente fresco' : 'Bajo lo normal'),
            ],
          ],
        ),
        if (dias.every((d) => d.normal == null))
          const Padding(
            padding: EdgeInsets.only(top: 6),
            child: _Tenue('La normal del lugar aún se está calculando.'),
          ),
      ],
    );
  }

  Widget _meteograma(List<TurnoEstudio> turnos, List<DiaEstudio> dias) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Meteograma(turnos: turnos, dias: dias),
        const SizedBox(height: 8),
        Wrap(
          spacing: 12,
          runSpacing: 4,
          children: [
            const _Leyendita(kColorLluvia, 'Lluvia del día'),
            const _Leyendita(kColorLinea, 'Viento, rocío y presión'),
            _Leyendita(kColorLinea.withValues(alpha: 0.55), 'Ráfagas (línea cortada)'),
            _Leyendita(kColorLinea.withValues(alpha: 0.25), 'Presión bajando más de 3 hPa en 24 h'),
          ],
        ),
        const SizedBox(height: 6),
        const _Tenue('Cada panel tiene su propia escala; el eje de fechas es el mismo para los cuatro. Son 4 fotos por '
            'día: lo que pasa entre una foto y la siguiente no queda.'),
      ],
    );
  }

  Widget _viento(RosaViento rosa, List<DiaEstudio> dias) {
    final tope = RosaVientosPainter.topeDe(rosa);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Lectura(lecturaViento(rosa, dias)),
        const SizedBox(height: 8),
        RosaDeVientos(rosa: rosa),
        const SizedBox(height: 10),
        Wrap(
          spacing: 12,
          runSpacing: 4,
          children: [
            for (var k = 0; k < 4; k++)
              _Leyendita(kVientoClases[k], '${_mayus(kVientoNombres[k])} · ${kVientoRangos[k]}'),
          ],
        ),
        const SizedBox(height: 6),
        _Tenue('El largo de cada pétalo es el % de las fotos: el anillo de afuera marca el '
            '${tope.round()} % y el del medio, el ${(tope / 2).round()} %. Son 4 fotos por día: '
            'una racha entre fotos no queda en la rosa.'),
      ],
    );
  }

  Widget _presion(List<TurnoEstudio> turnos) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Lectura(lecturaPresionPeriodo(turnos, lecturaPresion)),
        const SizedBox(height: 8),
        PresionTurnos(turnos: turnos),
        const SizedBox(height: 6),
        const _Tenue('Más que el valor, importa cómo cambia: si baja rápido suele venir mal tiempo; si sube, se '
            'estabiliza. Los puntos marcan el mayor cambio en 24 h (contra la foto de la misma hora del día antes).'),
      ],
    );
  }

  Widget _humedad(List<TurnoEstudio> turnos) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Lectura(lecturaRocio(turnos)),
        const SizedBox(height: 8),
        RocioTurnos(turnos: turnos),
        const SizedBox(height: 6),
        const _Tenue('El punto de rocío mide la humedad que se siente: a diferencia de la humedad relativa, no sube '
            'y baja con la temperatura del día. Bajo 13 °C el aire se siente seco o agradable; desde 18 °C, '
            'bochornoso (cortes del Servicio Meteorológico de EE. UU.).'),
      ],
    );
  }

  Widget _uv(List<DiaEstudio> dias) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Lectura(lecturaUv(dias)),
        const SizedBox(height: 8),
        UvDiario(dias: dias),
        const SizedBox(height: 8),
        Wrap(
          spacing: 12,
          runSpacing: 4,
          children: [
            _Leyendita(kCategoriasUv[0].color, 'Bajo · 0 a 2'),
            _Leyendita(kCategoriasUv[1].color, 'Moderado · 3 a 5'),
            _Leyendita(kCategoriasUv[2].color, 'Alto · 6 y 7'),
            _Leyendita(kCategoriasUv[3].color, 'Muy alto · 8 a 10'),
            _Leyendita(kCategoriasUv[4].color, 'Extremo · 11 o más'),
          ],
        ),
        const SizedBox(height: 6),
        const _Tenue('Escala y colores de la Organización Mundial de la Salud.'),
      ],
    );
  }

  /// Hemisferio sur: así se dibuja la Luna como se ve desde el lugar.
  bool get _sur => (_estudio.lat ?? 0) < 0;

  Widget _sol(List<SolDia> sol, List<DiaEstudio> dias) {
    final insolacion = lecturaInsolacion(sol, dias);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Lectura(lecturaSol(sol)),
        const SizedBox(height: 8),
        LuzYSol(sol: sol, dias: dias),
        const SizedBox(height: 8),
        Wrap(
          spacing: 12,
          runSpacing: 4,
          children: [
            const _Leyendita(kColorPistaLuz, 'Horas de luz (de la salida a la puesta)'),
            if (insolacion != null) const _Leyendita(kColorSol, 'Horas de sol directo'),
          ],
        ),
        if (insolacion != null) ...[
          const SizedBox(height: 6),
          _Lectura(insolacion),
        ],
        const SizedBox(height: 6),
        _Tenue(insolacion == null
            ? 'Las horas de sol directo llegan con el registro de cada día terminado.'
            : 'Hora de sol directo es la de sol fuerte (más de 120 W/m², como la cuenta la OMM): aun despejado '
                'no llega al 100 %, porque el Sol bajo del amanecer y del atardecer no alcanza.'),
      ],
    );
  }

  Widget _noches(List<NocheEstudio> noches) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Lectura(lecturaNoches(noches)),
        const SizedBox(height: 10),
        NochesObservar(noches: noches, sur: _sur),
        const SizedBox(height: 8),
        const Wrap(
          spacing: 12,
          runSpacing: 4,
          children: [
            _Leyendita(kNocheBuena, 'Buena'),
            _Leyendita(kNocheRegular, 'Regular'),
            _Leyendita(kNocheMala, 'Mala'),
          ],
        ),
        const SizedBox(height: 6),
        const _Tenue('Buena: nubes al 25 % o menos (2 octas) y poca Luna. Mala: cielo cubierto (75 % o más) o la '
            'Luna arriba buena parte de la noche cerrada. Las nubes son las de la foto de la 01 h; un casillero '
            'vacío es una noche sin esa foto.'),
      ],
    );
  }

  Widget _estaNoche(EstaNoche noche) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        EstaNocheVista(noche: noche, sur: _sur),
        const SizedBox(height: 8),
        const _Tenue('La altura va de 0° (el horizonte) a 90° (sobre tu cabeza): el puño cerrado con el brazo '
            'estirado tapa unos 10°.'),
        const SizedBox(height: 6),
        const _Tenue('El signo de cada astro y sus retrogradaciones se leen en el Firmamento.'),
      ],
    );
  }

  // --- Día a día ----------------------------------------------------------

  Widget _listaCapturas() {
    if (_capturas.isEmpty) {
      return const _Tenue('Aún no hay capturas: la primera llega en el próximo turno (07, 13, 19 o 01 h, '
          'hora local del lugar).');
    }
    // Agrupadas por día (el más reciente primero) y, dentro, por hora.
    final dias = <String, List<Captura>>{};
    for (final c in _capturas) {
      dias.putIfAbsent(c.fechaLocal, () => []).add(c);
    }
    // El registro de 24 h del día, cuando la ventana del resumen lo trae.
    final registro = {for (final d in _resumen?.dias ?? const <DiaEstudio>[]) d.fecha: d};
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final e in dias.entries)
          _dia(e.key, e.value..sort((a, b) => (a.horaLocal ?? '').compareTo(b.horaLocal ?? '')), registro[e.key]),
        if (_pagina?.hayMas == true)
          Center(
            child: TextButton(
              onPressed: _cargandoMas ? null : _cargarMas,
              child: _cargandoMas
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: kCian))
                  : const Text('Cargar más', style: TextStyle(color: kCian)),
            ),
          ),
      ],
    );
  }

  /// Un día en una fila: el tiempo de la tarde, la máxima y la mínima y la
  /// lluvia. Al tocarla se abren la estación, el UV y sus 4 fotos.
  Widget _dia(String fecha, List<Captura> turnos, DiaEstudio? registro) {
    final abierto = _diasAbiertos.contains(fecha);
    final est = _estaciones[turnos.first.estacion];
    // El tiempo y el UV se leen del turno de día primero (el UV va una vez).
    final ordenDia = [...turnos.where((t) => t.turno == 'dia'), ...turnos.where((t) => t.turno != 'dia')];
    final uv = ordenDia.map((t) => t.clima?.uv).whereType<double>().firstOrNull;
    final cielo = ordenDia.map((t) => t.clima).whereType<ClimaCaptura>().where((c) => c.wmo != null).firstOrNull;

    // Máxima y mínima: las del registro de 24 h; si no viene, las de las fotos.
    final ts = turnos.map((t) => t.clima?.t).whereType<double>().toList();
    final max = registro?.tmax ?? (ts.isEmpty ? null : ts.reduce((a, b) => a > b ? a : b));
    final min = registro?.tmin ?? (ts.isEmpty ? null : ts.reduce((a, b) => a < b ? a : b));
    final lluvia = registro?.lluvia;

    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () => setState(() => abierto ? _diasAbiertos.remove(fecha) : _diasAbiertos.add(fecha)),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  SizedBox(
                    width: 84,
                    child: Text(_fechaIso(fecha),
                        style: const TextStyle(color: kVioleta, fontWeight: FontWeight.bold, fontSize: 13)),
                  ),
                  Icon(cielo == null ? Icons.remove : iconoWmo(cielo.wmo, deDia: cielo.dia), size: 18, color: kCian),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Wrap(
                      spacing: 10,
                      runSpacing: 2,
                      children: [
                        _v('${_n(max, 1)}° / ${_n(min, 1)}°', fuerte: true),
                        if (lluvia != null) _v('${_n(lluvia, 1)} mm'),
                      ],
                    ),
                  ),
                  Icon(abierto ? Icons.expand_less : Icons.expand_more, size: 20, color: kTextoTenue),
                ],
              ),
            ),
          ),
          if (abierto) ...[
            if (est != null || uv != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 2,
                  children: [
                    if (est != null)
                      Text('${est.icono} ${est.nombre}', style: const TextStyle(color: kTextoTenue, fontSize: 12)),
                    if (uv != null)
                      Text('UV máx. del día ${_n(uv, 0)}', style: const TextStyle(color: kTextoTenue, fontSize: 12)),
                  ],
                ),
              ),
            for (final t in turnos) _turno(t),
          ],
        ],
      ),
    );
  }

  Widget _turno(Captura t) {
    final c = t.clima;
    final nombre = '${_turnos[t.turno] ?? t.turno}${t.horaLocal == null ? '' : ' (${t.horaLocal})'}';
    final lluvia = c?.p6 ?? c?.pp;
    return Container(
      margin: const EdgeInsets.only(bottom: 4),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 104,
            child: Text(nombre, style: const TextStyle(color: kTexto, fontSize: 13)),
          ),
          Icon(c == null ? Icons.remove : iconoWmo(c.wmo, deDia: c.dia), size: 18, color: kCian),
          const SizedBox(width: 8),
          Expanded(
            child: c == null
                // Sin clima: guiones, sin interpolar.
                ? const Text('— sin clima', style: TextStyle(color: kTextoTenue, fontSize: 13))
                : Wrap(
                    spacing: 10,
                    runSpacing: 2,
                    children: [
                      _v('${_n(c.t, 1)} °C', fuerte: true),
                      if (c.st != null) _v('ST ${_n(c.st, 1)}°'),
                      _v('${_n(c.vv, 0)} km/h${c.vr == null ? '' : ' · ráf. ${_n(c.vr, 0)}'}'),
                      _v('${_n(c.h, 0)} %'),
                      if (t.puntoRocio != null) _v('rocío ${_n(t.puntoRocio, 1)}°'),
                      _v('${_n(lluvia, 1)} mm${c.p6 != null ? ' 6 h' : ''}'),
                      _v('${_n(c.pr, 0)} hPa'),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Widget _v(String t, {bool fuerte = false}) => Text(
        t,
        style: TextStyle(
          color: fuerte ? kTexto : kTextoTenue,
          fontSize: fuerte ? 13 : 12,
          fontWeight: fuerte ? FontWeight.bold : FontWeight.normal,
        ),
      );
}

String _mayus(String s) => s.isEmpty ? s : '${s[0].toUpperCase()}${s.substring(1)}';

String _n(double? v, int dec) => v == null ? '—' : v.toStringAsFixed(dec).replaceAll('.', ',');

/// La tendencia de 24 h en palabras. Es la regla del barómetro: orienta,
/// no pronostica. Con fotos cada 6 h se mide contra el mismo turno de ayer,
/// lo que anula la marea diaria de la presión (1 a 2 hPa).
String lecturaPresion(double delta) {
  if (delta <= -8) return 'Bajó mucho: suele anunciar mal tiempo.';
  if (delta <= -3) return 'Bajando: tiempo más inestable.';
  if (delta < -1) return 'Bajando un poco.';
  if (delta <= 1) return 'Sin cambios de tiempo a la vista.';
  if (delta < 3) return 'Subiendo un poco.';
  return 'Subiendo: tiempo más estable.';
}

/// El período frente a lo normal, en una frase y con cuántos días inusuales.
({String valor, String? detalle, Color tono}) lecturaTemperatura(ResumenEstudio r) {
  final a = r.anomaliaMedia;
  if (!r.hayNormal) return (valor: 'Sin comparar todavía', detalle: 'Falta la normal del lugar.', tono: kTonoNormal);
  if (a == null) return (valor: 'Pocos días para comparar', detalle: 'Hacen falta 3 días con dato.', tono: kTonoNormal);

  final valor = a.abs() < 1 ? 'Normal para la época' : (a > 0 ? 'Más cálido de lo normal' : 'Más fresco de lo normal');
  final media = a.abs() < 0.05
      ? 'igual que lo normal'
      : '${anomaliaConSigno(a)} °C ${a > 0 ? 'sobre' : 'bajo'} lo normal, de media';
  final calidos = r.inusuales(ClaseDia.calido);
  final frescos = r.inusuales(ClaseDia.fresco);
  final raros = [
    if (calidos > 0) calidos == 1 ? '1 día inusualmente cálido' : '$calidos días inusualmente cálidos',
    if (frescos > 0) frescos == 1 ? '1 día inusualmente fresco' : '$frescos días inusualmente frescos',
  ];
  return (valor: valor, detalle: [media, ...raros].join(' · '), tono: tonoAnomalia(a));
}

String _fecha(DateTime? f) {
  if (f == null) return '—';
  final l = f.toLocal();
  return '${l.day.toString().padLeft(2, '0')}/${l.month.toString().padLeft(2, '0')}/${l.year}';
}

String _fechaIso(String iso) {
  final p = iso.split('-');
  return p.length == 3 ? '${p[2]}/${p[1]}/${p[0]}' : iso;
}

final _caja = BoxDecoration(
  color: kTarjeta,
  borderRadius: BorderRadius.circular(12),
  border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
);

class _Seccion extends StatelessWidget {
  const _Seccion({required this.titulo, this.subtitulo, required this.child});

  final String titulo;
  final String? subtitulo;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: _caja,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(titulo, style: const TextStyle(color: kCian, fontWeight: FontWeight.bold, fontSize: 15)),
          if (subtitulo != null) Text(subtitulo!, style: const TextStyle(color: kTextoTenue, fontSize: 12)),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }
}

/// La tarjeta principal: cómo fue el período frente a lo normal. El color es
/// una marca al costado; el texto va siempre en su tinta.
class _TarjetaTemperatura extends StatelessWidget {
  const _TarjetaTemperatura(this.r);

  final ResumenEstudio r;

  @override
  Widget build(BuildContext context) {
    final l = lecturaTemperatura(r);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(8),
        border: Border(left: BorderSide(color: l.tono, width: 4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Temperatura frente a lo normal', style: TextStyle(color: kTextoTenue, fontSize: 11)),
          const SizedBox(height: 2),
          Text(l.valor, style: const TextStyle(color: kTexto, fontSize: 17, fontWeight: FontWeight.bold)),
          if (l.detalle != null) Text(l.detalle!, style: const TextStyle(color: kTextoTenue, fontSize: 12)),
        ],
      ),
    );
  }
}

/// La lectura de un gráfico en palabras, arriba de él.
class _Lectura extends StatelessWidget {
  const _Lectura(this.texto);

  final String texto;

  @override
  Widget build(BuildContext context) =>
      Text(texto, style: const TextStyle(color: kTexto, fontSize: 13.5, height: 1.4));
}

class _Tenue extends StatelessWidget {
  const _Tenue(this.texto);

  final String texto;

  @override
  Widget build(BuildContext context) =>
      Text(texto, style: const TextStyle(color: kTextoTenue, fontSize: 12, height: 1.35));
}

class _Kpi extends StatelessWidget {
  const _Kpi(this.titulo, this.valor, this.detalle);

  final String titulo;
  final String valor;
  final String? detalle;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 150,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(titulo, style: const TextStyle(color: kTextoTenue, fontSize: 11)),
          const SizedBox(height: 2),
          Text(valor, style: const TextStyle(color: kTexto, fontSize: 16, fontWeight: FontWeight.bold)),
          if (detalle != null && detalle!.isNotEmpty)
            Text(detalle!, style: const TextStyle(color: kTextoTenue, fontSize: 11)),
        ],
      ),
    );
  }
}

class _Leyendita extends StatelessWidget {
  const _Leyendita(this.color, this.texto, {this.punto = false});

  final Color color;
  final String texto;

  /// Un círculo en vez de un cuadrado (marcas de punto en el gráfico).
  final bool punto;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(
              color: color,
              shape: punto ? BoxShape.circle : BoxShape.rectangle,
              borderRadius: punto ? null : BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 4),
          // Flexible: en pantallas angostas o con letra grande, el texto baja de línea.
          Flexible(child: Text(texto, style: const TextStyle(color: kTextoTenue, fontSize: 11))),
        ],
      );
}

/// Las claves del JSON compacto, las mismas que trae la exportación.
class _Leyenda extends StatelessWidget {
  const _Leyenda();

  @override
  Widget build(BuildContext context) {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Tenue('clima: t °C · h humedad % · n nubosidad % · vv viento km/h · vd dirección de donde viene ° · '
            'pp precipitación del instante mm · pr presión hPa · wmo código · dia 1 = de día · uv índice UV '
            'máximo del día (pronóstico) · st sensación térmica °C · vr ráfagas km/h · p6 lluvia de las 6 h previas mm'),
        SizedBox(height: 6),
        _Tenue('astro, por cuerpo: lon longitud eclíptica · sg índice de signo 0-11 · az azimut ° · alt altura ° · '
            'sh 1 = sobre el horizonte · r 1 = retrógrado · v velocidad °/día; sal/pue/cul en timestamp UTC'),
        SizedBox(height: 6),
        _Tenue('estacion: estación astronómica del lugar por el Sol y el hemisferio: primavera · verano · otono · invierno'),
        SizedBox(height: 6),
        _Tenue('dias, uno por fecha: tmax/tmin °C con su hora · lluvia mm de las 24 h · rafaga km/h · '
            'sol_horas horas de sol · et0 evapotranspiración mm'),
      ],
    );
  }
}

class _Mensaje extends StatelessWidget {
  const _Mensaje({required this.texto, required this.onReintentar});

  final String texto;
  final VoidCallback onReintentar;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_off, color: kTextoTenue, size: 40),
            const SizedBox(height: 12),
            Text(texto, textAlign: TextAlign.center, style: const TextStyle(color: kTexto, fontSize: 14)),
            const SizedBox(height: 12),
            TextButton(onPressed: onReintentar, child: const Text('Reintentar', style: TextStyle(color: kCian))),
          ],
        ),
      ),
    );
  }
}
