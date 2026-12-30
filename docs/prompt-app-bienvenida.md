# Prompt — App Flutter (demeter): recorrido de bienvenida

> **Cómo usarlo.** Abre Claude Code en `c:\laragon\www\demeter`, pega este archivo completo y pídele que empiece por la **Fase 1**. Ejecuta una fase por sesión, y revisa y prueba en un Android real antes de pasar a la siguiente.
>
> **Servidor ya hecho y desplegado.** Todo lo que usa este prompt está implementado, probado y en producción en `celestialWindows` (commit `bbbc7a3`, desplegado el 30-12-2026). El plan completo es `docs/plan-bienvenida.md` y el contrato, la sección «Recorrido de bienvenida» de `docs/api-app-movil.md` del servidor, ya copiado en `demeter/docs/api-app-movil.md`. Si este prompt y el contrato discrepan, **manda el contrato**.
>
> **Para probar.** En producción el recorrido está **encendido** desde el 30-12-2026 para todas las cuentas reales, pero cada cuenta lo recorre una sola vez. Para desarrollar, usa el servidor local:
>
> 1. En `celestialWindows`, `php artisan migrate` y `BIENVENIDA_ACTIVA=true` en el `.env` local.
> 2. Compila la app con `flutter run --dart-define=API_BASE=http://<IP del PC>/api`.
> 3. Usa una cuenta **nueva**: sin favoritos empieza en `lugar`; con favoritos, en `avisos`.
>
> **Antes de empezar,** mira `git status` en `demeter`: hay trabajo de otras sesiones sin commit (compartir el firmamento, consentimiento de anuncios, `MainActivity.kt`). No lo mezcles en los commits del recorrido ni lo descartes.

---

## Contexto

windowsdemeter.com tiene un **recorrido de bienvenida** para las cuentas nuevas. Lleva al usuario desde su primer lugar guardado hasta su primera consulta, regalando por el camino:

1. **Gancho (invitado).** Sobre el mapa sin sesión: «¿Este es tu cielo?». Lleva a entrar con ese lugar pendiente.
2. **Lugar.** Guardar la ubicación como primer favorito.
3. **Avisos.** Elegir qué alertas recibir: clima, catástrofes y astrológicas.
4. **Regalo.** Un **Estudio del cielo de 90 días** para ese favorito y el **firmamento de ese momento** (privado), con su **primera lectura IA gratis**. Solo con identidad verificada.
5. **Paseo.** Cielos → el Estudio regalado → el firmamento regalado → Consultas.
6. **Consulta guiada.** Se muestra qué datos del lugar usa Demeter y se hace la **primera consulta básica gratis**.
7. **Primeros pasos.** Una lista de 9 pasos con su progreso, que queda a mano hasta completarla u ocultarla.

**El estado vive en el servidor** (`users.bienvenida`): lo que el usuario haga en la web cuenta en la app y al revés. Quien ya completó o saltó el recorrido en la web no lo vuelve a ver en la app.

**La app no lo verá nunca en el WebView.** El mapa de la app es una página kiosco (`/app/mapa/…`, `vistaLively`) que no dibuja las tarjetas de la web. Por eso todo el recorrido tiene que ser **nativo**.

La app hoy, en lo que toca este prompt:

- `lib/screens/home_screen_v2.dart`: pestañas DEMETER (`UserMapTab`), OBSERVATORIO (`ObservatorioTab`) y CONSULTAS (`ConsultasScreen`).
- `lib/screens/guest_map_screen.dart`: el mapa del invitado.
- `lib/services/favorites_service.dart` (`save`, `setLandscape`) y `location_service.dart`, con la ubicación **aproximada** (desde `caf2d4b`).
- `lib/services/alerts_service.dart`: `preferences()` trae las `secciones` con sus títulos y textos.
- `lib/services/push_service.dart`: `requestPermission()` y `register()`. Hoy el permiso se pide al activar la primera alerta.
- `lib/screens/cielos_screen.dart`, `estudio_detail_screen.dart` y `firmamento_detail_screen.dart`.
- `lib/widgets/firmamento/notas.dart`: la nota IA con `costoIa`, que confirma el cobro.
- `lib/screens/consultas_screen.dart` y `lib/widgets/consultas/*`: la franja de datos (`franja_datos.dart`), los niveles, el selector de pregunta y el intersticial (`anuncio_consulta.dart`).
- `lib/screens/landscapes_screen.dart`, `lib/widgets/wallpaper_sheet.dart` (fondo animado) y `profile_screen.dart` (código de referido).
- Textos: no existe `lib/l10n`. Los textos van en constantes por pantalla en `lib/textos/`, como `consultas_textos.dart`.

