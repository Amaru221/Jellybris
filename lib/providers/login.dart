// Login against Jellyfin using the Tentacle API client.

import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:package_info_plus/package_info_plus.dart' as package_info;
import 'package:isar/isar.dart';
import 'package:jellybook/l10n/app_localizations.dart';
import 'package:jellybook/models/login.dart';
import 'package:jellybook/utils/app_paths.dart';
import 'package:tentacle/tentacle.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:jellybook/variables.dart';
import 'package:sentry_flutter/sentry_flutter.dart';

class LoginProvider {
  final String url;
  final String username;
  final String password;

  LoginProvider({
    required this.url,
    required this.username,
    required this.password,
  });

  /// Attempts to authenticate and returns "true" on success or a localized
  /// error message ready to be displayed on the login screen.
  static Future<String> loginStatic(
    String url,
    String username,
    BuildContext context, [
    String password = "",
  ]) async {
    logger.d("LoginStatic called");
    const storage = FlutterSecureStorage();
    final BuildContext _context = context;
    const _client = "JellyBook";
    String _device = "Windows PC";
    String _deviceId = "JellyBook-Windows";

    if (username.trim().isEmpty) {
      return AppLocalizations.of(_context)?.invalidCredentials ??
          "Incorrect username or password";
    }

    // Get a human-friendly device name per platform.
    try {
      final DeviceInfoPlugin deviceInfo = DeviceInfoPlugin();
      if (Platform.isAndroid) {
        final info = await deviceInfo.androidInfo;
        _device = info.model;
        _deviceId = "Android ${info.version.release}";
      } else if (Platform.isIOS) {
        final info = await deviceInfo.iosInfo;
        _device = info.name;
        _deviceId = info.identifierForVendor ?? "Unknown Device id";
      } else if (Platform.isWindows) {
        final info = await deviceInfo.windowsInfo;
        _device = info.computerName.isNotEmpty ? info.computerName : "Windows PC";
        _deviceId = "JellyBook-Windows-${info.computerName}";
      } else if (Platform.isLinux || Platform.isMacOS) {
        _device = Platform.isMacOS ? "Mac" : "Linux PC";
        _deviceId = "JellyBook-${Platform.operatingSystem}";
      }
    } catch (e) {
      logger.w("Could not read device info: $e");
    }

    final package_info.PackageInfo packageInfo =
        await package_info.PackageInfo.fromPlatform();
    final String _version = packageInfo.version;

    String _url = normalizeServerUrl(url);
    logger.d("Attempting to login to $_url");

    // Validate URL: accept "host:port" (normalized above) and full URLs.
    final Uri? parsed = Uri.tryParse(_url);
    final bool valid = parsed != null &&
        (parsed.scheme == 'http' || parsed.scheme == 'https') &&
        parsed.host.isNotEmpty;
    if (!valid) {
      logger.e("URL is not valid: $_url");
      if (!_url.toLowerCase().startsWith("http")) {
        return AppLocalizations.of(_context)?.noHttp ??
            "URL does not start with http:// or https://";
      }
      if (!_url.contains(".") && _url != 'localhost') {
        return AppLocalizations.of(_context)?.noDot ?? "URL does not contain a .";
      }
      return AppLocalizations.of(_context)?.invalidUrl ??
          "URL is not valid. Please check the URL and try again.";
    }

    final api = Tentacle(basePathOverride: _url);
    final apiInstance = api.getAuthenticationApi();
    Response<AuthenticationResult> response;

    try {
      final authenticateUserByNameRequest = AuthenticateUserByName((b) => b
        ..username = username.trim()
        ..pw = password);
      final headers = getHeaders(_url, _client, _device, _deviceId, _version);
      response = await apiInstance.authenticateUserByName(
        authenticateUserByName: authenticateUserByNameRequest,
        headers: headers,
      );
      logger.d("Status Code: ${response.statusCode}");
    } catch (e, s) {
      final prefs = await SharedPreferences.getInstance();
      final bool useSentry = prefs.getBool('useSentry') ?? false;
      if (useSentry) await Sentry.captureException(e, stackTrace: s);
      logger.e("Login error: $e");
      return _friendlyNetworkError(e, context);
    }

    if (response.statusCode == 200 && response.data != null) {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setString("server", _url);
      await prefs.setString("accessToken", response.data?.accessToken ?? "");
      await prefs.setString("UserId", response.data?.user?.id ?? "");
      await prefs.setString("ServerId", response.data?.serverId ?? "");
      await prefs.setString("username", username.trim());
      await prefs.setString("client", _client);
      await prefs.setString("device", _device);
      await prefs.setString("deviceId", _deviceId);
      await prefs.setString("version", _version);
      await prefs.setString("comicsId", "");

      // Store credentials securely (Windows Credential Manager on Windows).
      try {
        await storage.write(key: "server", value: _url);
        await storage.write(key: "username", value: username.trim());
        await storage.write(key: "password", value: password);
        await storage.write(
            key: "accessToken", value: response.data?.accessToken ?? "");
        await storage.write(
            key: "ServerId", value: response.data?.serverId ?? "");
        await storage.write(
          key: "UserId",
          value: response.data?.sessionInfo?.userId ?? "",
        );
        await storage.write(key: "client", value: _client);
        await storage.write(key: "device", value: _device);
        await storage.write(key: "deviceId", value: _deviceId);
        await storage.write(key: "version", value: _version);
      } catch (e) {
        logger.w("Secure storage unavailable, using preferences only: $e");
      }

      // Save the login for automatic sign-in, replacing any previous account.
      final isar = Isar.getInstance();
      if (isar != null) {
        final previous = await isar.logins.where().findAll();
        await isar.writeTxn(() async {
          await isar.logins.deleteAll(previous.map((e) => e.isarId).toList());
          await isar.logins.put(Login(
            serverUrl: _url,
            username: username.trim(),
            password: password,
          ));
        });
      }
      logger.d("Login successful");
      return "true";
    }

    final int? code = response.statusCode;
    logger.e("Login failed with status $code");
    switch (code) {
      case 401:
        return AppLocalizations.of(_context)?.invalidCredentials ??
            "Incorrect username or password";
      case 404:
        return AppLocalizations.of(_context)?.serverNotFound ??
            "Server not found\nPlease check the URL";
      case 407:
        return AppLocalizations.of(_context)?.proxyAuthRequired ??
            "Proxy authentication required\nPlease check the server logs";
      case 408:
        return AppLocalizations.of(_context)?.requestTimeout ??
            "Request timeout\nPlease check the server logs";
      case 418:
        return AppLocalizations.of(_context)?.dontBrewCoffee ??
            "Do not brew coffee with me. I am a teapot";
      case 500:
        return AppLocalizations.of(_context)?.serverError ??
            "Server error\nPlease check the server logs";
      case 502:
        return AppLocalizations.of(_context)?.badGateway ??
            "Bad gateway\nPlease check the server logs";
      default:
        return (AppLocalizations.of(_context)?.error ?? "Error:") + " $code";
    }
  }

