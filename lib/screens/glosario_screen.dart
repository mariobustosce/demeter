import 'package:flutter/material.dart';

/// El Glosario, desde el menú de la cuenta: qué es el Polvo Estelar, cómo
/// funciona el Observatorio y cómo funcionan las Consultas. Los precios no se
/// escriben aquí porque los fija el servidor; la app los muestra en cada botón.
class GlosarioScreen extends StatelessWidget {
  const GlosarioScreen({super.key});

  static const _fondo = Color(0xFF020617);
  static const _cian = Color(0xFF4FD0E7);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _fondo,
      appBar: AppBar(
        title: const Text(
          'Glosario',
          style: TextStyle(color: _cian, fontSize: 18, fontWeight: FontWeight.bold),
        ),
        backgroundColor: _fondo,
        elevation: 0,
        iconTheme: const IconThemeData(color: _cian),
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            const Padding(
              padding: EdgeInsets.only(bottom: 16),
              child: Text(
                'Todo lo que necesitas saber para sacarle partido a la app. '
                'Toca un tema para abrirlo.',
                style: TextStyle(color: Color(0xFF94A3B8), fontSize: 13, height: 1.5),
              ),
            ),
            for (final s in _secciones) _SeccionCard(seccion: s),
            const SizedBox(height: 8),
            const _Aviso(),
          ],
        ),
      ),
    );
  }
}

class _Tema {
  const _Tema(this.titulo, this.parrafos);

  final String titulo;
  final List<String> parrafos;
}

class _Seccion {
  const _Seccion({
    required this.icono,
    required this.titulo,
    required this.resumen,
    required this.color,
    required this.temas,
  });

  final String icono;
  final String titulo;
  final String resumen;
  final Color color;
  final List<_Tema> temas;
}

