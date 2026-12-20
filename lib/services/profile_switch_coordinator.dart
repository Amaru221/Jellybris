// Coordinates switching the active profile (E10-T8).
//
// Before closing the current profile's Isar database/session:
//  1. Active downloads of the previous profile are paused.
//  2. Annotation/reading/reader-settings controllers cancel timers/listeners
//     and wait for any in-flight sync of the previous profile.
// Then the profile manager switches the database/session and the controllers
// start fresh syncs for the new profile.

import 'dart:async';

import 'package:shared_preferences/shared_preferences.dart';

import 'package:jellybris/services/annotation_sync_controller.dart';
import 'package:jellybris/services/download_manager.dart';
import 'package:jellybris/services/profile_manager.dart';
import 'package:jellybris/services/reader_settings_controller.dart';
import 'package:jellybris/services/reading_sync_controller.dart';

class ProfileSwitchCoordinator {
  ProfileSwitchCoordinator._();

  static Future<void> switchToProfile({
    required String profileId,
    required String baseDataDir,
    required SharedPreferences prefs,
    DownloadManager? downloadManager,
    AnnotationSyncController? annotationSyncController,
    ReadingSyncController? readingSyncController,
    ReaderSettingsController? readerSettingsController,
  }) async {
    final downloads = downloadManager ?? DownloadManager.instance;
    final annotations =
        annotationSyncController ?? AnnotationSyncController.instance;
    final reading = readingSyncController ?? ReadingSyncController.instance;
    final readerSettings =
        readerSettingsController ?? ReaderSettingsController.instance;

    final previousProfileId = ProfileManager.instance.activeProfileId;
    if (previousProfileId != null && previousProfileId.isNotEmpty) {
      await downloads.pauseProfileTasks(previousProfileId);
    }

    await Future.wait<void>([
      annotations.resetForProfileSwitch(),
      reading.resetForProfileSwitch(),
      readerSettings.resetForProfileSwitch(),
    ]);

    try {
      await ProfileManager.instance.switchToProfile(
        profileId: profileId,
        baseDataDir: baseDataDir,
        prefs: prefs,
      );
    } catch (_) {
      // Switching failed: resume syncs for the still-active previous profile.
      unawaited(annotations.onLogin());
      unawaited(reading.onLogin());
      unawaited(readerSettings.onLogin());
      rethrow;
    }

    unawaited(annotations.onLogin());
    unawaited(reading.onLogin());
    unawaited(readerSettings.onLogin());
  }
}
