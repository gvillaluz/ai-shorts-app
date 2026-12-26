import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../domain/interfaces/i_settings_repository.dart';
import '../domain/models/local_models.dart';

class SettingsRepository implements ISettingsRepository {
  static const String _keyWifiOnly = 'aiflix_wifi_only_downloads';
  static const String _keySubtitlesDefault = 'aiflix_subtitles_default';
  static const String _keyApiBaseUrl = 'aiflix_api_base_url';
  static const String _keyAnonDeviceId = 'aiflix_anon_device_id';

  static const String _compiledApiUrl = String.fromEnvironment('AIFLIX_API_URL');

  static String defaultPlatformApiUrl() {
    if (_compiledApiUrl.isNotEmpty) {
      return _compiledApiUrl;
    }
    return 'http://127.0.0.1:8787';
  }

  String _generateAnonymousDeviceId() {
    final rng = Random.secure();
    final bytes = List<int>.generate(12, (_) => rng.nextInt(256));
    final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    return 'dev_$hex';
  }

  @override
  Future<ViewerSettings> loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    var deviceId = prefs.getString(_keyAnonDeviceId);
    if (deviceId == null || deviceId.length < 12) {
      deviceId = _generateAnonymousDeviceId();
      await prefs.setString(_keyAnonDeviceId, deviceId);
    }

    final wifiOnly = prefs.getBool(_keyWifiOnly) ?? true;
    final subtitlesEnabled = prefs.getBool(_keySubtitlesDefault) ?? true;
    final apiUrl = prefs.getString(_keyApiBaseUrl) ?? defaultPlatformApiUrl();

    return ViewerSettings(
      wifiOnlyDownloads: wifiOnly,
      subtitlesEnabledByDefault: subtitlesEnabled,
      apiBaseUrl: apiUrl,
      anonymousDeviceId: deviceId,
    );
  }

  @override
  Future<ViewerSettings> setWifiOnlyDownloads(bool wifiOnly) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyWifiOnly, wifiOnly);
    return loadSettings();
  }

  @override
  Future<ViewerSettings> setSubtitlesEnabledByDefault(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keySubtitlesDefault, enabled);
    return loadSettings();
  }

  @override
  Future<ViewerSettings> setApiBaseUrl(String apiBaseUrl) async {
    final cleaned = apiBaseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    final prefs = await SharedPreferences.getInstance();
    if (cleaned.isEmpty) {
      await prefs.remove(_keyApiBaseUrl);
    } else {
      await prefs.setString(_keyApiBaseUrl, cleaned);
    }
    return loadSettings();
  }
}
