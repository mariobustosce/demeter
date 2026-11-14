import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:latlong2/latlong.dart';

import '../services/location_service.dart';
import '../services/place_search.dart';
import 'coordinate_picker_map.dart';

/// Los colores de los formularios de lugar («Explorar otro lugar» y «Nuevo
/// firmamento»): una sola estética para los dos.
abstract final class PickerColors {
  static const sheet = Color(0xFF0F172A);
  static const field = Color(0xFF111C33);
  static const cyan = Color(0xFF4FD0E7);
  static const violet = Color(0xFF8B5CF6);
  static const text = Color(0xFFF7FAFC);
  static const secondary = Color(0xFF94A3B8);
}

/// `07/04/2021 12:33`.
String momentLabel(DateTime m) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(m.day)}/${two(m.month)}/${m.year} ${two(m.hour)}:${two(m.minute)}';
}

InputDecoration pickerDecoration({required String hint, required IconData prefix, Widget? suffix}) {
  OutlineInputBorder border(Color color) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: color),
      );
  return InputDecoration(
    hintText: hint,
    hintStyle: TextStyle(color: PickerColors.secondary.withValues(alpha: 0.6), fontSize: 14),
    prefixIcon: Icon(prefix, color: PickerColors.secondary, size: 20),
    suffixIcon: suffix,
    filled: true,
    fillColor: PickerColors.field,
    isDense: true,
    contentPadding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
    enabledBorder: border(PickerColors.cyan.withValues(alpha: 0.2)),
    focusedBorder: border(PickerColors.cyan),
    counterStyle: const TextStyle(color: PickerColors.secondary),
  );
}

/// Ícono en su recuadro, título y bajada: la cabecera de los formularios.
class PickerHeader extends StatelessWidget {
  const PickerHeader({super.key, required this.icon, required this.title, required this.subtitle});

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: PickerColors.cyan.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: PickerColors.cyan, size: 22),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(color: PickerColors.text, fontSize: 17, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: const TextStyle(color: PickerColors.secondary, fontSize: 12.5),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// El recuadro que abre la fecha y la hora. Sin [moment] muestra [placeholder].
class MomentTile extends StatelessWidget {
  const MomentTile({
    super.key,
    required this.moment,
    required this.placeholder,
    required this.onTap,
  });

  final DateTime? moment;
  final String placeholder;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final moment = this.moment;
    return Material(
      color: PickerColors.field,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: PickerColors.cyan.withValues(alpha: moment == null ? 0.2 : 0.6)),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 12),
          child: Row(
            children: [
              const Icon(Icons.event_rounded, color: PickerColors.secondary, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  moment == null ? placeholder : momentLabel(moment),
                  style: TextStyle(
                    color: moment == null ? PickerColors.secondary : PickerColors.text,
                    fontSize: 14,
                    fontWeight: moment == null ? FontWeight.normal : FontWeight.w600,
                  ),
                ),
              ),
              const Icon(Icons.edit_calendar_rounded, color: PickerColors.cyan, size: 18),
            ],
          ),
        ),
      ),
    );
  }
}

enum _Mode { search, coordinates }

/// Elegir un lugar: buscarlo por nombre (con sugerencias mientras se
/// escribe) o tocar el mini mapa / escribir las coordenadas. Avisa con
/// [onChosen]; null cuando una búsqueda nueva deja sin elección.
class PlacePicker extends StatefulWidget {
  const PlacePicker({
    super.key,
    required this.search,
    required this.chosen,
    required this.onChosen,
    this.autofocus = false,
    this.searchHint = 'Ciudad o lugar, ej.: Valparaíso, Chile',
  });

  final PlaceSearchService search;
  final PlaceResult? chosen;
  final ValueChanged<PlaceResult?> onChosen;
  final bool autofocus;
  final String searchHint;

  @override
  State<PlacePicker> createState() => _PlacePickerState();
}

class _PlacePickerState extends State<PlacePicker> {
  final TextEditingController _query = TextEditingController();
  final TextEditingController _lat = TextEditingController();
  final TextEditingController _lon = TextEditingController();

  _Mode _mode = _Mode.search;
  bool _searching = false;
  bool _suggesting = false;
  List<PlaceResult>? _results;
  String? _error;

