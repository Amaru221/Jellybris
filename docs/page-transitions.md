# Transiciones de página (Nivel 1)

Jellybris permite animar el paso de página en los lectores paginados con tres
modos configurables desde **Configuración → Apariencia → Transición de
página**:

- **Desactivada**: cambio directo sin animación.
- **Deslizar**: la página saliente se desplaza horizontal o verticalmente
  (según LTR/RTL/dirección vertical) con una sombra degradada en el borde.
- **Giro 3D de página** _(por defecto)_: una única captura de la página
  saliente se curva como una hoja alrededor del lomo y se proyecta con una
  perspectiva suave; la página destino se muestra debajo y recibe una sombra
  desplazada.

## Implementación económica

- `lib/utils/page_transition.dart`: preferencia `pageTransitionMode`
  (`disabled`/`slide`/`turn`), duraciones (220 ms giro, 200 ms deslizar;
  120/110 ms en cambios automáticos de TTS) y fallback de doble página.
- `lib/widgets/page_turn_transition.dart`:
  - `PageTurnHost` captura **una sola textura temporal** con
    `RepaintBoundary.toImage` (o una captura externa, como la del WebView EPUB)
    antes de cambiar de página; desecha la textura al terminar.
  - `PageTurnTransition` pinta el deslizamiento o un `CustomPaint`
    (`_PageCurlPainter`) que dibuja la hoja curvada en tiras verticales
    (48 tiras con solape consistente para evitar costuras), sin shaders, sin
    blur y con un único degradado de sombra/brillo.
  - Respeta `MediaQuery.disableAnimations` (reducir movimiento): sin captura
    ni animación.
  - `onPageSwitched` cambia la página destino bajo la captura; `onCommitted`
    solo se ejecuta al terminar la animación, punto en el que los lectores
    guardan el progreso.
- Precarga:
  - CBZ/CBR precachea la imagen destino antes de animar.
  - PDF precarga texto/caché de páginas vecinas; no anima con zoom activo ni
    durante zoom/paneo.
  - EPUB confía en la paginación ya calculada por Epub.js y captura el
    WebView antes de solicitar el cambio.
- **TTS**: los cambios automáticos de página del PDF usan la duración corta;
  el resaltado TTS del EPUB sigue llamando a `rendition.next/prev` directamente
  para no retrasar la frase.
- **PDF**: el resaltado de la página destino se calcula después del cambio, no
  se incluye en la captura saliente; los controles de zoom/rueda quedan
  bloqueados durante la transición.
- **EPUB**: las vueltas de página iniciadas por el usuario (teclado, swipe,
  rueda o flechas) se enrutan al puente `onPageTurn`; la doble página usa
  deslizamiento en lugar de un giro 3D de todo el pliegue y se invierte el
  sentido en RTL.
- `test/page_transition_test.dart` y `test/page_transition_integration_test.dart`
  cubren preferencias, duraciones, render del overlay, host de transición,
  commit diferido, reducción de movimiento y la integración en los lectores.