const _secciones = [
  _Seccion(
    icono: '🌾',
    titulo: 'Demeter · el mapa del cielo',
    resumen: 'El cielo de ahora sobre tu lugar.',
    color: Color(0xFF34D399),
    temas: [
      _Tema('¿Qué estoy viendo?', [
        'La pestaña DEMETER muestra el cielo tal como está ahora mismo sobre el '
            'lugar elegido: la posición real del Sol, la Luna y los planetas, con '
            'los signos del zodiaco y los ejes que les corresponden. Se calcula con '
            'tu latitud, longitud y hora, y se actualiza solo.',
        'El arco es tu horizonte. Lo que está dibujado sobre el arco se puede ver '
            'en el cielo; lo que aparece apagado está bajo el horizonte.',
        'La izquierda del mapa es el ESTE (por donde salen los astros) y la '
            'derecha el OESTE (por donde se ponen).',
        'Las nubes, la lluvia o la niebla que ves sobre el mapa son las reales de '
            'ese lugar en este momento.',
      ]),
      _Tema('Los 3 modos del mapa', [
        'Se cambian con el botón de capas, arriba a la derecha del mapa. La app '
            'recuerda el último que elegiste.',
        '• Básico: solo el cielo. Sin consola ni grados, con el clima como marca '
            'de agua. Ideal para mirar sin distracciones o como fondo animado.',
        '• Profesional: el mapa con la consola del clima y sus instrumentos: '
            'temperatura, viento, nubosidad, lluvia de hoy (hora a hora), índice '
            'UV, presión, tarjetas del Sol y la Luna y el pronóstico de los '
            'próximos días.',
        '• Astronómico: el mapa con la consola del «Firmamento del momento»: '
            'Sol y Luna, signos sobre el horizonte y los cuerpos en cada uno, '
            'cuerpos bajo el horizonte, nodos lunares y eclipses, balance por '
            'elemento y modalidad, aspectos y figuras mayores, y los cuatro ejes.',
      ]),
      _Tema('Lugares y favoritos', [
        'El botón con el nombre del lugar (arriba a la izquierda) abre «Explorar '
            'otro lugar…», «Mi ubicación» y tus favoritos.',
        'Para guardar un lugar toca la estrella ☆. Los favoritos son la base de '
            'todo lo demás: aparecen en el Observatorio (Cielos), ahí puedes '
            'contratar su Estudio del cielo, y cada uno puede tener su propio '
            'paisaje y fondo animado.',
        'Con los tres puntos (⋮) de un favorito puedes renombrarlo, cambiar su '
            'paisaje o quitarlo.',
        'Al explorar puedes elegir otra fecha y hora para ver los astros de ese '
            'momento, pasado o futuro. El clima sigue siendo siempre el de hoy; '
            '«Volver a ahora» regresa al cielo actual.',
      ]),
      _Tema('Los datos de cada planeta', [
        'Cada planeta sobre el horizonte se dibuja como un disco de su color, con '
            'su símbolo y su propio arco punteado (el camino que recorre por el '
            'cielo). Al lado lleva una ficha, por ejemplo:',
        '   Marte\n   07°06′ Capricornio · 30°',
        '• 07°06′ Capricornio: su posición en el zodiaco (grados y minutos dentro '
            'del signo). Es el mismo dato que usan los firmamentos y las consultas.',
        '• 30°: su altura sobre el horizonte. 0° es el horizonte y 90° está justo '
            'sobre tu cabeza.',
        'El Sol y la Luna muestran además el azimut («az»): la dirección de '
            'brújula, medida desde el norte (0° norte, 90° este, 180° sur, 270° '
            'oeste). Sus tarjetas indican hora de salida y puesta; la Luna, también '
            'su fase y su altura máxima de hoy.',
        'Si no hay planetas sobre el horizonte, el mapa lo dice: en ese momento no '
            'se pueden ver.',
      ]),
      _Tema('Los signos y los ejes', [
        'Sobre el arco van los signos del zodiaco que están sobre el horizonte, '
            'con su símbolo, su abreviatura y cuánto les falta para ponerse. El del '
            'borde derecho se ve más tenue porque está por ponerse.',
        'Los ejes marcan los puntos clave de este instante: AC (Ascendente, el '
            'signo que sale por el este), MC (Medio Cielo, el punto más alto, con '
            'un rombo) y DC (Descendente, el que se pone por el oeste). El Fondo '
            'del Cielo (IC) está siempre bajo el horizonte, por eso se rotula '
            'aparte y atenuado.',
      ]),
      _Tema('Cómo encontrar un planeta en el cielo', [
        '1. Mira que esté sobre el arco y que la altura sea de al menos 10°: más '
            'bajo, lo tapan los edificios, los cerros o la bruma.',
        '2. Ubica la dirección: si está a la izquierda del mapa, búscalo hacia el '
            'este; a la derecha, hacia el oeste; cerca del centro, está en su punto '
            'más alto (en el hemisferio sur, hacia el norte; en el norte, hacia el '
            'sur). Para el Sol y la Luna usa el azimut con la brújula del teléfono.',
        '3. Mide la altura con la mano: con el brazo estirado, un puño cerrado '
            'cubre unos 10° de cielo. Para 30°, apila tres puños desde el '
            'horizonte.',
        '4. Busca un punto brillante que no titila: las estrellas parpadean y los '
            'planetas brillan fijo. Venus y Júpiter son los más fáciles; Marte se '
            've rojizo.',
        'Tip: revisa la nubosidad en el modo Profesional antes de salir, y usa '
            '«Explorar» con otra hora para saber cuándo un planeta estará más alto.',
      ]),
    ],
  ),
  _Seccion(
    icono: '✨',
    titulo: 'Polvo Estelar',
    resumen: 'La moneda de la app.',
    color: Color(0xFFF59E0B),
    temas: [
      _Tema('¿Qué es?', [
        'El Polvo Estelar (✨) es la moneda de Windows Demeter. Con él pagas las '
            'consultas a la inteligencia artificial y desbloqueas extras del '
            'Observatorio y de los paisajes.',
        'Tu saldo aparece en «Ver Perfil» y arriba a la derecha en las pantallas '
            'donde se gasta.',
      ]),
      _Tema('¿Cómo lo consigo?', [
        '• Comprándolo en la Tienda (botón de la tienda en tu perfil). El pago lo '
            'hace Google Play en Android o la App Store en iPhone.',
        '• Invitando amigos: en tu perfil está tu código de referido. Ganas polvo '
            'por cada amigo que se una y haga su primera consulta, y tu amigo '
            'recibe un bono de bienvenida.',
        'Si la tienda deja un pago pendiente (por ejemplo, pago en efectivo), el '
            'polvo llega cuando el pago se confirma.',
      ]),
      _Tema('¿En qué se gasta?', [
        '• Consultas: Demeter, Oráculo y Perséfone. El costo depende del nivel.',
        '• Usar un firmamento como contexto en el Oráculo (+50 ✨).',
        '• La nota astrológica IA de un firmamento.',
        '• El Estudio del cielo de un lugar (por año) y cada descarga de sus datos.',
        '• Paisajes premium y el modo rotativo del fondo animado. Estos son pagos '
            'únicos: una vez comprados, los usas en todos tus lugares.',
      ]),
      _Tema('¿Pierdo polvo si algo falla?', [
        'No. Antes de cobrar, la app siempre te muestra el precio y te pide '
            'confirmar. Una consulta solo se descuenta si la IA responde: si falla, '
            'el polvo se devuelve.',
        'Si no te alcanza el saldo, no se descuenta nada y la app te ofrece ir a '
            'la Tienda.',
      ]),
    ],
  ),
  _Seccion(
    icono: '🔭',
    titulo: 'Observatorio',
    resumen: 'Tus cielos y tus firmamentos.',
    color: Color(0xFF4FD0E7),
    temas: [
      _Tema('¿Qué es?', [
        'El Observatorio es la segunda pestaña. Arriba tiene un conmutador con dos '
            'caras: 🔭 Cielos y 🌟 Firmamentos.',
      ]),
      _Tema('🔭 Cielos', [
        'Muestra el cielo de ahora en tus lugares favoritos: clima (temperatura, '
            'humedad, viento, lluvia, presión) y astros.',
        'Para que un lugar aparezca aquí, primero guárdalo como favorito con la '
            'estrella ☆ en el mapa de la pestaña DEMETER. Sin favoritos no hay '
            'cielos que mirar ni estudiar.',
      ]),
      _Tema('Estudio del cielo', [
        'Un Estudio guarda el clima y la posición de los astros de un lugar cuatro '
            'veces al día durante un año, en los turnos de las 07, 13, 19 y 01 h '
            '(hora local del lugar).',
        'Se contrata con «Estudiar este cielo» y se paga por año. La primera '
            'captura llega en el próximo turno.',
        'En el detalle verás un resumen de los últimos días (lluvia, presión, '
            'rango de temperatura comparado con la normal del lugar) y todas las '
            'capturas agrupadas por día.',
        'Cuando vence, el estudio queda en pausa: deja de capturar, pero todo lo '
            'guardado sigue ahí, legible y descargable. Renovarlo suma un año más.',
      ]),
      _Tema('Descargar los datos', [
        'Desde el detalle de un Estudio puedes descargar todas las capturas en '
            'CSV (para hojas de cálculo) o JSON (para programas). Cada descarga se '
            'cobra aparte.',
      ]),
      _Tema('🌟 Firmamentos', [
        'Un firmamento es una carta astral: la foto de los astros del cielo en un '
            'momento y lugar, normalmente los de tu nacimiento.',
        'Para crearlo indicas fecha, hora y lugar. En su detalle verás la rueda '
            'natal, las posiciones de cada planeta y los aspectos entre ellos.',
        'Puedes escribir tus propias notas (gratis, hasta 250 caracteres) o pedir '
            'una nota astrológica IA, que cuesta polvo y siempre pide confirmación.',
        'Tus firmamentos sirven después en las Consultas: el Oráculo puede usar '
            'uno como contexto y Perséfone compara dos.',
      ]),
    ],
  ),
  _Seccion(
    icono: '🔮',
    titulo: 'Consultas',
    resumen: 'El cielo de este momento, traducido en respuestas.',
    color: Color(0xFF8B5CF6),
    temas: [
      _Tema('¿Qué son?', [
        'Las Consultas (tercera pestaña) usan inteligencia artificial sobre los '
            'datos reales del cielo y del clima de este instante. Hay tres módulos, '
            'y tú eliges cuánto de ese cielo viaja al análisis.',
      ]),
      _Tema('🌾 Demeter · el calendario de la tierra', [
        'Qué sembrar, cosechar, podar o regar hoy, cruzando el clima real de tu '
            'lugar con la estación y la fase lunar.',
        'Pasos: 1) eliges la profundidad del informe, 2) tu pregunta de faena '
            '(siembra, cosecha, riego, poda, plagas) y 3) opcionalmente qué '
            'cultivas, sin costo extra.',
        'La respuesta es tu «Informe de campo».',
      ]),
      _Tema('🔮 Oráculo · la lectura de tu día', [
        'Aplica las posiciones del cielo actual a decisiones concretas.',
        'Pasos: 1) eliges la profundidad de la lectura, 2) tu pregunta y 3) '
            'opcionalmente un firmamento guardado como contexto: añade tu Sol, '
            'Luna, Ascendente y Medio Cielo natales (+50 ✨).',
        'Si no tienes firmamentos, puedes consultar igual con el cielo actual.',
      ]),
      _Tema('💞 Perséfone · el vínculo entre dos firmamentos', [
        'Compatibilidad entre dos personas: tipo de vínculo, química, emoción y '
            'desafíos.',
        'Necesitas al menos dos firmamentos guardados. Eliges la profundidad del '
            'análisis y quién es la Persona A y la Persona B (puedes '
            'intercambiarlas).',
      ]),
      _Tema('Niveles y costo', [
        'Cada módulo tiene tres niveles de profundidad. Un nivel más alto envía '
            'más datos al análisis y cuesta más; el precio aparece en cada tarjeta.',
        'Antes de consultar verás un resumen con la pregunta, el nivel y el costo. '
            'El polvo se descuenta solo si la consulta responde.',
        'Las preguntas vienen preparadas para dar respuestas útiles y de costo '
            'estable.',
      ]),
      _Tema('Historial y detalle', [
        'Cada consulta queda guardada en el historial, debajo de la consola. Al '
            'abrir una verás la pregunta, la respuesta, el cielo de ese momento '
            '(Luna, estación, astros sobre y bajo el horizonte) y el firmamento '
            'usado, si hubo.',
        'Puedes agregar tus notas a cada consulta o eliminarla.',
        '«Respondida desde caché» quiere decir que la respuesta se reutilizó de '
            'una consulta idéntica reciente, en lugar de generarse de nuevo.',
      ]),
    ],
  ),
];