  // Autocompletar: se espera a que deje de escribir y solo vale la respuesta
  // de lo último que escribió.
  static const _pause = Duration(milliseconds: 400);
  Timer? _debounce;
  int _asked = 0;

  @override
  void dispose() {
    _debounce?.cancel();
    _query.dispose();
    _lat.dispose();
    _lon.dispose();
    super.dispose();
  }

  void _typed(String text) {
    _debounce?.cancel();
    if (text.trim().length < 3) {
      _asked++;
      if ((_results != null || _suggesting) && !_searching) {
        setState(() {
          _results = null;
          _suggesting = false;
        });
      }
      return;
    }
    // El spinner aparece ya mientras se espera la pausa: así se nota que va a
    // buscar.
    if (!_suggesting) setState(() => _suggesting = true);
    _debounce = Timer(_pause, () => _suggest(text));
  }

  /// Las sugerencias mientras escribe. Si fallan no se avisa: queda la
  /// búsqueda con Enter.
  Future<void> _suggest(String text) async {
    final ticket = ++_asked;
    try {
      final results = await widget.search.suggest(text);
      if (!mounted || ticket != _asked) return;
      setState(() {
        _results = results;
        _error = null;
      });
    } catch (e) {
      debugPrint('Lugar: el autocompletado falló (${e.runtimeType}).');
    } finally {
      if (mounted && ticket == _asked) setState(() => _suggesting = false);
    }
  }

  Future<void> _search() async {
    final query = _query.text.trim();
    if (query.length < 2 || _searching) return;
    _debounce?.cancel();
    final ticket = ++_asked;
    FocusScope.of(context).unfocus();
    setState(() {
      _searching = true;
      _suggesting = false;
      _error = null;
    });
    widget.onChosen(null);
    try {
      final results = await widget.search.search(query);
      if (!mounted || ticket != _asked) return;
      setState(() => _results = results);
    } catch (e) {
      debugPrint('Lugar: la búsqueda falló (${e.runtimeType}).');
      if (mounted) setState(() => _error = 'No se pudo buscar. Revisa la conexión.');
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  void _useCoordinates() {
    final lat = _number(_lat.text);
    final lon = _number(_lon.text);
    if (lat == null || lon == null || lat.abs() > 90 || lon.abs() > 180) {
      setState(() => _error = 'La latitud va de -90 a 90 y la longitud de -180 a 180.');
      return;
    }
    FocusScope.of(context).unfocus();
    final location = RoundedLocation(lat, lon);
    setState(() => _error = null);
    widget.onChosen(PlaceResult(
      name: '${location.latParam}, ${location.lonParam}',
      detail: 'Coordenadas',
      location: location,
    ));
  }

  /// Un toque en el mini mapa llena la latitud y la longitud y elige el punto.
  void _picked(LatLng p) {
    _lat.text = p.latitude.toStringAsFixed(4);
    _lon.text = p.longitude.toStringAsFixed(4);
    _useCoordinates();
  }

  /// Acepta la coma decimal del teclado en español.
  static double? _number(String text) => double.tryParse(text.trim().replaceAll(',', '.'));

  void _setMode(_Mode mode) => setState(() {
        _mode = mode;
        _error = null;
      });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: PickerModePill(
                icon: Icons.search_rounded,
                label: 'Buscar',
                selected: _mode == _Mode.search,
                onTap: () => _setMode(_Mode.search),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: PickerModePill(
                icon: Icons.explore_outlined,
                label: 'Coordenadas',
                selected: _mode == _Mode.coordinates,
                onTap: () => _setMode(_Mode.coordinates),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        if (_mode == _Mode.search) ..._searchFields() else ..._coordinateFields(),
        if (_error != null) ...[
          const SizedBox(height: 10),
          Text(_error!, style: const TextStyle(color: Colors.redAccent, fontSize: 13)),
        ],
      ],
    );
  }

  List<Widget> _searchFields() {
    final results = _results;
    return [
      TextField(
        controller: _query,
        autofocus: widget.autofocus,
        textInputAction: TextInputAction.search,
        textCapitalization: TextCapitalization.words,
        onChanged: _typed,
        onSubmitted: (_) => _search(),
        style: const TextStyle(color: PickerColors.text),
        decoration: pickerDecoration(
          hint: widget.searchHint,
          prefix: Icons.location_city_rounded,
          suffix: _searching || _suggesting
              ? const Padding(
                  padding: EdgeInsets.all(14),
                  child: SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2, color: PickerColors.cyan),
                  ),
                )
              : IconButton(
                  tooltip: 'Buscar',
                  icon: const Icon(Icons.arrow_forward_rounded, color: PickerColors.cyan),
                  onPressed: _search,
                ),
        ),
      ),
      if (results != null && results.isEmpty && !_searching) ...[
        const SizedBox(height: 12),
        const Text(
          'No encontramos ese lugar. Prueba con la ciudad y el país.',
          style: TextStyle(color: PickerColors.secondary, fontSize: 13),
        ),
      ],
      if (results != null && results.isNotEmpty) ...[
        const SizedBox(height: 8),
        for (final place in results)
          PlaceResultTile(
            place: place,
            selected: identical(place, widget.chosen),
            onTap: () => widget.onChosen(place),
          ),
      ],
    ];
  }

  List<Widget> _coordinateFields() {
    const keyboard = TextInputType.numberWithOptions(decimal: true, signed: true);
    final formatters = [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,\-]'))];
    final lat = _number(_lat.text);
    final lon = _number(_lon.text);
    final point = lat != null && lon != null && lat.abs() <= 90 && lon.abs() <= 180 ? LatLng(lat, lon) : null;
    return [
      CoordinatePickerMap(point: point, onPicked: _picked),
      const SizedBox(height: 6),
      const Text(
        'Toca el mapa para elegir el punto, o escribe las coordenadas.',
        style: TextStyle(color: PickerColors.secondary, fontSize: 12),
      ),
      const SizedBox(height: 10),
      Row(
        children: [
          Expanded(
            child: TextField(
              controller: _lat,
              keyboardType: keyboard,
              inputFormatters: formatters,
              textInputAction: TextInputAction.next,
              onChanged: (_) => setState(() {}),
              style: const TextStyle(color: PickerColors.text),
              decoration: pickerDecoration(hint: 'Latitud', prefix: Icons.swap_vert_rounded),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: _lon,
              keyboardType: keyboard,
              inputFormatters: formatters,
              textInputAction: TextInputAction.done,
              onChanged: (_) => setState(() {}),
              onSubmitted: (_) => _useCoordinates(),
              style: const TextStyle(color: PickerColors.text),
              decoration: pickerDecoration(hint: 'Longitud', prefix: Icons.swap_horiz_rounded),
            ),
          ),
        ],
      ),
      const SizedBox(height: 10),
      Align(
        alignment: Alignment.centerRight,
        child: TextButton.icon(
          onPressed: _useCoordinates,
          icon: const Icon(Icons.check_rounded, size: 18),
          label: const Text('Usar estas coordenadas'),
          style: TextButton.styleFrom(foregroundColor: PickerColors.cyan),
        ),
      ),
    ];
  }
}

