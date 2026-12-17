import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/audio/reader_audio_controller.dart';
import 'core/database/app_database.dart';
import 'core/providers.dart';
import 'core/theme/app_theme.dart';
import 'features/home/home_shell_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Seed starter guide book & default collections on first launch
  await AppDatabase.instance.seedSampleBookIfEmpty();
  await AppDatabase.instance.seedDefaultCollectionsIfEmpty();

  // Initialize background audio handler
  VoxAudioHandler? audioHandler;
  try {
    audioHandler = await AudioService.init(
      builder: () => VoxAudioHandler(),
      config: const AudioServiceConfig(
        androidNotificationChannelId: 'com.voxreader.channel.audio',
        androidNotificationChannelName: 'VoxReader Playback',
        androidNotificationOngoing: true,
      ),
    );
  } catch (_) {
    audioHandler = null;
  }

  runApp(
    ProviderScope(
      overrides: [
        audioHandlerProvider.overrideWithValue(audioHandler),
      ],
      child: const VoxReaderApp(),
    ),
  );
}

class VoxReaderApp extends StatelessWidget {
  const VoxReaderApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'VoxReader',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme(),
      home: const HomeShellScreen(),
    );
  }
}