class _SeccionCard extends StatelessWidget {
  const _SeccionCard({required this.seccion});

  final _Seccion seccion;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: const Color(0xFF0F172A),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: seccion.color.withValues(alpha: 0.25)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 6),
            child: Row(
              children: [
                Text(seccion.icono, style: const TextStyle(fontSize: 26)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Semantics(
                        header: true,
                        child: Text(
                          seccion.titulo,
                          style: TextStyle(
                            color: seccion.color,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        seccion.resumen,
                        style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 12.5),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Theme(
            // Sin las líneas que ExpansionTile dibuja al abrirse.
            data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
            child: Column(
              children: [
                for (final t in seccion.temas)
                  ExpansionTile(
                    tilePadding: const EdgeInsets.symmetric(horizontal: 16),
                    childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                    expandedCrossAxisAlignment: CrossAxisAlignment.start,
                    iconColor: seccion.color,
                    collapsedIconColor: const Color(0xFF94A3B8),
                    title: Text(
                      t.titulo,
                      style: const TextStyle(
                        color: Color(0xFFF7FAFC),
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    children: [
                      for (final p in t.parrafos)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Text(
                            p,
                            style: const TextStyle(
                              color: Color(0xFFCBD5E1),
                              fontSize: 13.5,
                              height: 1.55,
                            ),
                          ),
                        ),
                    ],
                  ),
              ],
            ),
          ),
          const SizedBox(height: 6),
        ],
      ),
    );
  }
}

/// El mismo descargo que acompaña a las Consultas.
class _Aviso extends StatelessWidget {
  const _Aviso();

  @override
  Widget build(BuildContext context) {
    return const Text(
      'Aviso: los cálculos astronómicos (posiciones, horarios, fases lunares) son '
      'datos verificables. Las interpretaciones astrológicas se ofrecen con fines '
      'de entretenimiento y culturales: no sustituyen el consejo de un '
      'profesional de la salud, legal o financiero.',
      style: TextStyle(color: Color(0xFF64748B), fontSize: 11.5, height: 1.5),
    );
  }
}
