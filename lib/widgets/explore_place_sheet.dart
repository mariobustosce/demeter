import 'package:flutter/material.dart';

import '../services/location_service.dart';
import '../services/place_search.dart';
import 'place_picker.dart';

export 'place_picker.dart' show momentLabel;

/// Máximo que acepta el servidor para el nombre de un favorito.
const int _maxTitleLength = 60;

/// Lo que eligió el usuario: ver el lugar en el mapa o, con [save], además
/// guardarlo en sus favoritos con [name].
class ExploredPlace {
  const ExploredPlace({required this.name, required this.location, required this.save, this.moment});

  final String name;
  final RoundedLocation location;
  final bool save;

  /// El momento elegido, en la hora del teléfono; null: ahora.
  final DateTime? moment;
}

/// Lo que acepta el servidor para el cielo de otro momento.
final DateTime kFirstMoment = DateTime(1900);
final DateTime kLastMoment = DateTime(2100, 12, 31, 23, 59);

/// La hoja para ver otro lugar en el mapa y guardarlo como favorito: se busca
/// por nombre o se escriben las coordenadas, como en la configuración del
/// cielo de antes.
Future<ExploredPlace?> showExplorePlaceSheet(
  BuildContext context, {
  PlaceSearchService? search,
}) {
  return showModalBottomSheet<ExploredPlace>(
    context: context,
    isScrollControlled: true,
    backgroundColor: PickerColors.sheet,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => _ExploreSheet(search: search ?? PlaceSearchService()),
  );
}

class _ExploreSheet extends StatefulWidget {
  const _ExploreSheet({required this.search});

  final PlaceSearchService search;

  @override
  State<_ExploreSheet> createState() => _ExploreSheetState();
}

class _ExploreSheetState extends State<_ExploreSheet> {
  final TextEditingController _name = TextEditingController();

  PlaceResult? _chosen;
  DateTime? _moment; // null: ahora

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _choose(PlaceResult? place) {
    setState(() {
      _chosen = place;
      if (place != null) {
        _name.text = place.name.length > _maxTitleLength
            ? place.name.substring(0, _maxTitleLength)
            : place.name;
      }
    });
  }

  /// La fecha y después la hora, en la hora del teléfono (como el panel de
  /// la web).
  Future<void> _pickMoment() async {
    FocusScope.of(context).unfocus();
    final base = _moment ?? DateTime.now();
    final day = await showDatePicker(
      context: context,
      initialDate: base,
      firstDate: kFirstMoment,
      lastDate: kLastMoment,
      helpText: 'Fecha del cielo',
    );
    if (day == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(base),
      helpText: 'Hora del cielo',
    );
    if (time == null || !mounted) return;
    setState(() => _moment = DateTime(day.year, day.month, day.day, time.hour, time.minute));
  }

  void _finish({required bool save}) {
    final chosen = _chosen;
    if (chosen == null) return;
    final name = _name.text.trim();
    Navigator.pop(
      context,
      ExploredPlace(
        name: name.isEmpty ? chosen.name : name,
        location: chosen.location,
        save: save,
        moment: _moment,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final chosen = _chosen;
    return Padding(
      // El teclado no tapa los campos.
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.white24,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              const PickerHeader(
                icon: Icons.travel_explore_rounded,
                title: 'Explorar otro lugar',
                subtitle: 'Mira su cielo en el mapa o guárdalo en tus favoritos.',
              ),
              const SizedBox(height: 16),
              PlacePicker(
                search: widget.search,
                chosen: chosen,
                onChosen: _choose,
                autofocus: true,
              ),
              const SizedBox(height: 14),
              _MomentField(
                moment: _moment,
                onPick: _pickMoment,
                onNow: () => setState(() => _moment = null),
              ),
              if (chosen != null) ...[
                const SizedBox(height: 16),
                _ChosenCard(place: chosen, name: _name),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _finish(save: false),
                        icon: const Icon(Icons.map_outlined, size: 18),
                        label: const Text('Ver en el mapa'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: PickerColors.cyan,
                          side: BorderSide(color: PickerColors.cyan.withValues(alpha: 0.6)),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: const StadiumBorder(),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () => _finish(save: true),
                        icon: const Icon(Icons.star_rounded, size: 18),
                        label: const Text('Guardar'),
                        style: FilledButton.styleFrom(
                          backgroundColor: PickerColors.cyan,
                          foregroundColor: PickerColors.sheet,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: const StadiumBorder(),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Fecha y hora del cielo que se quiere ver, con el aviso de que el clima no
/// viaja en el tiempo.
class _MomentField extends StatelessWidget {
  const _MomentField({required this.moment, required this.onPick, required this.onNow});

  final DateTime? moment;
  final VoidCallback onPick;
  final VoidCallback onNow;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: MomentTile(
                key: const ValueKey('explorar-momento'),
                moment: moment,
                placeholder: 'Fecha y hora: ahora',
                onTap: onPick,
              ),
            ),
            if (moment != null) ...[
              const SizedBox(width: 8),
              TextButton(
                onPressed: onNow,
                style: TextButton.styleFrom(foregroundColor: PickerColors.cyan),
                child: const Text('Ahora'),
              ),
            ],
          ],
        ),
        const SizedBox(height: 6),
        const Text(
          'Con una fecha pasada o futura solo cambian los datos astronómicos: el clima '
          'es siempre el de hoy.',
          style: TextStyle(color: PickerColors.secondary, fontSize: 12),
        ),
      ],
    );
  }
}

/// El lugar elegido, con su nombre para el favorito.
class _ChosenCard extends StatelessWidget {
  const _ChosenCard({required this.place, required this.name});

  final PlaceResult place;
  final TextEditingController name;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 4),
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.my_location_rounded, color: PickerColors.cyan, size: 16),
              const SizedBox(width: 6),
              Text(
                '${place.location.latParam} · ${place.location.lonParam}',
                style: const TextStyle(color: PickerColors.secondary, fontSize: 12.5),
              ),
            ],
          ),
          TextField(
            controller: name,
            maxLength: _maxTitleLength,
            textCapitalization: TextCapitalization.sentences,
            style: const TextStyle(color: PickerColors.text, fontSize: 15, fontWeight: FontWeight.w600),
            decoration: const InputDecoration(
              labelText: 'Nombre del lugar',
              labelStyle: TextStyle(color: PickerColors.secondary),
              counterStyle: TextStyle(color: PickerColors.secondary),
              enabledBorder: UnderlineInputBorder(
                borderSide: BorderSide(color: Colors.white24),
              ),
              focusedBorder: UnderlineInputBorder(
                borderSide: BorderSide(color: PickerColors.cyan),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
