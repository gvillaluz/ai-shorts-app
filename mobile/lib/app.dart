import 'package:flutter/material.dart';
import 'core/theme/cinema_theme.dart';
import 'presentation/shell/main_shell_screen.dart';
import 'presentation/state/app_controller.dart';

class AiFlixApp extends StatelessWidget {
  final AppController controller;

  const AiFlixApp({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'AIFlix',
      debugShowCheckedModeBanner: false,
      theme: CinemaTheme.dark(),
      darkTheme: CinemaTheme.dark(),
      themeMode: ThemeMode.dark,
      home: MainShellScreen(controller: controller),
    );
  }
}
