import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tube_plus_v2/models/download_queue_models.dart';
import 'package:tube_plus_v2/models/tubepulse_models.dart';
import 'package:tube_plus_v2/providers/tubepulse_providers.dart';
import 'package:tube_plus_v2/services/offline_download_service.dart';
import 'package:tube_plus_v2/utils/app_logger.dart';

/// Manages sequential, single-active audio downloads for offline playback.
class DownloadQueueNotifier extends Notifier<DownloadQueueState> {
  static const int _maxHistoryItems = 20;

  ProgressiveTrackDownload? _activeHandle;
  Completer<ProgressiveTrackDownload?>? _activeStartCompleter;
  final Set<String> _cancelledIds = {};
  bool _isDisposed = false;
  bool _isStarting = false;

  @override
  DownloadQueueState build() {
    _isDisposed = false;
    ref.onDispose(() {
      _isDisposed = true;
      final handle = _activeHandle;
      _activeHandle = null;
      if (handle != null) {
        unawaited(handle.cancel());
      }
    });
    return const DownloadQueueState();
  }

  /// Enqueues [track] for sequential offline download.
  ///
  /// - Deduplicates safely if [track] is already saved offline, currently
  ///   downloading, or already in [DownloadQueueState.queuedSongs].
  /// - If no download is active, starts [track] immediately and returns its
  ///   [ProgressiveTrackDownload] handle once the initial buffer is ready.
  /// - If another download is active and [promoteIfQueued] is `true` (e.g.
  ///   when the user taps Play on a track), re-queues the active background
  ///   download to the front so the selected track starts immediately while
  ///   keeping strict single-download execution.
  Future<ProgressiveTrackDownload?> enqueueSong(
    YouTubeItem track, {
    bool promoteToActive = false,
  }) async {
    if (track.isPlaylist) return null;
    if (ref.read(playerProvider).onlineOnlyMode) {
      ref.read(snackBarNoticeProvider.notifier).show(
            'Downloads are disabled in Online Only mode.',
          );
      return null;
    }

    final offline = ref.read(offlineProvider);
    if (offline.songs.any((s) => s.id == track.id)) {
      return null;
    }

    // If this exact track is already the active download, reuse its handle.
    if (state.currentDownload?.track.id == track.id) {
      if (_activeHandle != null) return _activeHandle;
      if (_activeStartCompleter != null) {
        return _activeStartCompleter!.future;
      }
    }

    // If another download is currently active:
    if (state.currentDownload != null || _isStarting) {
      if (promoteToActive) {
        final displaced = state.currentDownload;
        await cancelCurrentDownload(advanceQueue: false);
        if (displaced != null &&
            !state.queuedSongs.any((q) => q.track.id == displaced.track.id)) {
          state = state.copyWith(
            queuedSongs: [
              DownloadQueueItem(
                track: displaced.track,
                status: DownloadItemStatus.queued,
                addedAt: DateTime.now(),
              ),
              ...state.queuedSongs.where((q) => q.track.id != track.id),
            ],
          );
        } else {
          removeQueuedSong(track.id);
        }
        return _startDownload(track);
      }

      // Deduplicate pending queue entries.
      if (!state.isTrackQueued(track.id)) {
        state = state.copyWith(
          queuedSongs: [
            ...state.queuedSongs,
            DownloadQueueItem(
              track: track,
              status: DownloadItemStatus.queued,
              addedAt: DateTime.now(),
            ),
          ],
        );
      }
      return null;
    }

    return _startDownload(track);
  }

  /// Removes a pending song from [DownloadQueueState.queuedSongs].
  void removeQueuedSong(String trackId) {
    if (!state.isTrackQueued(trackId)) return;
    state = state.copyWith(
      queuedSongs:
          state.queuedSongs.where((item) => item.track.id != trackId).toList(),
    );
  }