class PickerModePill extends StatelessWidget {
  const PickerModePill({
    super.key,
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? PickerColors.cyan : PickerColors.secondary;
    return Material(
      color: selected ? PickerColors.cyan.withValues(alpha: 0.12) : Colors.transparent,
      shape: StadiumBorder(side: BorderSide(color: selected ? PickerColors.cyan : Colors.white24)),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 9),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 16, color: color),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  color: color,
                  fontSize: 13,
                  fontWeight: selected ? FontWeight.bold : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class PlaceResultTile extends StatelessWidget {
  const PlaceResultTile({super.key, required this.place, required this.selected, required this.onTap});

  final PlaceResult place;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Material(
        color: selected ? PickerColors.cyan.withValues(alpha: 0.1) : PickerColors.field,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: selected ? PickerColors.cyan : Colors.white10),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
            child: Row(
              children: [
                Icon(
                  Icons.place_rounded,
                  size: 20,
                  color: selected ? PickerColors.cyan : PickerColors.secondary,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        place.name,
                        style: const TextStyle(color: PickerColors.text, fontSize: 14, fontWeight: FontWeight.w600),
                      ),
                      if (place.detail.isNotEmpty && place.detail != place.name)
                        Text(
                          place.detail,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: PickerColors.secondary, fontSize: 12),
                        ),
                    ],
                  ),
                ),
                if (selected) const Icon(Icons.check_circle_rounded, color: PickerColors.cyan, size: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
