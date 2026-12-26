import 'package:flutter/material.dart';
import '../../core/theme/cinema_theme.dart';
import '../browse/browse_screen.dart';
import '../downloads/downloads_screen.dart';
import '../for_you/for_you_screen.dart';
import '../state/app_controller.dart';

class MainShellScreen extends StatelessWidget {
  final AppController controller;

  const MainShellScreen({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final downloadCount =
            controller.downloadManager.recordsByTargetId.length;

        return Scaffold(
          body: IndexedStack(
            index: controller.currentTabIndex,
            children: [
              ForYouScreen(
                controller: controller,
                isVisibleTab: controller.currentTabIndex == 0,
              ),
              BrowseScreen(controller: controller),
              DownloadsScreen(controller: controller),
            ],
          ),
          bottomNavigationBar: NavigationBar(
            selectedIndex: controller.currentTabIndex,
            onDestinationSelected: controller.setTab,
            height: 64,
            destinations: [
              const NavigationDestination(
                icon: Icon(Icons.smart_display_outlined),
                selectedIcon: Icon(Icons.smart_display_rounded),
                label: 'For You',
              ),
              const NavigationDestination(
                icon: Icon(Icons.video_library_outlined),
                selectedIcon: Icon(Icons.video_library_rounded),
                label: 'Browse',
              ),
              NavigationDestination(
                icon: Badge(
                  isLabelVisible: downloadCount > 0,
                  backgroundColor: CinemaColors.cyanBadge,
                  textColor: Colors.black,
                  label: Text('$downloadCount'),
                  child: const Icon(Icons.download_for_offline_outlined),
                ),
                selectedIcon: Badge(
                  isLabelVisible: downloadCount > 0,
                  backgroundColor: CinemaColors.cyanBadge,
                  textColor: Colors.black,
                  label: Text('$downloadCount'),
                  child: const Icon(Icons.download_for_offline_rounded),
                ),
                label: 'Downloads',
              ),
            ],
          ),
        );
      },
    );
  }
}
