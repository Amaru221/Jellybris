# Lectura en voz alta (TTS) y ayudas al texto (E8-T2 / E8-T3)

## Lectura en voz alta (TTS)

Implementada en `lib/services/tts_service.dart` con la interfaz independiente
`TtsEngine`, el controlador `TtsController` y la UI compartida
`lib/widgets/tts_panel.dart` (`TtsPanel` y `TtsMiniBar`).

### Plataformas y degradación

- El motor por defecto envuelve `flutter_tts` (Android, iOS, macOS, Windows y
  Web).
- En Linux el lector EPUB clásico (D-10) usa `UnsupportedTtsEngine`: el botón
  TTS sigue visible, pero el panel muestra un aviso claro («Lectura en voz
  alta no disponible… puedes seguir leyendo») y ninguna función de lectura se
  ve afectada. Integrar la voz del sistema en Linux queda como mejora futura.
- Si el plugin no está disponible o falla la inicialización, el controlador
  pasa a estado no soportado con el mismo aviso, sin bloquear el lector.

### Funciones

- **EPUB**: botón TTS en la barra superior que abre el panel con selección de
  capítulo (índice del libro), texto seleccionado si existe y texto del
  capítulo actual.
  - El texto de un capítulo del índice se pide con
    `window.JellybrisReader.requestChapterText(id, href)`. Como cargar el
    capítulo es asíncrono, `reader.js` no devuelve un `Promise` por
    `evaluateJavascript` (WebView2 lo serializaría como `"{}"`), sino que
    responde mediante el handler `onChapterText`; Dart espera un `Completer`
    con timeout de 15 s, valida que el resultado no sea `{}`/`undefined`/solo
    signos y lo cachea por `href`.
  - El capítulo actual se obtiene de forma síncrona con
    `window.JellybrisReader.getCurrentChapterText()`.
  - La extracción (`extractReadableTextFromDocument`) clona el documento,
    elimina `script`, `style`, `noscript`, `svg`, `canvas`, `template`, `nav`
    y elementos ocultos, y normaliza espacios y caracteres invisibles. Si
    `book.load()` falla se intenta cargar la sección desde el `spine`.
  - Si un capítulo no tiene texto legible se muestra «No se encontró texto
    para leer en esta sección» en lugar de leer caracteres basura.
- **PDF**: botón TTS en la barra superior con selección de página y texto
  seleccionado; el texto de cada página se obtiene con
  `PdfPage.loadText()` de pdfrx.
- **Selección**: la acción «Leer en voz alta» está en el menú contextual de
  selección de EPUB (hoja de acciones) y PDF (menú contextual de pdfrx).
- **Controles**: reproducir/pausar, fragmento anterior/siguiente, detener,
  velocidad (0,5x–2,0x) e idioma/voz del sistema. La barra compacta
  `TtsMiniBar` aparece mientras hay reproducción activa con estado y
  controles rápidos.
- **Estado en la UI**: «Listo para leer», «Reproduciendo n/total · título»,
  «En pausa», con el fragmento actual y errores del motor.
- **Modo audiolibro**: antes de enviar texto al motor, `buildTtsUtterances`,
  `splitTextForTts` y `sanitizeTextForSpeech` (`lib/services/tts_service.dart`)
  preparan el texto para voz:
  - generan locuciones (`TtsUtterance`) con el texto original de la frase
    (`sentenceText`) para resaltarla y el texto limpio (`speechText`) para el
    motor;
  - trocean por párrafos, frases y cláusulas (coma, punto y coma, dos puntos,
    raya) y respetan límites de palabras (`maxChars` 240 por defecto);
  - insertan pausas reales entre locuciones: coma 170 ms, punto y coma 280 ms,
    final de frase 360 ms y final de párrafo 520 ms (`pauseAfter`), escaladas
    con la velocidad de reproducción; el controlador espera la pausa antes de
    reproducir la siguiente locución;
  - eliminan puntos, comas, comillas, paréntesis, corchetes, guiones, signos
    de apertura/cierre, barras, asteriscos y cualquier símbolo que el motor
    pudiera vocalizar como «punto», «coma», «comillas» o «llave»;
  - convierten decimales y separadores de miles a palabras (`3,14` → «3 coma
    14», `1.000` → «1000», `2.5` → «2 point 5» en inglés), así como `%`, `&`,
    `+`, `°`, `€`, `$`, `=`, `×`, `÷`, etc.;
  - expanden abreviaturas comunes en español e inglés (`Sra.`, `Dr.`,
    `EE. UU.`, `p. ej.`, `etc.`, `Mr.`, `e.g.`, `i.e.`…);
  - eliminan URLs, correos (se sustituyen por «enlace»/«correo electrónico»),
    marcadores de notas `[1]`, enlaces Markdown, ligaduras, entidades HTML,
    guiones de partición de línea y caracteres invisibles;
  - el texto visible del lector y las anotaciones no se modifican: la
    limpieza solo afecta a lo que recibe el motor TTS.
