import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'app.dart';
import 'data/api_catalog_repository.dart';
import 'data/local_sqlite_store.dart';
import 'data/offline_download_manager.dart';
import 'data/settings_repository.dart';
import 'presentation/state/app_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);

  final settingsRepository = SettingsRepository();
  final localStore = LocalSqliteStore();
  final catalogRepository = ApiCatalogRepository(
    settingsRepository: settingsRepository,
    localStore: localStore,
  );
  final downloadManager = OfflineDownloadManager(
    catalogRepository: catalogRepository,
    localStore: localStore,
    settingsRepository: settingsRepository,
  );

  final controller = AppController(
    catalogRepository: catalogRepository,
    localStore: localStore,
    downloadManager: downloadManager,
    settingsRepository: settingsRepository,
  );

  unawaited(controller.initialize());

  runApp(AiFlixApp(controller: controller));
}