  /// Reorders pending songs inside [DownloadQueueState.queuedSongs] without
  /// interrupting [DownloadQueueState.currentDownload].
  void reorderQueuedSongs(int oldIndex, int newIndex) {
    final list = [...state.queuedSongs];
    if (oldIndex < 0 || oldIndex >= list.length) return;
    if (newIndex < 0 || newIndex >= list.length) return;
    final moved = list.removeAt(oldIndex);
    list.insert(newIndex, moved);
    state = state.copyWith(queuedSongs: list);
  }

  /// Clears all pending songs from [DownloadQueueState.queuedSongs] without
  /// interrupting the active download.
  void clearQueuedSongs() {
    if (state.queuedSongs.isEmpty) return;
    state = state.copyWith(queuedSongs: const []);
  }

  void clearHistory() {
    if (state.completedOrFailedSongs.isEmpty) return;
    state = state.copyWith(completedOrFailedSongs: const []);
  }

  /// Cancels the active download, cleans up partial files, and advances.
  Future<void> cancelCurrentDownload({bool advanceQueue = true}) async {
    final active = state.currentDownload;
    if (active == null) return;

    _cancelledIds.add(active.track.id);
    final handle = _activeHandle;
    _activeHandle = null;

    state = state.copyWith(
      clearCurrent: true,
      completedOrFailedSongs: _appendHistory(
        active.copyWith(status: DownloadItemStatus.cancelled),
      ),
    );
    ref.read(offlineProvider.notifier).setActiveDownload(null);

    if (handle != null) {
      await handle.cancel();
    }
    if (advanceQueue) {
      _advanceQueue();
    }
  }

  /// Cancels the active download if [trackId] is currently downloading, or
  /// removes [trackId] from [DownloadQueueState.queuedSongs].
  Future<void> cancelOrRemove(String trackId) async {
    if (state.isTrackActive(trackId)) {
      await cancelCurrentDownload();
    } else {
      removeQueuedSong(trackId);
    }
  }

