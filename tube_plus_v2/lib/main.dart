import 'package:audio_service/audio_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tube_plus_v2/providers/tubepulse_providers.dart';
import 'package:tube_plus_v2/router/app_router.dart';
import 'package:tube_plus_v2/services/background_audio_handler.dart';
import 'package:tube_plus_v2/services/local_storage_service.dart';
import 'package:tube_plus_v2/theme/tubepulse_theme.dart';
import 'package:tube_plus_v2/utils/app_logger.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  FlutterError.onError = (details) {
    AppLogger.error(
      'FlutterError',
      details.exceptionAsString(),
      details.exception,
      details.stack,
    );
    FlutterError.presentError(details);
  };

  PlatformDispatcher.instance.onError = (error, stack) {
    AppLogger.error('PlatformError', 'Uncaught async error', error, stack);
    return false;
  };

  AudioPlayer? sharedPlayer;
  TubePulseAudioHandler? audioHandler;

  if (!kIsWeb) {
    sharedPlayer = AudioPlayer();
    try {
      audioHandler = await AudioService.init<TubePulseAudioHandler>(
        builder: () => TubePulseAudioHandler(sharedPlayer!),
        config: const AudioServiceConfig(
          androidNotificationChannelId: 'com.example.tube_plus_v2.channel.audio',
          androidNotificationChannelName: 'TubePulse Audio',
          androidNotificationOngoing: true,
          androidStopForegroundOnPause: true,
        ),
      );
      AppLogger.info('AudioService', 'Initialized background audio service.');
    } catch (e, s) {
      AppLogger.error(
        'AudioService',
        'Failed to initialize AudioService background handler',
        e,
        s,
      );
    }
  }

  final lastPlayerState = await LocalStorageService().loadLastPlayerState();

  runApp(
    ProviderScope(
      overrides: [
        initialLastPlayerStateProvider.overrideWithValue(lastPlayerState),
        if (sharedPlayer != null)
          sharedAudioPlayerProvider.overrideWithValue(sharedPlayer),
        if (audioHandler != null)
          audioHandlerProvider.overrideWithValue(audioHandler),
      ],
      child: const TubePulseApp(),
    ),
  );
}

class TubePulseApp extends ConsumerWidget {
  const TubePulseApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(appRouterProvider);
    final themeMode = ref.watch(themeModeProvider);

    return MaterialApp.router(
      title: 'TubePulse',
      debugShowCheckedModeBanner: false,
      theme: TubePulseTheme.light(),
      darkTheme: TubePulseTheme.dark(),
      themeMode: themeMode,
      routerConfig: router,
    );
  }
}
