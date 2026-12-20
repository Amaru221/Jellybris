# Umbral de calidad y analizador (E10-T12)

## CI

Los jobs de Windows y Linux ejecutan:

```bash
flutter analyze lib --fatal-warnings --no-fatal-infos
```

- **Errores y warnings son fatales:** el CI falla si aparece cualquier warning
  en `lib/`.
- **Infos no fatales:** los avisos de estilo (`file_names`,
  `use_build_context_synchronously`, `prefer_interpolation_to_compose_strings`,
  etc.) se reportan pero no bloquean; se irán reduciendo en tareas de limpieza.
- Los archivos generados (`lib/**/*.g.dart`, `lib/l10n/app_localizations*.dart`)
  quedan excluidos en `analysis_options.yaml` para que sus avisos
  experimentales/de generación no ensucien el umbral.

## Estado actual de deuda (2026-12-20)

- `unused_import`, `duplicate_import`, `unused_element`, `unused_field`,
  `unused_local_variable`, `must_be_immutable`, `unnecessary_*`,
  `unawaited_return_in_try_block` y resto de **warnings reales: 0** en `lib/`.
- **`withOpacity` migrado por completo a `withValues(alpha: ...)`**.
- **`package:flutter/material.dart` migrado a `package:material_ui/material_ui.dart`**
  en `lib/` y `test/` (dependencia directa `material_ui: ^1.14.0`), con
  `MarkdownStyleSheet` adaptado en `infoScreen.dart`.
- Quedan infos no fatales, principalmente de estilo/nombres heredados y
  deprecaciones menores:
  - `window_manager` API legacy (`window_manager/legacy.dart`): no se migra a
    la API nativa todavía porque en este entorno activa un hook nativo que
    deja colgado `flutter test` (ver `workflow_state.md`); requiere validación
    específica antes de cambiarla.
  - `DropdownButtonFormField.value` → `initialValue` y `ReorderableListView.onReorder`
    → `onReorderItem` (cambios de comportamiento que se harán con tests
    dedicados).
  - `file_names` de archivos heredados de JellyBook.
