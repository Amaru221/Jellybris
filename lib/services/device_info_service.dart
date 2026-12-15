// Platform-aware device identity used when authenticating with Jellyfin.
// Keeps direct `device_info_plus` usage out of the UI/providers.

import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';

class DeviceIdentity {
  final String name;
  final String id;

  const DeviceIdentity({required this.name, required this.id});
}

class DeviceInfoService {
  static Future<DeviceIdentity> getCurrent() async {
    String name = _fallbackName();
    String id = _fallbackId();

    try {
      final deviceInfo = DeviceInfoPlugin();
      if (Platform.isAndroid) {
        final info = await deviceInfo.androidInfo;
        name = info.model;
        id = 'Android ${info.version.release}';
      } else if (Platform.isIOS) {
        final info = await deviceInfo.iosInfo;
        name = info.name;
        id = info.identifierForVendor ?? 'Unknown Device id';
      } else if (Platform.isWindows) {
        final info = await deviceInfo.windowsInfo;
        name = info.computerName.isNotEmpty ? info.computerName : 'Windows PC';
        id = 'Jellybris-Windows-${info.computerName}';
      } else if (Platform.isLinux) {
        final info = await deviceInfo.linuxInfo;
        name = info.prettyName.isNotEmpty ? info.prettyName : 'Linux PC';
        final machineId = info.machineId ?? '';
        id = 'Jellybris-Linux-${machineId.isNotEmpty ? machineId : info.name}';
      } else if (Platform.isMacOS) {
        final info = await deviceInfo.macOsInfo;
        name = info.computerName.isNotEmpty ? info.computerName : 'Mac';
        id = 'Jellybris-macOS-${info.computerName}';
      }
    } catch (_) {
      // Fall back to safe defaults if the platform plugin is unavailable.
    }

    return DeviceIdentity(name: name, id: id);
  }

  static String _fallbackName() {
    if (Platform.isAndroid) return 'Android device';
    if (Platform.isIOS) return 'iOS device';
    if (Platform.isWindows) return 'Windows PC';
    if (Platform.isLinux) return 'Linux PC';
    if (Platform.isMacOS) return 'Mac';
    return 'Unknown Device';
  }

  static String _fallbackId() => 'Jellybris-${Platform.operatingSystem}';
}
