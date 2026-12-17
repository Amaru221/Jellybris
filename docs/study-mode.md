# Modo estudio (flashcards) — E9-T1

El modo estudio convierte tus subrayados y notas en tarjetas de repaso con
repetición espaciada, funciona completamente offline y guarda sus datos en Isar.

## Acceso

**Configuración → Modo estudio (flashcards)**.

## Crear tarjetas

- **Crear desde anotaciones**: recorre los subrayados y notas del usuario
  (los marcadores sin nota se omiten), crea una tarjeta por anotación y usa el
  título del libro como nombre de mazo (`General` si no se encuentra el libro).
  No duplica tarjetas ya generadas desde la misma anotación.
  - Pregunta: texto seleccionado o, si solo hay nota, una pregunta genérica.
  - Respuesta: la nota; si no hay nota, el texto seleccionado.
- **Nueva tarjeta / editar**: pregunta, respuesta y mazo editables manualmente.
- **Eliminar**: borra la tarjeta y su historial de repasos.

## Algoritmo de repetición espaciada

Variante compacta de SM-2 con cuatro valoraciones:

| Botón | Valor | Calidad SM-2 | Efecto |
| --- | --- | --- | --- |
| Otra vez | 0 | 0 | Reinicia repeticiones, suma un fallo y programa a los 10 minutos |
| Difícil | 1 | 3 | Intervalo corto (1 día, 2 días, luego `intervalo × facilidad × 0.8`) |
| Bien | 2 | 4 | Progresión estándar (1 día, 6 días, luego `intervalo × facilidad`) |
| Fácil | 3 | 5 | Progresión más larga (4 días, 9 días, luego `intervalo × facilidad × 1.3`) |

La facilidad se actualiza con la fórmula SM-2
`EF' = EF + (0.1 - (5-q) × (0.08 + (5-q) × 0.02))` y se limita al rango
`[1.3, 3.0]`. La implementación pura está en `lib/services/study_scheduler.dart`.

## Sesión de repaso y estadísticas

- La sesión muestra las tarjetas pendientes (dueAt ≤ ahora), pregunta,
  **Mostrar respuesta**, valoración y **Saltar**.
- Cada repaso se registra en `StudyReviewLog` para calcular:
  - total de tarjetas, pendientes y repasadas hoy;
  - precisión histórica (porcentaje de repasos que no son «Otra vez»).
- Filtro por mazo con contador pendientes/total.

## Persistencia y exportación

- Colecciones Isar `StudyCard` y `StudyReviewLog`
  (`lib/models/study_card.dart`), aisladas por `userId`.
- **Exportar/Importar mazos (JSON)** desde el menú de la pantalla de estudio
  (`format: jellybris-study-decks`, versión 1) como sincronización manual
  opcional entre dispositivos; la importación evita colisiones de id.