## Decisiones ya tomadas (no rediscutir)

1. **Todo nativo por API**, con el patrón de las pantallas actuales. Ninguna librería nueva: ni de tutoriales ni de coach marks ni de gráficos. El resaltado del paseo se dibuja con un `Overlay` propio.
2. **El servidor decide.** Qué paso toca, si un regalo está disponible y si algo es gratis lo dice `GET /api/bienvenida`. La app **nunca** calcula gratuidades ni guarda el progreso por su cuenta.
3. **`lugar` y `regalo` se completan con datos**, no marcándolos: al guardar el favorito y al recibir el regalo. Tras cada acción, vuelve a pedir el estado.
4. **Estudio de 90 días** (`dias_estudio` del estado; no lo escribas en la app). **Regalo solo con identidad verificada:** si el estado dice `verificar`, se explica y no se entrega nada.
5. **Gratis, las dos cosas:**
   - la primera lectura IA del **firmamento regalado**;
   - la primera consulta de nivel **básico** en Demeter u Oráculo, **sin firmamento**.

   Si la IA falla, el servidor devuelve el regalo solo.
6. **El firmamento regalado es privado**, como todos.
7. **Avisos opt-in:** nada viene marcado. El texto de GDACS de la sección catástrofes («indicativo, no reemplaza a las autoridades locales») va siempre.
8. **Permiso de notificaciones en el paso de avisos**, justo después de activar alguna sección. No antes.
9. **La consulta guiada gratis no muestra el intersticial**: es la primera impresión. Las consultas siguientes, sí, como hoy.
10. **Nombres de cara al usuario:** Observatorio, Cielos, Firmamentos, Estudio del cielo y Polvo Estelar. «Carta astral» no aparece.
11. **Mismos textos que la web** (tabla del final), para que el usuario reconozca el flujo si cambia de pantalla.
12. **Coherencia visual total con la app actual:** mismos fondos, tarjetas, bordes, radios y tipografía. Nada de colores, sombras, gradientes ni fuentes nuevas. El amarillo de acento de la bienvenida es el ámbar ya usado en la app para el polvo y los avisos.

## Reglas de trabajo

- Responde y comenta **en español**, con comentarios de código breves.
- **Nunca hagas `git commit` ni `push` sin preguntar**, cada vez.
- **Ningún dato personal en URLs, logs ni analytics.** La ubicación del gancho y la del favorito son del usuario: el lugar pendiente vive en memoria (o en `flutter_secure_storage` si tiene que sobrevivir al login) y se borra al guardarlo o descartarlo. Nada de coordenadas en eventos de analytics.
- **Errores de negocio:** `422 {success: false, message}` trae un mensaje listo para el usuario. Muéstralo tal cual. Un `404` sobre algo ajeno es «no existe».
- **Apagado.** Con `activa: false` y `paso: null` no se dibuja nada del recorrido. Pasa cuando el servidor lo tiene apagado, la cuenta no es elegible o el recorrido terminó. La app no puede encenderlo.
- **«Ahora no»** esconde el recorrido hasta el próximo arranque de la app (en memoria). **«No volver a mostrar»** llama a `POST /api/bienvenida/omitir`. Los regalos siguen disponibles igual.
- Cada tarjeta mostrada marca `visto` **una sola vez** con `POST /api/bienvenida/paso`.
- **Pruebas:** `flutter analyze` en 0 y `flutter test` en verde en cada fase, con el estado del servidor simulado (JSON de ejemplo del contrato).
- Si una decisión de negocio no está aquí, **pregunta** antes de implementarla.

---

## Fase 1 — Servicio y estado

1. **Modelo `Bienvenida`** en `lib/models/bienvenida.dart`, con `activa`, `paso`, `pasos` (visto, hecho y omitido por paso), `completado`, `omitido`, `regalos` (estudio, lectura y consulta), `regaloFavorito` (id, titulo y extiende), `diasEstudio`, `favoritoId`, `estudioId` y `firmamentoId`. Más el modelo `PrimerosPasos` (`visible`, `hechos`, `total` y `pasos`: clave, hecho, url, accion, verificar y opcional).
2. **`BienvenidaService`** en `lib/services/bienvenida_service.dart`:
   - `estado({bool gancho = false})` → `GET /api/bienvenida` (con `?origen=gancho` si viene del gancho);
   - `marcar(paso, accion)`, `omitir()`, `activarAvisos(secciones)` y `abrirRegalo(favoritoId)`;
   - `primerosPasos()` y `ocultarPrimerosPasos()`.
   - Expón el último estado con un `ValueNotifier` (o el patrón que use `coin_balance.dart`), para que el mapa, Observatorio y Consultas reaccionen sin pedirlo cada uno.