- **Resaltado y cambio de página automático**:
  - EPUB: `window.JellybrisReader.ttsHighlightSentence(texto)` busca la frase
    original en el documento del capítulo, la envuelve en
    `span.jb-tts-highlight` con fondo ámbar, y avanza/retrocede páginas con
    `rendition.next()`/`prev()` hasta que el resaltado queda visible;
    `clearTtsHighlight()` lo limpia al detener o terminar. El lector EPUB
    escucha al controlador TTS y llama a estas funciones al cambiar de frase.
  - PDF: `lib/utils/tts_text_highlight.dart` localiza la frase en el texto
    extraído de la página (`findNormalizedTextMatch`), agrupa los rectángulos
    de caracteres en líneas normalizadas y el lector navega a la página
    correspondiente y dibuja el resaltado ámbar como overlay.
  - Al iniciar un capítulo o página desde el panel TTS se navega primero a esa
    sección (`TtsSegment.onActivate`).
- El panel avisa de que está en modo audiolibro y de que se omiten los signos
  de puntuación; si tras limpiar no queda texto (por ejemplo un `{}` suelto),
  se informa de que no hay texto para leer en lugar de vocalizar símbolos.
- Preferencias guardadas en `SharedPreferences`: `ttsSpeechRate`,
  `ttsLanguage`, `ttsVoice`.

### Privacidad

La lectura en voz alta usa la voz instalada en el dispositivo. No envía texto
a Internet ni depende de los servicios externos de las ayudas al texto.

## Diccionario, traducción y Wikipedia

Implementadas en `lib/services/reading_lookup_service.dart`
(`ReadingLookupService`, `LookupSettings`, `LookupResult`) y en el diálogo
`lib/widgets/lookup_dialog.dart`.

### Acciones de selección

Al seleccionar texto en EPUB o PDF (y en el menú «Más opciones» del EPUB
clásico de Linux) aparecen:

- **Definir**: `GET https://api.dictionaryapi.dev/api/v2/entries/<idioma>/<palabra>`
  (por defecto inglés; se muestran hasta 8 acepciones con ejemplo).
- **Traducir**: `GET https://api.mymemory.translated.net/get?q=...&langpair=origen|destino`
  con idioma de origen y destino seleccionables.
- **Buscar en Wikipedia**: búsqueda en la API MediaWiki del idioma elegido y
  resumen con `GET /api/rest_v1/page/summary/<título>`, con botón para abrir
  el artículo en el navegador.

### Privacidad y control

- Solo se envía a Internet el texto seleccionado y los parámetros de idioma.
- El diálogo muestra un aviso de privacidad y permite desactivar los
  servicios externos o la caché en el momento.
- En **Configuración → Ayudas a la lectura** hay interruptores para:
  - **Servicios externos** (`lookupExternalEnabled`): si se desactiva, las
    acciones no hacen ninguna petición de red y el diálogo explica cómo
    volver a activarlos.
  - **Caché de consultas** (`lookupCacheEnabled`): guarda hasta 80 resultados
    en `SharedPreferences` (`readingLookupCache:v1`) para reabrirlos sin
    conexión; el resultado cacheado se indica con la etiqueta «Caché».
  - Idiomas por defecto de diccionario, traducción (origen/destino) y
    Wikipedia.

### Sin conexión y errores

- Los fallos de red (`DioException` de conexión/timeout, `SocketException`,
  `TimeoutException`) se convierten en un mensaje claro de «Sin conexión…»
  con opción de reintentar; el lector y las anotaciones siguen funcionando.
- Errores `404`, `429`, `5xx`, respuestas mal formadas, texto vacío o
  traducción con idiomas iguales tienen mensajes específicos.

### Pruebas

- `test/tts_service_test.dart`: troceado de texto y modo audiolibro
  (puntuación, comillas, decimales, símbolos, abreviaturas, URLs, entidades,
  iniciales), inicialización, estado no soportado, avance por fragmentos,
  pausa/reanudación, saltos, detener, idioma/voz/velocidad, errores del motor
  y envío al motor ya saneado (incluido `{}` vacío).
- `test/tts_panel_test.dart`: panel TTS (selección de capítulo, controles,
  estado), aviso de no disponible y barra compacta.
- `test/reading_lookup_service_test.dart`: ajustes, definición, traducción,
  Wikipedia, caché, servicios desactivados, sin conexión y selección vacía.
- `test/lookup_dialog_test.dart`: resultados, cambio de idioma, error offline
  con reintento, servicios desactivados y conmutador de privacidad.
- `test/reading_aids_integration_test.dart`: presencia de acciones y botones
  en EPUB, PDF, EPUB clásico y Configuración.
