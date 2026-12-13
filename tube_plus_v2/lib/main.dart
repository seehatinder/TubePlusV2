import 'dart:ui';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tube_plus_v2/providers/tubepulse_providers.dart';
import 'package:tube_plus_v2/router/app_router.dart';
import 'package:tube_plus_v2/theme/tubepulse_theme.dart';
import 'package:tube_plus_v2/utils/app_logger.dart';

void main() {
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

  runApp(const ProviderScope(child: TubePulseApp()));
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