3. **Cuándo se pide.** Al abrir la app con sesión y al volver a la pestaña DEMETER. También tras guardar un favorito, contratar algo o volver de una consulta. Nunca en bucle.
4. **Tests:**
   - el modelo parsea el JSON del contrato;
   - `estado(gancho: true)` manda `origen=gancho`;
   - con `activa: false` no hay paso.

## Fase 2 — Gancho, lugar, avisos y regalo

Todo como **hoja inferior** sobre el mapa (`UserMapTab`), con el estilo de `explore_place_sheet.dart`. Una cejilla «Bienvenida · paso n de 3» y un pie con «Ahora no» y «No volver a mostrar».

1. **Gancho del invitado** (`guest_map_screen.dart`):
   - A los 6 s, una tarjeta pequeña abajo: «¿Este es tu cielo?» (textos al final).
   - «Guardar este lugar» guarda la ubicación aproximada del mapa como **lugar pendiente** y abre el login.
   - Tras entrar, la primera llamada es `estado(gancho: true)`.
   - «Ahora no» la esconde 14 días (`shared_preferences`).
2. **Paso `lugar`:**
   - El punto que se ve, con su nombre sugerido editable y opcional (sin nombre lo pone el servidor), y «★ Guardar mi lugar».
   - Usa `favorites_service.save`; si había lugar pendiente del gancho, ese.
   - Al guardar, pide el estado: el servidor da `lugar` por hecho.
   - Si el usuario no está aquí, «¿No es aquí? Busca tu lugar» abre el buscador actual (`place_picker.dart`).
3. **Paso `avisos`:**
   - Tres opciones con los títulos y textos de `GET /api/avisos/preferencias` (`secciones`), ninguna marcada. La de catástrofes con su texto de GDACS.
   - «Activar avisos» → `POST /api/bienvenida/avisos` con las elegidas.
   - Si eligió alguna: `push_service.requestPermission()` y, si acepta, `register()`. Si rechaza el permiso, no insistas: los avisos quedan en la campana de la app.
   - Sin ninguna elegida, el botón dice «Saltar» y manda `[]`.
4. **Paso `regalo`:**
   - Lista de lo que recibe: «Un Estudio del cielo de {dias_estudio} días…» y «El firmamento de este momento…».
   - Con `regalos.estudio == disponible`: «🎁 Abrir mi regalo» → `POST /api/bienvenida/regalo` con `regalo_favorito.id`. Si `regalo_favorito.extiende` es `true` (todos sus favoritos ya tenían estudio), usa los textos «Regalo (extiende)». El `201` trae `estudio` y `firmamento`. Muestra «¡Listo! Ya es tuyo», con «Ver mi estudio», «Ver mi firmamento» y «Dar un paseo (1 min)».
   - Con `verificar`: el texto de verificación y un «Saltar» que marca el paso omitido.
   - Tras abrirlo, refresca el saldo y Observatorio.
5. **Tests:**
   - con `paso: lugar` aparece la hoja y guardar llama a `save`;
   - avisos manda solo lo elegido y pide permiso solo si eligió algo;
   - con `verificar` no hay botón de regalo.

## Fase 3 — Paseo

Con `paso: paseo`, la hoja del mapa invita: 🧭 «¿Damos un paseo?», con «Empezar el paseo» y «Saltar el paseo» (que marca `omitido`).

1. **Paradas**, en orden (salta las que no existan):
   1. **Cielos:** Observatorio en la cara Cielos, resaltando la tarjeta del **favorito regalado** (`favorito_id` del estado, no el primero de la lista: en una cuenta antigua pueden ser distintos), con la línea «🎁 Tu regalo está en la tarjeta de :lugar, la que late en dorado.».
   2. **Estudio:** el detalle de `estudio_id`, resaltando la cabecera.
   3. **Firmamento:** el detalle de `firmamento_id`, resaltando el botón de la nota IA.
