import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tube_plus_v2/models/tubepulse_models.dart';
import 'package:tube_plus_v2/providers/backend_playlist_download_provider.dart';
import 'package:tube_plus_v2/providers/download_queue_provider.dart';
import 'package:tube_plus_v2/providers/tubepulse_providers.dart';
import 'package:tube_plus_v2/services/audio_playback_service.dart';
import 'package:tube_plus_v2/services/youtube_search_service.dart';
import 'package:tube_plus_v2/services/youtube_stream_resolver.dart';

class _TrackingAudioService implements AudioPlaybackService {
  int playItemCalls = 0;
  int stopCalls = 0;

  @override
  Stream<bool> get playingStream => const Stream.empty();
  @override
  Stream<bool> get bufferingStream => const Stream.empty();
  @override
  Stream<Duration> get positionStream => const Stream.empty();
  @override
  Stream<Duration> get durationStream => const Stream.empty();
  @override
  Stream<double> get progressStream => const Stream.empty();
  @override
  Stream<int> get rxBytesDeltaStream => const Stream.empty();
  @override
  Stream<void> get completedStream => const Stream.empty();

  @override
  Future<ResolvedMediaStream?> playItem(
    YouTubeItem item, {
    required DataSaverPreset preset,
    String streamProxyBaseUrl = '',
    Uri? overrideStreamUri,
  }) async {
    playItemCalls++;
    return null;
  }

  @override
  Future<void> pause() async {}
  @override
  Future<void> resume() async {}
  @override
  Future<void> seek(Duration position) async {}
  @override
  Future<void> seekRatio(double ratio) async {}
  @override
  Future<void> stop() async {
    stopCalls++;
  }

  @override
  Future<List<YouTubeItem>> fetchPlaylistTracks(String playlistId) async =>
      const [];
  @override
  void dispose() {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('YouTubeDataApiSearchService parses videos, playlists, and durations',
      () async {
    final mockClient = MockClient((request) async {
      expect(request.url.host, 'www.googleapis.com');
      expect(request.url.queryParameters['key'], 'test-api-key');

      if (request.url.path == '/youtube/v3/search') {
        return http.Response(
          jsonEncode({
            'items': [
              {
                'id': {'kind': 'youtube#video', 'videoId': 'vid-1'},
                'snippet': {
                  'title': 'Focus Beats',
                  'channelTitle': 'LoFi Channel',
                  'publishedAt': '2025-01-01T00:00:00Z',
                  'thumbnails': {
                    'high': {'url': 'https://img.youtube.com/vi/vid-1/hqdefault.jpg'},
                  },
                },
              },
              {
                'id': {'kind': 'youtube#playlist', 'playlistId': 'PL-123'},
                'snippet': {
                  'title': 'Coding Mix',
                  'channelTitle': 'Dev Tunes',
                  'publishedAt': '2025-01-02T00:00:00Z',
                  'thumbnails': {
                    'high': {'url': 'https://img.youtube.com/vi/pl/hqdefault.jpg'},
                  },
                },
              },
            ],
          }),
          200,
        );
      }

      if (request.url.path == '/youtube/v3/videos') {
        expect(request.url.queryParameters['id'], 'vid-1');
        return http.Response(
          jsonEncode({
            'items': [
              {
                'id': 'vid-1',
                'contentDetails': {'duration': 'PT3M45S'},
              },
            ],
          }),
          200,
        );
      }

      return http.Response('Not found', 404);
    });

    final service = YouTubeDataApiSearchService(
      apiKey: 'test-api-key',
      client: mockClient,
    );

    final results = await service.search(
      'coding',
      filter: DiscoverContentFilter.all,
      sortOrder: DiscoverSortOrder.relevance,
    );

    expect(results, hasLength(2));
    expect(results[0].id, 'vid-1');
    expect(results[0].isPlaylist, isFalse);
    expect(results[0].durationLabel, '3:45');
    expect(results[1].id, 'PL-123');
    expect(results[1].isPlaylist, isTrue);
  });

  test('Online Only mode defaults ON and blocks download queues', () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    final playerNotifier = container.read(playerProvider.notifier);

    // Online Only mode is ON by default
    expect(container.read(playerProvider).onlineOnlyMode, isTrue);

    // Save API key and verify YouTubeDataApiSearchService is active
    await playerNotifier.setYoutubeApiKey('AIza-valid-key');
    expect(
      container.read(youtubeSearchServiceProvider),
      isA<YouTubeDataApiSearchService>(),
    );

    // Enqueue song & playlist download are blocked
    final track = YouTubeItem(
      id: 'track-1',
      title: 'Test Track',
      channel: 'Tester',
      thumbnailUrl: '',
      publishedAt: DateTime(2025),
    );
    final handle = await container
        .read(downloadQueueProvider.notifier)
        .enqueueSong(track);
    expect(handle, isNull);
    expect(container.read(downloadQueueProvider).currentDownload, isNull);
    expect(container.read(downloadQueueProvider).queuedSongs, isEmpty);

    await container
        .read(backendPlaylistDownloadProvider.notifier)
        .startPlaylistDownload('https://www.youtube.com/playlist?list=PL-123');
    expect(container.read(backendPlaylistDownloadProvider).isVisible, isFalse);

    // Toggling back off restores KeylessYouTubeSearchService
    await playerNotifier.setOnlineOnlyMode(false);
    expect(container.read(playerProvider).onlineOnlyMode, isFalse);
    expect(
      container.read(youtubeSearchServiceProvider),
      isA<KeylessYouTubeSearchService>(),
    );
  });

  test(
      'Online Only playback uses OfficialYouTubePlayerBridge and blocks custom streaming servers',
      () async {
    final trackingAudio = _TrackingAudioService();
    final container = ProviderContainer(
      overrides: [
        audioPlaybackServiceProvider.overrideWithValue(trackingAudio),
      ],
    );
    addTearDown(container.dispose);

    final loadedIds = <String>[];
    final bridge = OfficialYouTubePlayerBridge(
      loadVideo: (id) async => loadedIds.add(id),
      play: () async {},
      pause: () async {},
      seekToSeconds: (_) async {},
    );

    final notifier = container.read(playerProvider.notifier);
    notifier.registerOfficialPlayerBridge(bridge);
    await notifier.setYoutubeApiKey('AIza-valid-key');
    await notifier.setOnlineOnlyMode(true);

    final track = YouTubeItem(
      id: 'dQw4w9WgXcQ',
      title: 'Official Track',
      channel: 'Channel',
      thumbnailUrl: '',
      publishedAt: DateTime(2025),
    );
    await notifier.playItem(track);

    expect(trackingAudio.playItemCalls, 0);
    expect(trackingAudio.stopCalls, greaterThanOrEqualTo(1));
    expect(loadedIds, ['dQw4w9WgXcQ']);
  });
}
