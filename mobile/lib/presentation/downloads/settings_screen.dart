import 'package:flutter/material.dart';
import '../../core/theme/cinema_theme.dart';
import '../../core/utils/formatters.dart';
import '../state/app_controller.dart';

class SettingsScreen extends StatefulWidget {
  final AppController controller;

  const SettingsScreen({super.key, required this.controller});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final TextEditingController _apiController;

  @override
  void initState() {
    super.initState();
    _apiController =
        TextEditingController(text: widget.controller.settings.apiBaseUrl);
  }

  @override
  void dispose() {
    _apiController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final settings = widget.controller.settings;
        final usedBytes = widget.controller.downloadManager.totalBytesUsed;
        final downloadCount =
            widget.controller.downloadManager.recordsByTargetId.length;

        return Scaffold(
          appBar: AppBar(
            title: const Text(
              'App Settings',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _sectionTitle('OFFLINE DOWNLOADS'),
              const SizedBox(height: 8),
              Card(
                child: Column(
                  children: [
                    SwitchListTile(
                      value: settings.wifiOnlyDownloads,
                      activeThumbColor: CinemaColors.accent,
                      onChanged: (value) {
                        widget.controller.updateWifiOnlyDownloads(value);
                      },
                      secondary: const Icon(Icons.wifi_rounded,
                          color: CinemaColors.cyanBadge),
                      title: const Text(
                        'Wi-Fi Only',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: const Text(
                        'Default ON. Turn off to allow downloading Series and Movies over cellular mobile data.',
                        style: TextStyle(
                            color: CinemaColors.textSecondary, fontSize: 12),
                      ),
                    ),
                    const Divider(height: 1, color: CinemaColors.border),
                    ListTile(
                      leading: const Icon(Icons.storage_rounded,
                          color: CinemaColors.textSecondary),
                      title: const Text('In-App Offline Storage Used'),
                      subtitle: Text(
                        '$downloadCount items · ${Formatters.formatBytes(usedBytes)} stored privately inside AIFlix',
                        style: const TextStyle(
                            color: CinemaColors.textSecondary, fontSize: 12),
                      ),
                    ),
                    const Divider(height: 1, color: CinemaColors.border),
                    ListTile(
                      leading: const Icon(Icons.check_circle_outline,
                          color: CinemaColors.success),
                      title: const Text('Delete Watched Downloads'),
                      subtitle: const Text(
                        'Frees phone space by removing episodes and movies you finished watching.',
                        style: TextStyle(
                            color: CinemaColors.textSecondary, fontSize: 12),
                      ),
                      onTap: () async {
                        final count = await widget.controller.downloadManager
                            .deleteWatchedDownloads();
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                count > 0
                                    ? 'Removed $count watched offline download(s).'
                                    : 'No watched downloads to remove.',
                              ),
                            ),
                          );
                        }
                      },
                    ),
                    const Divider(height: 1, color: CinemaColors.border),
                    ListTile(
                      leading: const Icon(Icons.delete_sweep_outlined,
                          color: CinemaColors.accentSoft),
                      title: const Text(
                        'Delete All Offline Downloads',
                        style: TextStyle(color: CinemaColors.accentSoft),
                      ),
                      onTap: downloadCount == 0
                          ? null
                          : () async {
                              await widget.controller.downloadManager
                                  .deleteAllDownloads();
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content:
                                        Text('All offline downloads deleted.'),
                                  ),
                                );
                              }
                            },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 22),
              _sectionTitle('PLAYBACK'),
              const SizedBox(height: 8),
              Card(
                child: SwitchListTile(
                  value: settings.subtitlesEnabledByDefault,
                  activeThumbColor: CinemaColors.accent,
                  onChanged: (value) {
                    widget.controller.updateSubtitlesDefault(value);
                  },
                  secondary: const Icon(Icons.closed_caption_outlined,
                      color: CinemaColors.textSecondary),
                  title: const Text(
                    'Closed Captions (CC) by Default',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: const Text(
                    'Automatically show .vtt subtitles on Episodes and Movies when available.',
                    style: TextStyle(
                        color: CinemaColors.textSecondary, fontSize: 12),
                  ),
                ),
              ),
              const SizedBox(height: 22),
              _sectionTitle('CATALOG SERVER CONNECTION'),
              const SizedBox(height: 8),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'AIFlix Catalog API URL',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Local Android Emulator uses http://10.0.2.2:8787. Switch to your Cloudflare Worker URL in cloud production.',
                        style: TextStyle(
                            color: CinemaColors.textSecondary, fontSize: 12),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _apiController,
                        style: const TextStyle(fontSize: 13),
                        decoration: InputDecoration(
                          filled: true,
                          fillColor: CinemaColors.surfaceElevated,
                          hintText: 'https://aiflix-api.your-subdomain.workers.dev',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide:
                                const BorderSide(color: CinemaColors.border),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Align(
                        alignment: Alignment.centerRight,
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: CinemaColors.accent,
                          ),
                          onPressed: () async {
                            await widget.controller
                                .updateApiBaseUrl(_apiController.text);
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content:
                                      Text('Catalog server updated & refreshed.'),
                                ),
                              );
                            }
                          },
                          icon: const Icon(Icons.sync_rounded, size: 17),
                          label: const Text('Save & Reconnect'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 22),
              _sectionTitle('ABOUT AIFLIX'),
              const SizedBox(height: 8),
              const Card(
                child: ListTile(
                  leading:
                      Icon(Icons.shield_outlined, color: CinemaColors.cyanBadge),
                  title: Text('100% Free · Ad-Free · Zero-Login'),
                  subtitle: Text(
                    'All Complete Series and AI Movies stream ad-free with private in-app Offline Downloads and zero account tracking.',
                    style: TextStyle(
                        color: CinemaColors.textSecondary, fontSize: 12),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _sectionTitle(String text) {
    return Text(
      text,
      style: const TextStyle(
        color: CinemaColors.textMuted,
        fontSize: 11,
        fontWeight: FontWeight.w700,
        letterSpacing: 1.0,
      ),
    );
  }
}
