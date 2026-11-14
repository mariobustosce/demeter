import 'dart:async';

import 'package:flutter/material.dart';

import '../config/zonas_iana.dart';
import '../models/carta.dart';
import '../models/firmamento.dart';
import '../services/api_client.dart';
import '../services/astral_chart_service.dart';
import '../services/place_search.dart';
import '../widgets/place_picker.dart';
import 'firmamento_detail_screen.dart';

/// El alta de un firmamento (carta astral), con el mismo buscador de lugar y
/// el mismo mini mapa que «Explorar otro lugar».
class CreateAstralChartScreen extends StatefulWidget {
  const CreateAstralChartScreen({super.key, this.service, this.placeSearch});

  /// Para los tests; por defecto, el de [ApiClient.instance].
  final AstralChartService? service;
  final PlaceSearchService? placeSearch;

  @override
  State<CreateAstralChartScreen> createState() =>
      _CreateAstralChartScreenState();
}

class _CreateAstralChartScreenState extends State<CreateAstralChartScreen> {
  final _titleController = TextEditingController();

  late final AstralChartService _chartService =
      widget.service ?? AstralChartService();
  late final PlaceSearchService _placeSearch =
      widget.placeSearch ?? PlaceSearchService();

  PlaceResult? _place;
  DateTime? _birth; // fecha y hora, en la hora del lugar
  bool _isLoading = false;

  // Zona del lugar de nacimiento: la sugiere el servidor. Solo si el usuario
  // la cambia a mano se manda `timezone` en el alta.
  ZonaLugar? _zonaLugar;
  String? _zonaManual;
  bool _zonaCargando = false;
  bool _zonaFallo = false;
  Timer? _zonaTimer;
  int _zonaPedido = 0;

  @override
  void dispose() {
    _zonaTimer?.cancel();
    _titleController.dispose();
    super.dispose();
  }

  static String _two(int n) => n.toString().padLeft(2, '0');

  /// `yyyy-mm-dd` y `HH:mm`, como los pide la API.
  String get _fecha {
    final b = _birth;
    return b == null ? '' : '${b.year}-${_two(b.month)}-${_two(b.day)}';
  }

  String get _hora {
    final b = _birth;
    return b == null ? '' : '${_two(b.hour)}:${_two(b.minute)}';
  }

  void _choosePlace(PlaceResult? place) {
    setState(() => _place = place);
    _programarZona();
  }

  /// La fecha y después la hora de nacimiento.
  Future<void> _pickBirth() async {
    FocusScope.of(context).unfocus();
    final now = DateTime.now();
    final base = _birth ?? DateTime(now.year - 20, now.month, now.day, 12);
    final day = await showDatePicker(
      context: context,
      initialDate: base,
      firstDate: DateTime(1900),
      lastDate: now,
      helpText: 'Fecha de nacimiento',
    );
    if (day == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(base),
      helpText: 'Hora de nacimiento',
    );
    if (time == null || !mounted) return;
    setState(() => _birth = DateTime(day.year, day.month, day.day, time.hour, time.minute));
    _programarZona();
  }

  /// Pide la zona del lugar al fijar el lugar o cambiar la fecha o la hora.
  void _programarZona() {
    _zonaTimer?.cancel();
    if (_place == null) {
      _zonaPedido++;
      setState(() {
        _zonaLugar = null;
        _zonaCargando = false;
        _zonaFallo = false;
      });
      return;
    }
    setState(() => _zonaCargando = true);
    _zonaTimer = Timer(const Duration(milliseconds: 500), _pedirZona);
  }

  Future<void> _pedirZona() async {
    final place = _place;
    if (place == null) return;
    final pedido = ++_zonaPedido;
    try {
      final zona = await _chartService.zona(
        lat: place.location.lat,
        lon: place.location.lon,
        fecha: _fecha,
        hora: _hora,
      );
      // Una respuesta vieja no pisa a la última.
      if (!mounted || pedido != _zonaPedido) return;
      setState(() {
        _zonaLugar = zona;
        _zonaCargando = false;
        _zonaFallo = false;
      });
    } catch (e) {
      if (!mounted || pedido != _zonaPedido) return;
      // Sin lugar ni coordenadas en el log. No bloquea: el servidor la
      // resuelve al guardar.
      debugPrint('Zona del lugar falló (${e.runtimeType}).');
      setState(() {
        _zonaLugar = null;
        _zonaCargando = false;
        _zonaFallo = true;
      });
    }
  }

