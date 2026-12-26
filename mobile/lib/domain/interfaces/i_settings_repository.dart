import '../models/local_models.dart';

abstract interface class ISettingsRepository {
  Future<ViewerSettings> loadSettings();
  Future<ViewerSettings> setWifiOnlyDownloads(bool wifiOnly);
  Future<ViewerSettings> setSubtitlesEnabledByDefault(bool enabled);
  Future<ViewerSettings> setApiBaseUrl(String apiBaseUrl);
}