2. **Resaltado:** un `Overlay` con un velo y un hueco de bordes redondeados alrededor del widget (por `GlobalKey`), con un borde ámbar que late suave. Respeta «reducir movimiento» (`MediaQuery.disableAnimations`): sin latido.
3. **Tarjeta del paseo** abajo, que no tapa el resaltado:
   - barras de progreso y «Paseo · n de total»;
   - título y texto de la tabla;
   - «Siguiente →» o, en la última, «Ir a consultar →», que marca `paseo` hecho y abre la pestaña CONSULTAS.
   - «Saltar el paseo» y «Cerrar».
4. Si el usuario toca otra cosa y sale del paseo, la tarjeta no vuelve hasta que regrese a la pestaña DEMETER (allí la hoja vuelve a invitar).
5. **Tests:**
   - sin estudio ni firmamento, el paseo es solo Cielos;
   - la última parada marca `paseo` hecho.

## Fase 4 — Consulta guiada y lo gratis

1. **Consulta guiada** (con `paso: consulta`, en `ConsultasScreen`):
   - Una tarjeta sobre la consola: «Esto es lo que Demeter sabe de {lugar}». Lleva las casillas de la franja de Demeter de `GET /api/consultas/contexto` (lugar, estación, luna, clima, humedad, viento, lluvia, Sol y Luna) y el texto de la tabla.
   - Con `regalos.consulta == disponible`, la nota «🎁 Tu primera consulta básica es gratis».
   - «Preguntar «{pregunta}»» deja elegidos el módulo Demeter, el nivel `basico` y **la primera pregunta del catálogo** (`preguntas.demeter[0].preguntas[0]`), y resalta el botón Consultar. No consulta solo: el usuario pulsa.
   - Esta consulta **no muestra el intersticial**.
   - Al responder bien:
     - si la respuesta trae `gratis: true`, pide el estado (el servidor ya marcó `consulta`);
     - si no, `marcar('consulta', 'hecho')`.
   - Luego, «¡Recorrido completo! 🎉», con «Ver el Observatorio» y «Volver al mapa».
2. **Lo gratis, siempre que el estado lo diga** (también fuera del recorrido):
   - **Nota IA:** si `regalos.lectura == disponible` y el firmamento abierto es `firmamento_id`, el botón dice «🔮 Tu primera lectura IA · Gratis 🎁» y **no pide confirmar el cobro**. Tras la respuesta (`gratis: true`), vuelve al rótulo normal.
   - **Consultas:** si `regalos.consulta == disponible`, el nivel básico muestra «Gratis 🎁» en vez de su precio, en Demeter y en el Oráculo sin firmamento. Con firmamento o en otro nivel, el precio de siempre.
   - Parsea `gratis` en `RespuestaConsulta` y en la respuesta de la nota IA.
   - **Nunca descuentes polvo localmente:** el saldo sale del servidor.
3. **Tests:**
   - el botón de la nota no confirma cuando es gratis;
   - el nivel básico muestra «Gratis 🎁» solo con la consulta disponible;
   - la guiada salta el intersticial.

## Fase 5 — Primeros pasos

1. **Pastilla** «🌱 3/8» en la barra de arriba de `HomeScreenV2`, junto al saldo (con el estilo de `saldo_polvo.dart`). Solo si `GET /api/bienvenida/primeros-pasos` responde `visible: true`.
2. Al tocarla, una **hoja** con:
   - «Primeros pasos · 3 de 8» y «Te quedan n pasos para conocer Demeter.»;
   - las barras de progreso (solo los pasos con `opcional: false`);
   - la lista de los 8 pasos, en el orden del servidor;
   - debajo, aparte y sin número, los pasos con `opcional: true` (hoy solo `amigo`): borde ámbar punteado, la etiqueta «EXTRA · OPCIONAL» y el botón «Invitar», que sigue aunque esté hecho (cada amigo suma). No cuentan para completar la lista;
   - al pie, «Ocultar la lista» (`POST …/ocultar`, la quita en web y app) y «Cerrar».
