import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tube_plus_v2/main.dart';
import 'package:tube_plus_v2/models/tubepulse_models.dart';
import 'package:tube_plus_v2/providers/tubepulse_providers.dart';
import 'package:tube_plus_v2/screens/player/player_screen.dart';
import 'package:tube_plus_v2/screens/usage/usage_screen.dart';
import 'package:tube_plus_v2/services/audio_playback_service.dart';
import 'package:tube_plus_v2/services/offline_download_service.dart';
import 'package:tube_plus_v2/services/traffic_meter_service.dart';
import 'package:tube_plus_v2/services/youtube_search_service.dart';
import 'package:tube_plus_v2/services/youtube_stream_resolver.dart';
import 'package:tube_plus_v2/theme/tubepulse_theme.dart';

class _FakeYouTubeSearchService implements YouTubeSearchService {
  @override
  Future<List<YouTubeItem>> search(
    String query, {
    required DiscoverContentFilter filter,
    required DiscoverSortOrder sortOrder,
  }) async {
    return [
      YouTubeItem(
        id: 'fake-1',
        title: '$query — Live Audio Stream',
        channel: 'TubePulse Radio',
        thumbnailUrl: '',
        publishedAt: DateTime(2026, 12, 1),
        publishedLabel: '2 days ago',
        viewCount: 12000,
      ),
    ];
  }

  @override
  void dispose() {}
}

class _FakeAudioPlaybackService implements AudioPlaybackService {
  final _playingController = StreamController<bool>.broadcast();
  final _bufferingController = StreamController<bool>.broadcast();
  final _positionController = StreamController<Duration>.broadcast();
  final _durationController = StreamController<Duration>.broadcast();
  final _progressController = StreamController<double>.broadcast();
  final _rxController = StreamController<int>.broadcast();
  final _completedController = StreamController<void>.broadcast();

  @override
  Stream<bool> get playingStream => _playingController.stream;

  @override
  Stream<bool> get bufferingStream => _bufferingController.stream;

  @override
  Stream<Duration> get positionStream => _positionController.stream;

  @override
  Stream<Duration> get durationStream => _durationController.stream;

  @override
  Stream<double> get progressStream => _progressController.stream;

  @override
  Stream<int> get rxBytesDeltaStream => _rxController.stream;

  @override
  Stream<void> get completedStream => _completedController.stream;

  @override
  Future<ResolvedMediaStream?> playItem(
    YouTubeItem item, {
    required DataSaverPreset preset,
    String streamProxyBaseUrl = '',
    Uri? overrideStreamUri,
  }) async {
    _playingController.add(true);
    return null;
  }

  @override
  Future<void> stop() async => _playingController.add(false);

  @override
  Future<void> pause() async => _playingController.add(false);

  @override
  Future<void> resume() async => _playingController.add(true);

  @override
  Future<void> seek(Duration position) async => _positionController.add(position);

  @override
  Future<void> seekRatio(double ratio) async => _progressController.add(ratio);

  @override
  Future<List<YouTubeItem>> fetchPlaylistTracks(String playlistId) async =>
      const [];

  @override
  void dispose() {
    _playingController.close();
    _bufferingController.close();
    _positionController.close();
    _durationController.close();
    _progressController.close();
    _rxController.close();
    _completedController.close();
  }
}

class _FakeTrafficMeterService extends TrafficMeterService {
  @override
  Future<TrafficDelta?> sampleDelta() async => null;
}

class _FakeOfflineDownloadService extends OfflineDownloadService {
  @override
  Future<YouTubeItem> downloadTrack(
    YouTubeItem item, {
    required DataSaverPreset preset,
    required String streamProxyBaseUrl,
    required void Function(double progress, double mbDownloaded) onProgress,
  }) async {
    onProgress(1.0, 1.2);
    return item.copyWith(
      isOffline: true,
      isDirectUrl: true,
      streamUrl: '/tmp/${item.id}.m4a',
      fileSizeBytes: 1200000,
    );
  }
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('TubePulse shell, Discover, Player, Playlists, Offline & Usage work',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          youtubeSearchServiceProvider.overrideWithValue(
            _FakeYouTubeSearchService(),
          ),
          audioPlaybackServiceProvider.overrideWithValue(
            _FakeAudioPlaybackService(),
          ),
          trafficMeterServiceProvider.overrideWithValue(
            _FakeTrafficMeterService(),
          ),
          offlineDownloadServiceProvider.overrideWithValue(
            _FakeOfflineDownloadService(),
          ),
        ],
        child: const TubePulseApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('TubePulse'), findsOneWidget);
    expect(find.text('AUDIO ONLY · ZERO VIDEO'), findsOneWidget);
    expect(find.text('Play URL'), findsOneWidget);

    // Verify Obsidian Studio dark theme tokens
    final materialApp = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(
      materialApp.darkTheme?.colorScheme.primary,
      TubePulseColors.darkPrimary,
    );
    expect(
      materialApp.darkTheme?.colorScheme.secondary,
      TubePulseColors.darkSecondary,
    );

    // Tap a recent search / quick topic chip to trigger keyless search
    expect(find.text('RECENT SEARCHES'), findsOneWidget);
    await tester.tap(find.text('Lo-fi Coding Beats').first);
    await tester.pumpAndSettle();
    expect(find.text('RECENT SEARCHES'), findsOneWidget);
    expect(find.textContaining('1 RESULTS'), findsOneWidget);

    // Play the first track and verify navigation straight to Player screen
    final playAudioBtn = find.text('Play Audio').first;
    await tester.ensureVisible(playAudioBtn);
    await tester.pumpAndSettle();
    await tester.tap(playAudioBtn);
    await tester.pump(const Duration(milliseconds: 250));

    expect(find.textContaining('NO VIDEO RENDERED'), findsOneWidget);
    expect(find.textContaining('Server: Render'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('QUEUE (1 TRACKS)'),
      250,
      scrollable: find.descendant(
        of: find.byType(PlayerScreen),
        matching: find.byType(Scrollable),
      ),
    );
    expect(find.text('QUEUE (1 TRACKS)'), findsOneWidget);

    // Navigate to Offline tab
    await tester.tap(find.text('Offline').first);
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('Offline Library'), findsOneWidget);

    // Navigate to Usage tab and confirm Backend Server Sync is removed & live data meters
    await tester.tap(find.text('Usage'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    expect(find.text('Profile, Theme & Usage'), findsOneWidget);
    expect(find.text('BACKEND SERVER SYNC'), findsNothing);
    await tester.scrollUntilVisible(
      find.text('CURRENT LIVE SESSION'),
      250,
      scrollable: find
          .descendant(
            of: find.byType(UsageScreen),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    expect(find.text('CURRENT LIVE SESSION'), findsOneWidget);
    expect(find.text('0 B'), findsNothing);

    await tester.scrollUntilVisible(
      find.text('AUDIO STREAM SERVER'),
      250,
      scrollable: find
          .descendant(
            of: find.byType(UsageScreen),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    expect(find.text('AUDIO STREAM SERVER'), findsOneWidget);
    expect(find.text('Render'), findsWidgets);

    await tester.tap(find.text('Render').last);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('Oracle (OCI)').last);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Oracle (OCI)'), findsWidgets);
  });
}