  static String _friendlyNetworkError(Object error, BuildContext context) {
    if (error is DioException) {
      final status = error.response?.statusCode;
      if (status == 401) {
        return AppLocalizations.of(context)?.invalidCredentials ??
            "Incorrect username or password";
      }
      if (status == 404) {
        return AppLocalizations.of(context)?.serverNotFound ??
            "Server not found\nPlease check the URL";
      }
      if (error.type == DioExceptionType.connectionTimeout ||
          error.type == DioExceptionType.receiveTimeout ||
          error.type == DioExceptionType.sendTimeout) {
        return AppLocalizations.of(context)?.requestTimeout ??
            "Request timeout\nPlease check the server logs";
      }
      if (error.type == DioExceptionType.connectionError ||
          error.type == DioExceptionType.unknown) {
        return AppLocalizations.of(context)?.serverNotFound ??
            "Server not found\nPlease check the URL";
      }
    }
    if (error is SocketException) {
      return AppLocalizations.of(context)?.serverNotFound ??
          "Server not found\nPlease check the URL";
    }
    return (AppLocalizations.of(context)?.error ?? "Error:") + " $error";
  }
}

// Headers depend on whether the URL is http or https.
Map<String, String> getHeaders(
  String url,
  String client,
  String device,
  String deviceId,
  String version,
) {
  final Map<String, String> headers = {
    "Accept": "application/json",
    "Accept-Language": "en-US,en;q=0.5",
    "Authorization":
        'MediaBrowser Client="$client", Device="$device", DeviceId="$deviceId", Version="$version"',
    "Content-Type": "application/json",
  };
  if (url.startsWith("https://")) {
    headers.addAll({
      "Accept-Encoding": "gzip, deflate",
      "Origin": url,
      "Connection": "keep-alive",
    });
  } else {
    headers["Origin"] = url;
  }
  return headers;
}