  Future<void> _cambiarZona() async {
    final elegida = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: PickerColors.sheet,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => _ZonaPicker(actual: _zonaManual ?? _zonaLugar?.timezone),
    );
    if (elegida == null || !mounted) return;
    setState(() {
      // Elegir la misma que sugiere el lugar es no haberla cambiado.
      _zonaManual = elegida == _zonaLugar?.timezone ? null : elegida;
    });
  }

  Future<void> _submit() async {
    final place = _place;
    final title = _titleController.text.trim();
    if (title.isEmpty || place == null || _birth == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Completa el nombre, el lugar y la fecha y hora de nacimiento.')),
      );
      return;
    }

    setState(() => _isLoading = true);

    final response = await _chartService.createChart(
      title: title,
      birthDate: _fecha,
      birthTime: _hora,
      birthLat: place.location.lat,
      birthLon: place.location.lon,
      // Sin cambio manual va sin zona: el servidor usa la del lugar.
      timezone: _zonaManual,
    );

    if (!mounted) return;
    setState(() => _isLoading = false);

    if (response['success']) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          // El servidor ya lo redacta con la palabra «firmamento».
          content: Text(apiMessage(response['data']) ?? '✨ Firmamento creado'),
          backgroundColor: Colors.green,
        ),
      );
      // El alta ya trae `data.firmamento`: al detalle sin otra petición.
      final data = response['data'];
      final detalle = data is Map ? FirmamentoDetalle.fromJson(data['data']) : null;
      final id = detalle?.carta?.id;
      if (detalle == null || id == null) {
        Navigator.pop(context); // Volver atrás a la lista
        return;
      }
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => FirmamentoDetailScreen(
            cartaId: id,
            inicial: detalle,
            service: widget.service,
          ),
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(response['message'] ?? 'Error desconocido'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final place = _place;
    return Scaffold(
      backgroundColor: PickerColors.sheet,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          tooltip: 'Volver',
          icon: const Icon(Icons.arrow_back_rounded, color: PickerColors.text),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const PickerHeader(
                    icon: Icons.auto_awesome_rounded,
                    title: 'Nuevo firmamento',
                    subtitle: 'Tu carta astral: el cielo del momento y el lugar en que naciste.',
                  ),
                  const SizedBox(height: 22),
                  const _Section('Nombre'),
                  TextField(
                    controller: _titleController,
                    textCapitalization: TextCapitalization.sentences,
                    textInputAction: TextInputAction.next,
                    style: const TextStyle(color: PickerColors.text),
                    decoration: pickerDecoration(
                      hint: 'Ej.: Mi carta natal',
                      prefix: Icons.badge_outlined,
                    ),
                  ),
                  const SizedBox(height: 22),
                  const _Section('Lugar de nacimiento'),
                  PlacePicker(
                    search: _placeSearch,
                    chosen: place,
                    onChosen: _choosePlace,
                    searchHint: 'Ciudad donde naciste, ej.: Valparaíso',
                  ),
                  if (place != null) ...[
                    const SizedBox(height: 12),
                    _ChosenPlace(place: place),
                  ],
                  const SizedBox(height: 22),
                  const _Section('Fecha y hora de nacimiento'),
                  MomentTile(
                    key: const ValueKey('firmamento-momento'),
                    moment: _birth,
                    placeholder: 'Elige la fecha y la hora',
                    onTap: _pickBirth,
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'La hora del lugar en que naciste, como figura en tu partida de nacimiento.',
                    style: TextStyle(color: PickerColors.secondary, fontSize: 12),
                  ),
                  const SizedBox(height: 22),
                  const _Section('Zona horaria'),
                  _buildZona(),
                  const SizedBox(height: 28),
                  SizedBox(
                    height: 50,
                    child: FilledButton.icon(
                      onPressed: _isLoading ? null : _submit,
                      icon: _isLoading
                          ? const SizedBox.square(
                              dimension: 18,
                              child: CircularProgressIndicator(strokeWidth: 2, color: PickerColors.sheet),
                            )
                          : const Icon(Icons.auto_awesome_rounded, size: 18),
                      label: const Text(
                        'Crear firmamento',
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                      ),
                      style: FilledButton.styleFrom(
                        backgroundColor: PickerColors.cyan,
                        foregroundColor: PickerColors.sheet,
                        disabledBackgroundColor: PickerColors.cyan.withValues(alpha: 0.6),
                        disabledForegroundColor: PickerColors.sheet,
                        shape: const StadiumBorder(),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// La zona del lugar bajo el formulario, con «Cambiar zona» discreto.
  Widget _buildZona() {
    const estilo = TextStyle(color: PickerColors.text, fontSize: 13, height: 1.35);
    const tenue = TextStyle(color: PickerColors.secondary, fontSize: 12, height: 1.35);

    final Widget linea;
    if (_zonaManual != null) {
      linea = Text('$_zonaManual · elegida a mano', style: estilo);
    } else if (_zonaCargando) {
      linea = const Row(
        children: [
          SizedBox(
            width: 14,
            height: 14,
            child: CircularProgressIndicator(strokeWidth: 2, color: PickerColors.cyan),
          ),
          SizedBox(width: 8),
          Flexible(child: Text('Buscando la zona del lugar…', style: tenue)),
        ],
      );
    } else if (_zonaLugar != null) {
      final z = _zonaLugar!;
      final cuando = _birth == null ? 'hoy rige' : 'ese día regía';
      linea = Text(
        '${z.timezone} · $cuando ${z.rotulo}'
        '${z.horarioVerano ? ' · horario de verano' : ''}',
        style: estilo,
      );
    } else if (_zonaFallo) {
      linea = const Text(
        'No se pudo consultar la zona. Se usará la del lugar al guardar.',
        style: tenue,
      );
    } else {
      linea = const Text(
        'Se usará la zona del lugar de nacimiento.',
        style: tenue,
      );
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(12, 12, 4, 2),
      decoration: BoxDecoration(
        color: PickerColors.field,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: PickerColors.cyan.withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.only(top: 1),
                child: Icon(Icons.schedule_rounded, color: PickerColors.secondary, size: 18),
              ),
              const SizedBox(width: 10),
              Expanded(child: KeyedSubtree(key: const Key('zona-linea'), child: linea)),
            ],
          ),
          Align(
            alignment: Alignment.centerRight,
            child: Wrap(
              children: [
                if (_zonaManual != null)
                  TextButton(
                    onPressed: () => setState(() => _zonaManual = null),
                    style: TextButton.styleFrom(foregroundColor: PickerColors.secondary),
                    child: const Text('Usar la del lugar', style: TextStyle(fontSize: 12)),
                  ),
                TextButton(
                  onPressed: _cambiarZona,
                  style: TextButton.styleFrom(foregroundColor: PickerColors.cyan),
                  child: const Text('Cambiar zona', style: TextStyle(fontSize: 12)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Rótulo de cada parte del formulario.
class _Section extends StatelessWidget {
  const _Section(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Text(
        text.toUpperCase(),
        style: const TextStyle(
          color: PickerColors.secondary,
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.1,
        ),
      ),
    );
  }
}

/// El lugar de nacimiento elegido, como la tarjeta de «Explorar».
class _ChosenPlace extends StatelessWidget {
  const _ChosenPlace({required this.place});

  final PlaceResult place;

  @override
  Widget build(BuildContext context) {
    final detail = place.detail.isNotEmpty && place.detail != place.name ? place.detail : null;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            PickerColors.cyan.withValues(alpha: 0.10),
            PickerColors.violet.withValues(alpha: 0.08),
          ],
        ),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: PickerColors.cyan.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          const Icon(Icons.place_rounded, color: PickerColors.cyan, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  place.name,
                  style: const TextStyle(color: PickerColors.text, fontSize: 15, fontWeight: FontWeight.w600),
                ),
                if (detail != null)
                  Text(
                    detail,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: PickerColors.secondary, fontSize: 12),
                  ),
                const SizedBox(height: 2),
                Text(
                  '${place.location.latParam} · ${place.location.lonParam}',
                  style: const TextStyle(color: PickerColors.secondary, fontSize: 12.5),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Hoja para elegir otra zona IANA: el caso raro de una hora anotada en otra
/// zona. Devuelve el nombre elegido.
class _ZonaPicker extends StatefulWidget {
  const _ZonaPicker({this.actual});

  final String? actual;

  @override
  State<_ZonaPicker> createState() => _ZonaPickerState();
}

class _ZonaPickerState extends State<_ZonaPicker> {
  String _filtro = '';

  @override
  Widget build(BuildContext context) {
    final f = _filtro.toLowerCase().replaceAll(' ', '_');
    final zonas = [
      for (final z in kZonasIana)
        if (f.isEmpty || z.toLowerCase().contains(f)) z,
    ];
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * 0.7,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(18, 20, 18, 0),
                child: PickerHeader(
                  icon: Icons.schedule_rounded,
                  title: 'Cambiar zona',
                  subtitle: 'Solo si la hora se anotó en otra zona que la del lugar de nacimiento.',
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 14, 18, 8),
                child: TextField(
                  onChanged: (v) => setState(() => _filtro = v.trim()),
                  style: const TextStyle(color: PickerColors.text),
                  decoration: pickerDecoration(hint: 'Buscar, p. ej. Madrid', prefix: Icons.search_rounded),
                ),
              ),
              Expanded(
                child: ListView.builder(
                  itemCount: zonas.length,
                  itemBuilder: (context, i) {
                    final z = zonas[i];
                    final actual = z == widget.actual;
                    return ListTile(
                      dense: true,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 18),
                      title: Text(
                        z,
                        style: TextStyle(
                          color: actual ? PickerColors.cyan : PickerColors.text,
                          fontSize: 14,
                          fontWeight: actual ? FontWeight.bold : FontWeight.normal,
                        ),
                      ),
                      trailing: actual
                          ? const Icon(Icons.check_rounded, color: PickerColors.cyan, size: 18)
                          : null,
                      onTap: () => Navigator.pop(context, z),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
