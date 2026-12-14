import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tube_plus_v2/models/playlist_download_models.dart';
import 'package:tube_plus_v2/models/tubepulse_models.dart';
import 'package:tube_plus_v2/providers/tubepulse_providers.dart';
import 'package:tube_plus_v2/services/backend_playlist_service.dart';
import 'package:tube_plus_v2/utils/app_logger.dart';

final backendPlaylistServiceProvider = Provider<BackendPlaylistService>((ref) {
  final service = BackendPlaylistService();
  ref.onDispose(service.dispose);
  return service;
});

/// Downloads a YouTube playlist resolved via `GET /playlist` sequentially
/// (1 track at a time), streaming `.m4a` files directly to disk.
class BackendPlaylistDownloadNotifier
    extends Notifier<BackendPlaylistDownloadState> {
  static const int maxConcurrency = 1;

  int _runGeneration = 0;
  int _activeWorkers = 0;
  bool _isDisposed = false;

  @override
  BackendPlaylistDownloadState build() {
    _isDisposed = false;
    ref.listen<bool>(
      playerProvider.select((s) => s.onlineOnlyMode),
      (_, enabled) {
        if (enabled && state.isVisible) {
          cancelAll();
          dismiss();
        }
      },
    );
    ref.onDispose(() {
      _isDisposed = true;
      ++_runGeneration;
    });
    return const BackendPlaylistDownloadState();
  }

  /// Detects if [rawUrl] is a YouTube URL containing a `list=` playlist param.
  static bool isYouTubePlaylistUrl(String rawUrl) {
    final trimmed = rawUrl.trim();
    if (trimmed.isEmpty) return false;
    final uri = Uri.tryParse(trimmed);
    if (uri == null) return trimmed.contains('list=');
    final host = uri.host.toLowerCase();
    final isYouTube = host.contains('youtube.com') || host.contains('youtu.be');
    final listParam = uri.queryParameters['list'];
    return isYouTube && listParam != null && listParam.isNotEmpty;
  }

  Future<void> startPlaylistDownload(String playlistUrl) async {
    final player = ref.read(playerProvider);
    if (player.onlineOnlyMode) {
      ref.read(snackBarNoticeProvider.notifier).show(
            'Downloads are disabled in Online Only mode.',
          );
      return;
    }
    final gen = ++_runGeneration;
    final baseUrl = player.streamProxyUrl.trim();
    final preset = player.dataSaverPreset;

    state = BackendPlaylistDownloadState(
      isVisible: true,
      isFetchingMetadata: true,
      isCancelled: false,
      baseUrl: baseUrl,
      playlistTitle: 'Loading playlist…',
    );
    ref.read(snackBarNoticeProvider.notifier).show('Loading playlist tracks…');

    try {
      final response = await ref
          .read(backendPlaylistServiceProvider)
          .fetchPlaylistMetadata(
            baseUrl: baseUrl,
            playlistUrl: playlistUrl,
            preset: preset,
          );
      if (_isDisposed || gen != _runGeneration) return;

      final existingOffline = {
        for (final s in ref.read(offlineProvider).songs) s.id: s,
      };

      final trackStates = <BackendPlaylistTrackState>[
        for (final t in response.tracks)
          existingOffline.containsKey(t.videoId)
              ? BackendPlaylistTrackState(
                  track: t,
                  status: BackendTrackDownloadStatus.completed,
                  progress: 1.0,
                  savedItem: existingOffline[t.videoId],
                )
              : BackendPlaylistTrackState(
                  track: t,
                  status: BackendTrackDownloadStatus.pending,
                ),
      ];

      final needsConfirmation = trackStates.length > 25;
      state = state.copyWith(
        isFetchingMetadata: false,
        awaitingConfirmation: needsConfirmation,
        playlistId: response.playlistId,
        playlistTitle: response.title,
        trackCount: response.trackCount,
        tracks: trackStates,
        clearFetchError: true,
      );

      if (!needsConfirmation) {
        _syncPlaylistRecord(
          playlistId: response.playlistId,
          title: response.title,
          trackStates: trackStates,
        );
        _pumpWorkers(gen);
      }
    } catch (e, s) {
      if (_isDisposed || gen != _runGeneration) return;
      AppLogger.error(
        'BackendPlaylistDownload',
        'Failed loading playlist metadata',
        e,
        s,
      );
      state = state.copyWith(
        isFetchingMetadata: false,
        fetchError: e.toString(),
      );
    }
  }

  void _syncPlaylistRecord({
    required String playlistId,
    required String title,
    required List<BackendPlaylistTrackState> trackStates,
  }) {
    final resolvedId = playlistId.isNotEmpty
        ? playlistId
        : 'pl-${DateTime.now().millisecondsSinceEpoch}';
    final tracks = [
      for (final ts in trackStates)
        ts.savedItem ??
            YouTubeItem(
              id: ts.track.videoId,
              title: ts.track.title,
              channel: ts.track.artist,
              thumbnailUrl:
                  'https://i.ytimg.com/vi/${ts.track.videoId}/hqdefault.jpg',
              publishedAt: DateTime.now(),
              durationLabel: ts.track.formattedDuration,
            ),
    ];

    ref.read(playlistsProvider.notifier).upsertYouTubePlaylist(
          playlistId: resolvedId,
          name: title,
          tracks: tracks,
        );
  }

  void _pumpWorkers(int gen) {
    if (_isDisposed || gen != _runGeneration || state.isCancelled) return;
    while (_activeWorkers < maxConcurrency) {
      final nextIndex = state.tracks.indexWhere(
        (t) => t.status == BackendTrackDownloadStatus.pending,
      );
      if (nextIndex == -1) break;

      _activeWorkers++;
      _updateTrackAt(
        nextIndex,
        state.tracks[nextIndex].copyWith(
          status: BackendTrackDownloadStatus.downloading,
          progress: 0.05,
          clearError: true,
        ),
      );
      unawaited(_downloadTrackWorker(gen, state.tracks[nextIndex].track));
    }
  }

  Future<void> _downloadTrackWorker(
    int gen,
    BackendPlaylistTrack track,
  ) async {
    final service = ref.read(backendPlaylistServiceProvider);
    final streamUri = service.buildTrackStreamUri(
      baseUrl: state.baseUrl,
      streamPath: track.streamPath,
    );

    try {
      final result = await service.streamTrackToDisk(
        streamUri: streamUri,
        videoId: track.videoId,
        isCancelled: () =>
            _isDisposed || gen != _runGeneration || state.isCancelled,
        onProgress: (ratio, mb) {
          if (_isDisposed || gen != _runGeneration || state.isCancelled) return;
          final idx = state.tracks.indexWhere(
            (t) => t.track.videoId == track.videoId,
          );
          if (idx == -1) return;
          _updateTrackAt(
            idx,
            state.tracks[idx].copyWith(
              progress: ratio > 0 ? ratio : 0.3,
              mbDownloaded: mb,
            ),
          );
        },
      );

      if (_isDisposed || gen != _runGeneration || state.isCancelled) return;

      final savedItem = YouTubeItem(
        id: track.videoId,
        title: track.title,
        channel: track.artist,
        thumbnailUrl: 'https://i.ytimg.com/vi/${track.videoId}/hqdefault.jpg',
        publishedAt: DateTime.now(),
        durationLabel: track.formattedDuration,
        isOffline: result.savedPath != null,
        isDirectUrl: true,
        streamUrl: result.savedPath ?? streamUri.toString(),
        fileSizeBytes: result.bytesWritten,
      );

      if (savedItem.isOffline) {
        ref.read(offlineProvider.notifier).saveItem(savedItem);
        ref
            .read(usageProvider.notifier)
            .recordDownloadTraffic(rxBytes: result.bytesWritten);
      }

      final idx = state.tracks.indexWhere(
        (t) => t.track.videoId == track.videoId,
      );
      if (idx != -1) {
        _updateTrackAt(
          idx,
          state.tracks[idx].copyWith(
            status: BackendTrackDownloadStatus.completed,
            progress: 1.0,
            savedItem: savedItem,
          ),
        );
        if (savedItem.isOffline && state.playlistId.isNotEmpty) {
          _syncPlaylistRecord(
            playlistId: state.playlistId,
            title: state.playlistTitle,
            trackStates: state.tracks,
          );
        }
      }
    } catch (e, s) {
      if (_isDisposed || gen != _runGeneration) return;
      final idx = state.tracks.indexWhere(
        (t) => t.track.videoId == track.videoId,
      );
      if (idx != -1 && !state.isCancelled) {
        AppLogger.error(
          'BackendPlaylistDownload',
          'Track failed "${track.title}" (${track.videoId})',
          e,
          s,
        );
        _updateTrackAt(
          idx,
          state.tracks[idx].copyWith(
            status: BackendTrackDownloadStatus.failed,
            errorMessage: e.toString(),
          ),
        );
      }
    } finally {
      if (_activeWorkers > 0) _activeWorkers--;
      _pumpWorkers(gen);
    }
  }

  void _updateTrackAt(int index, BackendPlaylistTrackState updated) {
    final list = [...state.tracks];
    if (index < 0 || index >= list.length) return;
    list[index] = updated;
    state = state.copyWith(tracks: list);
  }

  void confirmTrackCount(int count) {
    if (!state.awaitingConfirmation || state.tracks.isEmpty) return;
    final clamped = count.clamp(1, state.tracks.length);
    final selectedIds = {
      for (final t in state.tracks.take(clamped)) t.track.videoId,
    };
    confirmSelectedTracks(selectedIds);
  }

  void confirmSelectedTracks(Set<String> selectedVideoIds) {
    if (!state.awaitingConfirmation || state.tracks.isEmpty) return;
    final selected = state.tracks
        .where((t) => selectedVideoIds.contains(t.track.videoId))
        .toList();
    if (selected.isEmpty) {
      dismiss();
      return;
    }
    state = state.copyWith(
      awaitingConfirmation: false,
      trackCount: selected.length,
      tracks: selected,
    );
    _syncPlaylistRecord(
      playlistId: state.playlistId,
      title: state.playlistTitle,
      trackStates: selected,
    );
    _pumpWorkers(_runGeneration);
  }

  void retryTrack(String videoId) {
    if (state.isCancelled) return;
    final idx = state.tracks.indexWhere((t) => t.track.videoId == videoId);
    if (idx == -1) return;
    _updateTrackAt(
      idx,
      state.tracks[idx].copyWith(
        status: BackendTrackDownloadStatus.pending,
        progress: 0.0,
        mbDownloaded: 0.0,
        clearError: true,
      ),
    );
    _pumpWorkers(_runGeneration);
  }

  void skipTrack(String videoId) {
    final idx = state.tracks.indexWhere((t) => t.track.videoId == videoId);
    if (idx == -1) return;
    _updateTrackAt(
      idx,
      state.tracks[idx].copyWith(
        status: BackendTrackDownloadStatus.skipped,
        clearError: true,
      ),
    );
  }

  void cancelAll() {
    ++_runGeneration;
    _activeWorkers = 0;
    state = state.copyWith(
      isFetchingMetadata: false,
      awaitingConfirmation: false,
      isCancelled: true,
      tracks: [
        for (final t in state.tracks)
          if (t.status == BackendTrackDownloadStatus.pending ||
              t.status == BackendTrackDownloadStatus.downloading)
            t.copyWith(status: BackendTrackDownloadStatus.cancelled)
          else
            t,
      ],
    );
  }

  void dismiss() {
    if (state.isRunning) {
      cancelAll();
    }
    state = const BackendPlaylistDownloadState();
  }
}

final backendPlaylistDownloadProvider = NotifierProvider<
    BackendPlaylistDownloadNotifier, BackendPlaylistDownloadState>(
  BackendPlaylistDownloadNotifier.new,
);