3. **Cada paso**, con ✓ si está hecho o con su número y un botón «Ir». Lleva a la **pantalla nativa** según la `clave`; `url` es solo de referencia web:

   | clave | Va a |
   |---|---|
   | `lugar` | pestaña DEMETER (hoja del paso lugar) |
   | `avisos` | `alerts_screen.dart`, preferencias |
   | `regalo` | con `accion: regalo`, botón «Abrir» que llama a `abrirRegalo(regaloFavorito.id)`; con `verificar: true`, «Verificar» (cómo verificar la identidad en la app) |
   | `lectura` | detalle de `firmamento_id` (o Firmamentos si no hay) |
   | `consulta` | CONSULTAS, módulo Demeter |
   | `oraculo` | CONSULTAS, módulo Oráculo |
   | `paisaje` | `landscapes_screen.dart` |
   | `fondo` | `wallpaper_sheet.dart` del primer favorito |
   | `amigo` | `profile_screen.dart`, con el código de referido y el botón compartir |

4. Se pide al abrir la app y al volver de cualquiera de esas pantallas. Cuando llegue a 8/8 o `visible: false`, la pastilla desaparece.
5. **Tests:**
   - con `visible: false` no hay pastilla;
   - «Ocultar la lista» la quita;
   - cada clave navega a su pantalla.

## Fase 6 — Verificación y cierre

1. `flutter analyze` en 0 y `flutter test` en verde.
2. **Prueba en un Android real** con una cuenta nueva, con el recorrido encendido en el servidor de pruebas. Saca capturas de:
   - el gancho;
   - los pasos 1 a 3 (también el de verificar, con una cuenta sin verificar);
   - el permiso de notificaciones;
   - las tres paradas del paseo;
   - la consulta guiada y «Recorrido completo»;
   - la nota IA gratis;
   - la pastilla y la lista de primeros pasos.
3. **Cruce web ↔ app:** completa el lugar en la web y comprueba que la app empieza en avisos. Oculta la lista en la app y comprueba que la web ya no la muestra.
4. Compara las capturas con la app actual pantalla por pantalla y ajusta hasta que no se note qué es nuevo.
5. Cierra con un resumen: qué quedó, qué textos nuevos hay (para la traducción) y qué no se pudo probar.
6. Pregunta antes de commitear y propón un commit por fase.

---

## Contrato que se usa (implementado en el servidor)

Todas las rutas con `auth:sanctum` (Bearer). El detalle está en `docs/api-app-movil.md`, sección «Recorrido de bienvenida».

| Método y ruta | Uso |
|---|---|
| `GET /api/bienvenida[?origen=gancho]` | `{success, bienvenida: Estado}`. Empieza el recorrido si la cuenta es elegible |
| `POST /api/bienvenida/paso` | `{paso, accion: visto\|hecho\|omitido}` → estado. `lugar` y `regalo` no aceptan `hecho` (422). Throttle 60/min |
| `POST /api/bienvenida/avisos` | `{secciones: [clima\|catastrofes\|astrologicos]}` → estado. `[]` = omitido. Throttle 10/min |
| `POST /api/bienvenida/omitir` | Cierra el recorrido → estado |
| `POST /api/bienvenida/regalo` | `{favorito_id}` → **201** `{success, estudio {id, titulo, expira_at}, firmamento {id, titulo}, bienvenida}`. 403 si el favorito es ajeno, 422 con `message` (ya entregado, falta verificar…). Si el favorito ya tenía estudio, le suma 90 días |
| `GET /api/bienvenida/primeros-pasos` | `{success, visible, hechos, total, oculta, completa, pasos: [{clave, hecho, url, accion, verificar, opcional}]}` (`total` sin los opcionales) |
| `POST /api/bienvenida/primeros-pasos/ocultar` | `{success, visible: false}` |
| `POST /api/user/charts/{id}/notas/ia` | Sin cambios de ruta; trae `gratis: true` si usó el regalo |
| `POST /api/oraculo/consultar` | Sin cambios de ruta; trae `gratis: true` si usó el regalo |
| `GET /api/avisos/preferencias` · `GET /api/consultas/catalogo` · `GET /api/consultas/contexto` | Los de siempre |

**Estado, en resumen:**

```
activa, paso (lugar|avisos|regalo|paseo|consulta|null),
pasos {lugar|avisos|regalo|paseo|consulta: {visto, hecho, omitido}},
completado, omitido,
regalos {estudio: disponible|verificar|no_aplica|entregado,
         lectura: disponible|verificar|no_aplica|usado,
         consulta: disponible|verificar|no_aplica|usado},
regalo_favorito {id, titulo, extiende} | null,
dias_estudio, favorito_id, estudio_id, firmamento_id
```

## Textos (los mismos de la web, `lang/es/bienvenida.php`)

