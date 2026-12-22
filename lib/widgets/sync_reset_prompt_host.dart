import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:jellybris/services/achievement_controller.dart';
import 'package:jellybris/services/annotation_sync_controller.dart';
import 'package:jellybris/services/reader_settings_controller.dart';
import 'package:jellybris/services/reading_sync_controller.dart';
import 'package:jellybris/services/sync_reset_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Shows a confirmation dialog when the plugin reports that an administrator
/// wiped the server data for the active user.
class SyncResetPromptHost extends StatefulWidget {
  final Widget child;

  const SyncResetPromptHost({super.key, required this.child});

  @override
  State<SyncResetPromptHost> createState() => _SyncResetPromptHostState();
}

class _SyncResetPromptHostState extends State<SyncResetPromptHost> {
  bool _showing = false;

  @override
  void initState() {
    super.initState();
    SyncResetService.instance.addListener(_onChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybeShow());
  }

  @override
  void dispose() {
    SyncResetService.instance.removeListener(_onChanged);
    super.dispose();
  }

  void _onChanged() {
    _maybeShow();
  }

  Future<void> _maybeShow() async {
    if (_showing || !mounted) return;
    final prompt = SyncResetService.instance.pending;
    if (prompt == null) return;
    _showing = true;
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) {
      _showing = false;
      return;
    }
    final wipe = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Datos borrados en el plugin'),
        content: const Text(
          'El administrador ha borrado los datos del plugin. '
          '¿Quieres borrar también los datos sincronizados de este dispositivo?\n\n'
          'No se borrarán los libros descargados.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Mantener datos locales'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Borrar datos locales'),
          ),
        ],
      ),
    );
    if (wipe == true) {
      await SyncResetService.instance.wipeLocalData(prefs: prefs);
      unawaited(AchievementController.instance.refresh());
      unawaited(ReadingSyncController.instance.syncNow());
      unawaited(AnnotationSyncController.instance.syncNow());
      unawaited(ReaderSettingsController.instance.syncNow());
    } else {
      await SyncResetService.instance.keepLocalData(prefs: prefs);
    }
    _showing = false;
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
