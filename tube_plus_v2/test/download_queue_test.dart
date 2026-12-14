import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tube_plus_v2/models/tubepulse_models.dart';
import 'package:tube_plus_v2/providers/download_queue_provider.dart';
import 'package:tube_plus_v2/providers/tubepulse_providers.dart';
import 'package:tube_plus_v2/services/audio_playback_service.dart';
import 'package:tube_plus_v2/services/offline_download_service.dart';
import 'package:tube_plus_v2/services/youtube_stream_resolver.dart';

class _FakeOfflineDownloadService extends OfflineDownloadService {
  final Map<String, Completer<YouTubeItem>> completers = {};
  final List<String> startedIds = [];
  final List<String> cancelledIds = [];

  @override
  Future<ProgressiveTrackDownload> startProgressiveDownload(
    YouTubeItem item, {
    required DataSaverPreset preset,
    required String streamProxyBaseUrl,
    required void Function(double progress, double mbDownloaded) onProgress,
  }) async {
    startedIds.add(item.id);
    final completer = Completer<YouTubeItem>();
    completers[item.id] = completer;

    return ProgressiveTrackDownload(
      playUri: Uri.parse('http://127.0.0.1:9999/${item.id}.m4a'),
      completedItem: completer.future,
      cancel: () async {
        cancelledIds.add(item.id);
        if (!completer.isCompleted) {
          completer.completeError(StateError('Download cancelled'));
        }
      },
      closeServer: () async {},
    );
  }
}

class _NoopAudioPlaybackService implements AudioPlaybackService {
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
  }) async =>
      null;
  @override
  Future<void> stop() async {}
  @override
  Future<void> pause() async {}
  @override
  Future<void> resume() async {}
  @override
  Future<void> seek(Duration position) async {}
  @override
  Future<void> seekRatio(double ratio) async {}
  @override
  Future<List<YouTubeItem>> fetchPlaylistTracks(String playlistId) async =>
      const [];
  @override
  void dispose() {}
}

YouTubeItem _track(String id) => YouTubeItem(
      id: id,
      title: 'Track $id',
      channel: 'Channel $id',
      thumbnailUrl: '',
      publishedAt: DateTime(2026),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'DownloadQueueNotifier executes sequentially, deduplicates, reorders, cancels, and recovers from errors',
    () async {
      SharedPreferences.setMockInitialValues({'tp_online_only_mode': false});
      final fakeService = _FakeOfflineDownloadService();
      final container = ProviderContainer(
        overrides: [
          offlineDownloadServiceProvider.overrideWithValue(fakeService),
          audioPlaybackServiceProvider
              .overrideWithValue(_NoopAudioPlaybackService()),
        ],
      );
      addTearDown(container.dispose);

      await container.read(playerProvider.notifier).setOnlineOnlyMode(false);
      final notifier = container.read(downloadQueueProvider.notifier);

      // 1. Enqueue first track -> starts immediately.
      await notifier.enqueueSong(_track('a'));
      expect(fakeService.startedIds, ['a']);
      expect(container.read(downloadQueueProvider).currentDownload?.track.id, 'a');
      expect(container.read(downloadQueueProvider).queuedSongs, isEmpty);

      // 2. Enqueue b, c, and duplicate b -> b & c queued once, only 1 active.
      await notifier.enqueueSong(_track('b'));
      await notifier.enqueueSong(_track('c'));
      await notifier.enqueueSong(_track('b'));
      await notifier.enqueueSong(_track('a'));
      expect(fakeService.startedIds, ['a']);
      expect(
        container
            .read(downloadQueueProvider)
            .queuedSongs
            .map((e) => e.track.id)
            .toList(),
        ['b', 'c'],
      );

      // 3. Reorder queuedSongs (move c before b) without interrupting a.
      notifier.reorderQueuedSongs(1, 0);
      expect(
        container
            .read(downloadQueueProvider)
            .queuedSongs
            .map((e) => e.track.id)
            .toList(),
        ['c', 'b'],
      );
      expect(container.read(downloadQueueProvider).currentDownload?.track.id, 'a');

      // 4. Complete a -> auto-advances to c.
      fakeService.completers['a']!.complete(
        _track('a').copyWith(isOffline: true, fileSizeBytes: 1024),
      );
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      expect(fakeService.startedIds, ['a', 'c']);
      expect(container.read(downloadQueueProvider).currentDownload?.track.id, 'c');

      // 5. Enqueue d, remove b from queue, then fail c -> auto-advances to d.
      await notifier.enqueueSong(_track('d'));
      notifier.removeQueuedSong('b');
      expect(
        container
            .read(downloadQueueProvider)
            .queuedSongs
            .map((e) => e.track.id)
            .toList(),
        ['d'],
      );
      fakeService.completers['c']!.completeError(StateError('Network timeout'));
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      expect(fakeService.startedIds, ['a', 'c', 'd']);
      expect(container.read(downloadQueueProvider).currentDownload?.track.id, 'd');

      // 6. Cancel active d -> cleans up and leaves queue idle.
      await notifier.cancelCurrentDownload();
      expect(fakeService.cancelledIds, ['d']);
      expect(container.read(downloadQueueProvider).currentDownload, isNull);
      expect(
        container
            .read(downloadQueueProvider)
            .completedOrFailedSongs
            .map((e) => '${e.track.id}:${e.status.name}')
            .toList(),
        ['d:cancelled', 'c:failed', 'a:completed'],
      );
    },
  );
}