| Dónde | Texto |
|---|---|
| Gancho | **¿Este es tu cielo?** Guárdalo y te avisamos de lluvias, heladas, sismos, eclipses y lunas llenas. Además te regalamos un Estudio del cielo de tu lugar. · «Guardar este lugar» · «Ahora no» |
| Comunes | «Bienvenida · paso :n de 3» · «Ahora no» · «No volver a mostrar» · «Saltar» · «Cerrar» |
| Lugar | **Guarda tu lugar.** Lo que ves es el cielo de tu ubicación actual. Guárdalo como favorito para recibir avisos y tu regalo de bienvenida. · «Ponle nombre (opcional)» (Ej.: Mi casa) · «★ Guardar mi lugar» |
| Avisos | **¿De qué quieres enterarte?** Elige qué avisos quieres recibir sobre :lugar. Puedes cambiarlo cuando quieras en Alertas. · «Activar avisos» |
| Regalo | **Tu regalo de bienvenida.** Por guardar tu lugar te regalamos: · Un Estudio del cielo de :dias días: cuatro fotos al día del clima y los astros de tu lugar. · El firmamento de este momento, con su primera lectura con IA gratis. · «🎁 Abrir mi regalo» · Verificar: «Para recibirlo, entra con Google o TikTok, o verifica tu correo.» |
| Regalo listo | **¡Listo! Ya es tuyo.** Tu estudio empieza a capturar en el próximo turno (07:00, 13:00, 19:00 o 01:00, hora de tu lugar). · «Ver mi estudio» · «Ver mi firmamento» · «Dar un paseo (1 min)» |
| Regalo (extiende) | En vez del estudio nuevo: «Tu Estudio del cielo de :lugar suma :dias días más de capturas, sin costo.» · En «¡Listo!»: «Tu estudio sigue capturando, ahora con :dias días más.» |
| Paseo | **¿Damos un paseo?** En un minuto te mostramos dónde quedó tu regalo y cómo te aconsejan Demeter y sus IAs. · «Empezar el paseo» · «Saltar el paseo» · «Paseo · :n de :total» · «Siguiente →» · «Ir a consultar →» |
| Parada Cielos | **Cielos: todos tus lugares.** Aquí ves de un vistazo el clima y el cielo de cada lugar guardado. Cada tarjeta lleva a su Estudio del cielo. |
| Parada Estudio | **Tu Estudio del cielo.** Cuatro capturas al día del clima y los astros de tu lugar. Con los días verás gráficos, récords y cómo se compara con lo normal. |
| Parada Firmamento | **El firmamento de tu lugar.** La foto de los astros en el momento en que guardaste tu lugar. Pide su lectura con IA: la primera es gratis. |
| Invitación a consultar | «Último paso» · **Tu primera consulta.** Pregúntale a Demeter qué sembrar hoy en tu lugar. La primera consulta básica es gratis. · «Ir a consultar» |
| Consulta guiada | **Esto es lo que Demeter sabe de :lugar.** Demeter y sus IAs cruzan estos datos con tu pregunta para aconsejarte qué sembrar, cosechar o cuidar. El Oráculo suma el cielo astrológico y, si quieres, tu firmamento. · «🎁 Tu primera consulta básica es gratis.» · «Preguntar «:pregunta»» · «Ahora no» · «Saltar» · Costo: «Gratis 🎁» |
| Fin | **¡Recorrido completo! 🎉** Ya sabes guardar lugares, recibir avisos y consultar a Demeter. Sigue explorando cuando quieras. · «Ver el Observatorio» · «Volver al mapa» |
| Nota IA gratis | «🔮 Tu primera lectura IA · Gratis 🎁» |
| Primeros pasos | «Primeros pasos» · «:hechos de :total» · «Te quedan :n pasos para conocer Demeter.» (1: «Te queda 1 paso…») · «Ir» · «Abrir» · «Verificar» · «Hecho» · «Ocultar la lista» · «Cerrar» · «Extra · opcional» · «Invitar» |
| Los pasos | Guarda tu lugar · Activa tus avisos · Abre tu regalo · Lee tu firmamento · Consulta a Demeter · Pregúntale al Oráculo · Prueba un paisaje · Pon tu cielo de fondo · y el extra Invita a un amigo: «Gana :premio ✨ por cada amigo que se sume con tu código.» (con sus textos cortos en `primeros.pasos` del archivo de la web) |

Para el inglés, el mismo archivo en `lang/en/bienvenida.php`.