  Future<ProgressiveTrackDownload?> _startDownload(YouTubeItem track) async {
    if (_isDisposed) return null;
    _isStarting = true;
    _cancelledIds.remove(track.id);

    final startCompleter = Completer<ProgressiveTrackDownload?>();
    _activeStartCompleter = startCompleter;

    final initialItem = DownloadQueueItem(
      track: track,
      status: DownloadItemStatus.downloading,
      addedAt: DateTime.now(),
      progress: 0.05,
    );
    state = state.copyWith(currentDownload: initialItem);
    ref.read(offlineProvider.notifier).setActiveDownload(
          AutoSaveProgress(
            trackId: track.id,
            title: track.title,
            mbDownloaded: 0,
            progress: 0.05,
          ),
        );

    final player = ref.read(playerProvider);

    try {
      final progressive = await ref
          .read(offlineDownloadServiceProvider)
          .startProgressiveDownload(
            track,
            preset: player.dataSaverPreset,
            streamProxyBaseUrl: player.streamProxyUrl,
            onProgress: (ratio, mb) {
              if (_isDisposed || _cancelledIds.contains(track.id)) return;
              final clamped = ratio > 0 ? ratio : 0.3;
              if (state.currentDownload?.track.id == track.id) {
                state = state.copyWith(
                  currentDownload: state.currentDownload!.copyWith(
                    progress: clamped,
                    mbDownloaded: mb,
                  ),
                );
              }
              ref.read(offlineProvider.notifier).setActiveDownload(
                    AutoSaveProgress(
                      trackId: track.id,
                      title: track.title,
                      mbDownloaded: mb,
                      progress: clamped,
                    ),
                  );
            },
          );

      _isStarting = false;

      if (_isDisposed || _cancelledIds.remove(track.id)) {
        await progressive.cancel();
        if (!startCompleter.isCompleted) startCompleter.complete(null);
        if (!_isDisposed && state.currentDownload?.track.id == track.id) {
          state = state.copyWith(clearCurrent: true);
          ref.read(offlineProvider.notifier).setActiveDownload(null);
          _advanceQueue();
        }
        return null;
      }

      _activeHandle = progressive;
      if (!startCompleter.isCompleted) {
        startCompleter.complete(progressive);
      }

      unawaited(
        progressive.completedItem.then((downloaded) {
          if (_isDisposed) return;
          if (_activeHandle == progressive) _activeHandle = null;
          if (_cancelledIds.remove(track.id)) return;

          if (downloaded.isOffline) {
            ref.read(offlineProvider.notifier).saveItem(downloaded);
            ref
                .read(usageProvider.notifier)
                .recordDownloadTraffic(rxBytes: downloaded.fileSizeBytes);
          }

          final finished = (state.currentDownload?.track.id == track.id
                  ? state.currentDownload!
                  : initialItem)
              .copyWith(
            track: downloaded,
            status: DownloadItemStatus.completed,
            progress: 1.0,
          );

          state = state.copyWith(
            clearCurrent: state.currentDownload?.track.id == track.id,
            completedOrFailedSongs: _appendHistory(finished),
          );
          if (ref.read(offlineProvider).activeDownload?.trackId == track.id) {
            ref.read(offlineProvider.notifier).setActiveDownload(null);
          }
          _advanceQueue();
        }).catchError((Object e, StackTrace s) {
          if (_isDisposed) return;
          if (_activeHandle == progressive) _activeHandle = null;
          if (_cancelledIds.remove(track.id)) return;

          AppLogger.error(
            'DownloadQueue',
            'Download failed for "${track.title}"',
            e,
            s,
          );
          final failed = (state.currentDownload?.track.id == track.id
                  ? state.currentDownload!
                  : initialItem)
              .copyWith(
            status: DownloadItemStatus.failed,
            errorMessage: e.toString(),
          );
          state = state.copyWith(
            clearCurrent: state.currentDownload?.track.id == track.id,
            completedOrFailedSongs: _appendHistory(failed),
          );
          if (ref.read(offlineProvider).activeDownload?.trackId == track.id) {
            ref.read(offlineProvider.notifier).setActiveDownload(null);
          }
          _advanceQueue();
        }),
      );

      return progressive;
    } catch (e, s) {
      _isStarting = false;
      _activeHandle = null;
      if (!startCompleter.isCompleted) {
        startCompleter.complete(null);
      }
      if (_isDisposed || _cancelledIds.remove(track.id)) {
        return null;
      }

      AppLogger.error(
        'DownloadQueue',
        'Failed starting download for "${track.title}"',
        e,
        s,
      );
      state = state.copyWith(
        clearCurrent: state.currentDownload?.track.id == track.id,
        completedOrFailedSongs: _appendHistory(
          initialItem.copyWith(
            status: DownloadItemStatus.failed,
            errorMessage: e.toString(),
          ),
        ),
      );
      if (ref.read(offlineProvider).activeDownload?.trackId == track.id) {
        ref.read(offlineProvider.notifier).setActiveDownload(null);
      }
      _advanceQueue();
      rethrow;
    } finally {
      if (_activeStartCompleter == startCompleter) {
        _activeStartCompleter = null;
      }
    }
  }

  void _advanceQueue() {
    if (_isDisposed ||
        _isStarting ||
        state.currentDownload != null ||
        state.queuedSongs.isEmpty) {
      return;
    }
    final next = state.queuedSongs.first;
    state = state.copyWith(queuedSongs: state.queuedSongs.sublist(1));
    unawaited(_startDownload(next.track).catchError((_) => null));
  }

  List<DownloadQueueItem> _appendHistory(DownloadQueueItem item) {
    final updated = [item, ...state.completedOrFailedSongs];
    if (updated.length > _maxHistoryItems) {
      return updated.sublist(0, _maxHistoryItems);
    }
    return updated;
  }

  /// Cancels any active download and clears all queued songs when Online Only
  /// mode is enabled.
  Future<void> clearAllForOnlineOnly() async {
    state = state.copyWith(queuedSongs: const []);
    await cancelCurrentDownload(advanceQueue: false);
  }
}

final downloadQueueProvider =
    NotifierProvider<DownloadQueueNotifier, DownloadQueueState>(
  DownloadQueueNotifier.new,
);
