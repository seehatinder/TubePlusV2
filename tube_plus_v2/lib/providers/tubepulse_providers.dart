import 'dart:async';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tube_plus_v2/models/tubepulse_models.dart';
import 'package:tube_plus_v2/providers/download_queue_provider.dart';
import 'package:tube_plus_v2/services/audio_playback_service.dart';
import 'package:tube_plus_v2/services/backend_playlist_service.dart';
import 'package:tube_plus_v2/services/background_audio_handler.dart';
import 'package:tube_plus_v2/services/local_storage_service.dart';
import 'package:tube_plus_v2/services/offline_download_service.dart';
import 'package:tube_plus_v2/services/traffic_meter_service.dart';
import 'package:tube_plus_v2/services/url_feed_resolver.dart';
import 'package:tube_plus_v2/services/youtube_search_service.dart';
import 'package:tube_plus_v2/utils/app_logger.dart';

class SnackBarNotice {
  const SnackBarNotice({
    required this.id,
    required this.message,
    this.showOfflineAction = false,
  });

  final int id;
  final String message;
  final bool showOfflineAction;
}

/// Bridge registered by the active Official YouTube IFrame Player widget so
/// [PlayerNotifier] can drive playback in Online Only mode without contacting
/// any external/custom streaming servers.
class OfficialYouTubePlayerBridge {
  const OfficialYouTubePlayerBridge({
    required this.loadVideo,
    required this.play,
    required this.pause,
    required this.seekToSeconds,
  });

  final Future<void> Function(String videoId) loadVideo;
  final Future<void> Function() play;
  final Future<void> Function() pause;
  final Future<void> Function(double seconds) seekToSeconds;
}

class PlayerState {
  const PlayerState({
    this.queue = const [],
    this.currentIndex = 0,
    this.isPlaying = false,
    this.isBuffering = false,
    this.position = Duration.zero,
    this.duration = Duration.zero,
    this.progress = 0.0,
    this.shuffleEnabled = false,
    this.repeatMode = QueueRepeatMode.off,
    this.skipThumbnails = false,
    this.dataSaverPreset = DataSaverPreset.audioOnly,
    this.notificationPermissionGranted = false,
    this.errorMessage,
    this.activePlaylistTitle,
    this.streamProxyUrl = LocalStorageService.defaultStreamProxyUrl,
    this.onlineOnlyMode = true,
    this.youtubeApiKey = LocalStorageService.defaultYoutubeApiKey,
  });

  final List<YouTubeItem> queue;
  final int currentIndex;
  final bool isPlaying;
  final bool isBuffering;
  final Duration position;
  final Duration duration;
  final double progress;
  final bool shuffleEnabled;
  final QueueRepeatMode repeatMode;
  final bool skipThumbnails;
  final DataSaverPreset dataSaverPreset;
  final bool notificationPermissionGranted;
  final String? errorMessage;
  final String? activePlaylistTitle;
  final String streamProxyUrl;
  final bool onlineOnlyMode;
  final String youtubeApiKey;

  YouTubeItem? get currentTrack =>
      queue.isNotEmpty && currentIndex >= 0 && currentIndex < queue.length
          ? queue[currentIndex]
          : null;

  PlayerState copyWith({
    List<YouTubeItem>? queue,
    int? currentIndex,
    bool? isPlaying,
    bool? isBuffering,
    Duration? position,
    Duration? duration,
    double? progress,
    bool? shuffleEnabled,
    QueueRepeatMode? repeatMode,
    bool? skipThumbnails,
    DataSaverPreset? dataSaverPreset,
    bool? notificationPermissionGranted,
    String? errorMessage,
    bool clearError = false,
    String? activePlaylistTitle,
    bool clearPlaylistTitle = false,
    String? streamProxyUrl,
    bool? onlineOnlyMode,
    String? youtubeApiKey,
  }) {
    return PlayerState(
      queue: queue ?? this.queue,
      currentIndex: currentIndex ?? this.currentIndex,
      isPlaying: isPlaying ?? this.isPlaying,
      isBuffering: isBuffering ?? this.isBuffering,
      position: position ?? this.position,
      duration: duration ?? this.duration,
      progress: progress ?? this.progress,
      shuffleEnabled: shuffleEnabled ?? this.shuffleEnabled,
      repeatMode: repeatMode ?? this.repeatMode,
      skipThumbnails: skipThumbnails ?? this.skipThumbnails,
      dataSaverPreset: dataSaverPreset ?? this.dataSaverPreset,
      notificationPermissionGranted:
          notificationPermissionGranted ?? this.notificationPermissionGranted,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      activePlaylistTitle: clearPlaylistTitle
          ? null
          : (activePlaylistTitle ?? this.activePlaylistTitle),
      streamProxyUrl: streamProxyUrl ?? this.streamProxyUrl,
      onlineOnlyMode: onlineOnlyMode ?? this.onlineOnlyMode,
      youtubeApiKey: youtubeApiKey ?? this.youtubeApiKey,
    );
  }
}

class DiscoverState {
  const DiscoverState({
    this.query = '',
    this.filter = DiscoverContentFilter.all,
    this.sortOrder = DiscoverSortOrder.relevance,
    this.isLoading = false,
    this.errorMessage,
    this.results = const [],
    this.hasSearched = false,
    this.recentQueries = const [
      'Lo-fi Coding Beats',
      'Tech Podcasts',
      'Ambient Focus',
      'Flutter Dev Talks',
    ],
    this.autoSaveProgress,
  });

  final String query;
  final DiscoverContentFilter filter;
  final DiscoverSortOrder sortOrder;
  final bool isLoading;
  final String? errorMessage;
  final List<YouTubeItem> results;
  final bool hasSearched;
  final List<String> recentQueries;
  final AutoSaveProgress? autoSaveProgress;

  DiscoverState copyWith({
    String? query,
    DiscoverContentFilter? filter,
    DiscoverSortOrder? sortOrder,
    bool? isLoading,
    String? errorMessage,
    bool clearError = false,
    List<YouTubeItem>? results,
    bool? hasSearched,
    List<String>? recentQueries,
    AutoSaveProgress? autoSaveProgress,
    bool clearAutoSave = false,
  }) {
    return DiscoverState(
      query: query ?? this.query,
      filter: filter ?? this.filter,
      sortOrder: sortOrder ?? this.sortOrder,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      results: results ?? this.results,
      hasSearched: hasSearched ?? this.hasSearched,
      recentQueries: recentQueries ?? this.recentQueries,
      autoSaveProgress:
          clearAutoSave ? null : (autoSaveProgress ?? this.autoSaveProgress),
    );
  }
}

class OfflineState {
  const OfflineState({
    this.songs = const [],
    this.playlists = const [],
    this.activeDownload,
  });

  final List<YouTubeItem> songs;
  final List<UserPlaylist> playlists;
  final AutoSaveProgress? activeDownload;

  int get totalBytes =>
      songs.fold<int>(0, (sum, item) => sum + item.fileSizeBytes);

  OfflineState copyWith({
    List<YouTubeItem>? songs,
    List<UserPlaylist>? playlists,
    AutoSaveProgress? activeDownload,
    bool clearDownload = false,
  }) {
    return OfflineState(
      songs: songs ?? this.songs,
      playlists: playlists ?? this.playlists,
      activeDownload:
          clearDownload ? null : (activeDownload ?? this.activeDownload),
    );
  }
}

class UsageState {
  const UsageState({
    this.liveElapsedSeconds = 0,
    this.liveRxBytes = 0,
    this.liveTxBytes = 0,
    this.liveAudioOnlyBytes = 0,
    this.liveVideoBytes = 0,
    this.liveTracksPlayed = 0,
    this.sessions = const [],
    this.granularity = UsageGranularity.hourly,
  });

  final int liveElapsedSeconds;
  final int liveRxBytes;
  final int liveTxBytes;
  final int liveAudioOnlyBytes;
  final int liveVideoBytes;
  final int liveTracksPlayed;
  final List<UsageSession> sessions;
  final UsageGranularity granularity;

  int get liveTotalBytes => liveRxBytes + liveTxBytes;

  UsageState copyWith({
    int? liveElapsedSeconds,
    int? liveRxBytes,
    int? liveTxBytes,
    int? liveAudioOnlyBytes,
    int? liveVideoBytes,
    int? liveTracksPlayed,
    List<UsageSession>? sessions,
    UsageGranularity? granularity,
  }) {
    return UsageState(
      liveElapsedSeconds: liveElapsedSeconds ?? this.liveElapsedSeconds,
      liveRxBytes: liveRxBytes ?? this.liveRxBytes,
      liveTxBytes: liveTxBytes ?? this.liveTxBytes,
      liveAudioOnlyBytes: liveAudioOnlyBytes ?? this.liveAudioOnlyBytes,
      liveVideoBytes: liveVideoBytes ?? this.liveVideoBytes,
      liveTracksPlayed: liveTracksPlayed ?? this.liveTracksPlayed,
      sessions: sessions ?? this.sessions,
      granularity: granularity ?? this.granularity,
    );
  }
}

class ThemeModeNotifier extends Notifier<ThemeMode> {
  @override
  ThemeMode build() {
    _hydrate();
    return ThemeMode.dark;
  }

  Future<void> _hydrate() async {
    final loaded = await ref.read(localStorageServiceProvider).loadThemeMode();
    state = loaded;
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    state = mode;
    await ref.read(localStorageServiceProvider).saveThemeMode(mode);
  }

  Future<void> toggle() => setThemeMode(
        state == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark,
      );
}

class SnackBarNoticeNotifier extends Notifier<SnackBarNotice?> {
  int _nextId = 0;

  @override
  SnackBarNotice? build() => null;

  void show(String message, {bool showOfflineAction = false}) {
    _nextId++;
    state = SnackBarNotice(
      id: _nextId,
      message: message,
      showOfflineAction: showOfflineAction,
    );
  }
}

class PlayerNotifier extends Notifier<PlayerState> {
  StreamSubscription<bool>? _playingSub;
  StreamSubscription<bool>? _bufferingSub;
  StreamSubscription<Duration>? _positionSub;
  StreamSubscription<Duration>? _durationSub;
  StreamSubscription<double>? _progressSub;
  StreamSubscription<int>? _rxSub;
  StreamSubscription<void>? _completedSub;
  final Random _random = Random();
  int _playGeneration = 0;
  ProgressiveTrackDownload? _activeProgressiveDownload;
  bool _hasLoadedAudioSource = false;
  bool _clearedInSession = false;
  DateTime _lastPersistedAt = DateTime.fromMillisecondsSinceEpoch(0);
  OfficialYouTubePlayerBridge? _officialPlayerBridge;

  void registerOfficialPlayerBridge(OfficialYouTubePlayerBridge bridge) {
    _officialPlayerBridge = bridge;
  }

  void unregisterOfficialPlayerBridge(OfficialYouTubePlayerBridge bridge) {
    if (identical(_officialPlayerBridge, bridge)) {
      _officialPlayerBridge = null;
    }
  }

  void syncOfficialPlayerState({
    bool? isPlaying,
    bool? isBuffering,
    Duration? position,
    Duration? duration,
  }) {
    if (!state.onlineOnlyMode) return;
    final nextDuration = duration ?? state.duration;
    final nextPosition = position ?? state.position;
    final nextProgress = nextDuration.inMilliseconds > 0
        ? (nextPosition.inMilliseconds / nextDuration.inMilliseconds)
            .clamp(0.0, 1.0)
        : state.progress;
    state = state.copyWith(
      isPlaying: isPlaying ?? state.isPlaying,
      isBuffering: isBuffering ?? state.isBuffering,
      position: nextPosition,
      duration: nextDuration,
      progress: nextProgress,
    );
  }

  void handleOfficialPlayerEnded() {
    if (!state.onlineOnlyMode) return;
    if (state.repeatMode == QueueRepeatMode.one && state.currentTrack != null) {
      unawaited(_startTrack(state.currentTrack!));
    } else {
      unawaited(skipNext());
    }
  }

  void reportOfficialPlayerError(String message) {
    if (!state.onlineOnlyMode) return;
    state = state.copyWith(
      isPlaying: false,
      isBuffering: false,
      errorMessage: message,
    );
    ref.read(snackBarNoticeProvider.notifier).show(message);
  }

  @override
  PlayerState build() {
    final service = ref.watch(audioPlaybackServiceProvider);
    final handler = ref.watch(audioHandlerProvider);
    if (handler != null) {
      handler.onSkipNext = () => skipNext();
      handler.onSkipPrevious = () => skipPrevious();
      handler.onSkipToQueueItem = (index) => jumpToIndex(index);
      handler.onPlayMediaId = _handleCarPlayMediaId;
      handler.onPlayFromSearch = _handleCarPlaySearch;

      ref.listen<OfflineState>(offlineProvider, (_, next) {
        handler.updateMediaTree(
          offlineTracks: next.songs,
          offlinePlaylists: next.playlists,
          savedPlaylists: ref.read(playlistsProvider),
        );
      });
      ref.listen<List<UserPlaylist>>(playlistsProvider, (_, next) {
        handler.updateMediaTree(
          offlineTracks: ref.read(offlineProvider).songs,
          offlinePlaylists: ref.read(offlineProvider).playlists,
          savedPlaylists: next,
        );
      });

      handler.updateMediaTree(
        offlineTracks: ref.read(offlineProvider).songs,
        offlinePlaylists: ref.read(offlineProvider).playlists,
        savedPlaylists: ref.read(playlistsProvider),
      );
    }
    _playingSub?.cancel();
    _bufferingSub?.cancel();
    _positionSub?.cancel();
    _durationSub?.cancel();
    _progressSub?.cancel();
    _rxSub?.cancel();
    _completedSub?.cancel();

    _playingSub = service.playingStream.listen((playing) {
      if (!_hasLoadedAudioSource) return;
      state = state.copyWith(isPlaying: playing);
    });
    _bufferingSub = service.bufferingStream.listen((buffering) {
      if (!_hasLoadedAudioSource) return;
      state = state.copyWith(isBuffering: buffering);
    });
    _positionSub = service.positionStream.listen((pos) {
      if (!_hasLoadedAudioSource) return;
      state = state.copyWith(position: pos);
      final now = DateTime.now();
      if (state.queue.isNotEmpty &&
          now.difference(_lastPersistedAt).inSeconds >= 10) {
        _lastPersistedAt = now;
        _persistPlayerState(syncAudioHandler: false);
      }
    });
    _durationSub = service.durationStream.listen((dur) {
      if (!_hasLoadedAudioSource) return;
      state = state.copyWith(duration: dur);
    });
    _progressSub = service.progressStream.listen((progress) {
      if (!_hasLoadedAudioSource) return;
      state = state.copyWith(progress: progress);
    });
    _rxSub = service.rxBytesDeltaStream.listen((bytes) {
      ref.read(usageProvider.notifier).recordNetworkTraffic(
            rxBytes: bytes,
            txBytes: (bytes * 0.04).round(),
          );
    });
    _completedSub = service.completedStream.listen((_) {
      if (state.repeatMode == QueueRepeatMode.one && state.currentTrack != null) {
        _startTrack(state.currentTrack!);
      } else {
        skipNext();
      }
    });

    ref.onDispose(() {
      _playingSub?.cancel();
      _bufferingSub?.cancel();
      _positionSub?.cancel();
      _durationSub?.cancel();
      _progressSub?.cancel();
      _rxSub?.cancel();
      _completedSub?.cancel();
      _activeProgressiveDownload?.cancel();
    });

    final onlineOnly = ref.read(onlineOnlyModeProvider);
    ref.listen<bool>(onlineOnlyModeProvider, (_, next) {
      if (state.onlineOnlyMode != next) {
        state = state.copyWith(onlineOnlyMode: next);
      }
    });

    final initialRestored =
        _clearedInSession ? null : ref.read(initialLastPlayerStateProvider);
    final initialState =
        (restorePlayerStateFromMap(initialRestored) ?? const PlayerState())
            .copyWith(onlineOnlyMode: onlineOnly);
    if (handler != null && initialState.queue.isNotEmpty) {
      handler.updateQueueItems(
        initialState.queue,
        currentIndex: initialState.currentIndex,
        title: initialState.activePlaylistTitle,
      );
    }
    _hydratePrefs();
    return initialState;
  }

  Future<void> _handleCarPlayMediaId(
    String mediaId,
    Map<String, dynamic>? extras,
  ) async {
    final playlistId = extras?['playlistId'] as String?;
    final index = (extras?['index'] as num?)?.toInt() ?? 0;
    if (playlistId != null) {
      final pl = ref
          .read(playlistsProvider)
          .where((p) => p.id == playlistId)
          .firstOrNull;
      if (pl != null && pl.tracks.isNotEmpty) {
        await playQueue(pl.tracks, startIndex: index, playlistTitle: pl.name);
        return;
      }
    }

    final offlineMatch = ref
        .read(offlineProvider)
        .songs
        .where((s) => s.id == mediaId)
        .firstOrNull;
    if (offlineMatch != null) {
      await playItem(offlineMatch);
      return;
    }

    for (final pl in ref.read(playlistsProvider)) {
      final track = pl.tracks.where((t) => t.id == mediaId).firstOrNull;
      if (track != null) {
        await playItem(track);
        return;
      }
    }

    final queueIdx = state.queue.indexWhere((t) => t.id == mediaId);
    if (queueIdx != -1) {
      await jumpToIndex(queueIdx);
    }
  }

  Future<void> _handleCarPlaySearch(String query) async {
    final q = query.trim().toLowerCase();
    final offlineSongs = ref.read(offlineProvider).songs;
    if (q.isEmpty) {
      if (offlineSongs.isNotEmpty) {
        await playQueue(offlineSongs, playlistTitle: 'Offline Library');
      }
      return;
    }

    final offlineMatch = offlineSongs
        .where(
          (s) =>
              s.title.toLowerCase().contains(q) ||
              s.channel.toLowerCase().contains(q),
        )
        .firstOrNull;
    if (offlineMatch != null) {
      await playItem(offlineMatch);
      return;
    }

    final playlistMatch = ref
        .read(playlistsProvider)
        .where((pl) => pl.name.toLowerCase().contains(q))
        .firstOrNull;
    if (playlistMatch != null && playlistMatch.tracks.isNotEmpty) {
      await playQueue(playlistMatch.tracks, playlistTitle: playlistMatch.name);
      return;
    }

    try {
      final results = await ref.read(youtubeSearchServiceProvider).search(
            query,
            filter: DiscoverContentFilter.videos,
            sortOrder: DiscoverSortOrder.relevance,
          );
      if (results.isNotEmpty) {
        await playItem(results.first);
      }
    } catch (_) {}
  }

  Future<void> _hydratePrefs() async {
    final storage = ref.read(localStorageServiceProvider);
    final preset = await storage.loadDataSaverPreset();
    final skipThumbs = await storage.loadSkipThumbnails();
    final streamProxy = await storage.loadStreamProxyUrl();
    final apiKey = await storage.loadYoutubeApiKey();
    final last = await storage.loadLastPlayerState();
    if (!ref.mounted) return;

    final offlineSongs = ref.read(offlineProvider).songs;
    final restored = (!_clearedInSession && state.queue.isEmpty && last != null)
        ? restorePlayerStateFromMap(last, offlineSongs: offlineSongs)
        : null;

    state = state.copyWith(
      dataSaverPreset: preset,
      skipThumbnails: skipThumbs,
      streamProxyUrl: streamProxy,
      youtubeApiKey: apiKey,
      queue: restored?.queue,
      currentIndex: restored?.currentIndex,
      position: restored?.position,
      duration: restored?.duration,
      progress: restored?.progress,
      activePlaylistTitle: restored?.activePlaylistTitle,
      shuffleEnabled: restored?.shuffleEnabled,
      repeatMode: restored?.repeatMode,
      isPlaying: restored != null ? false : state.isPlaying,
    );
  }

  void _persistPlayerState({bool syncAudioHandler = true}) {
    if (syncAudioHandler) {
      ref.read(audioHandlerProvider)?.updateQueueItems(
            state.queue,
            currentIndex: state.currentIndex,
            title: state.activePlaylistTitle,
          );
    }
    unawaited(
      ref.read(localStorageServiceProvider).saveLastPlayerState(
            queue: state.queue,
            currentIndex: state.currentIndex,
            position: state.position,
            duration: state.duration,
            activePlaylistTitle: state.activePlaylistTitle,
            shuffleEnabled: state.shuffleEnabled,
            repeatMode: state.repeatMode,
          ),
    );
  }

  Future<void> playQueue(
    List<YouTubeItem> items, {
    int startIndex = 0,
    String? playlistTitle,
  }) async {
    if (items.isEmpty) return;
    if (items.length == 1 && items.first.isPlaylist && !items.first.isDirectUrl) {
      await playItem(items.first, playlistTitleOverride: playlistTitle);
      return;
    }
    final offlineSongs = ref.read(offlineProvider).songs;
    final resolvedItems = [
      for (final item in items)
        offlineSongs.where((s) => s.id == item.id).firstOrNull ?? item,
    ];
    final safeIndex = startIndex.clamp(0, resolvedItems.length - 1);
    state = state.copyWith(
      queue: resolvedItems,
      currentIndex: safeIndex,
      isPlaying: true,
      progress: 0.0,
      position: Duration.zero,
      clearError: true,
      activePlaylistTitle: playlistTitle,
      clearPlaylistTitle: playlistTitle == null,
    );
    await _startTrack(resolvedItems[safeIndex]);
  }

  Future<void> playItem(
    YouTubeItem item, {
    String? playlistTitleOverride,
  }) async {
    final service = ref.read(audioPlaybackServiceProvider);

    if (item.isPlaylist && !item.isDirectUrl) {
      final displayTitle = playlistTitleOverride ?? item.title;
      try {
        var tracks = const <YouTubeItem>[];
        Object? directError;
        if (state.onlineOnlyMode) {
          final apiKey = state.youtubeApiKey.trim();
          if (apiKey.isEmpty) {
            throw StateError(
              'YouTube API key is missing. Add one in Usage & Settings.',
            );
          }
          final apiSearch = YouTubeDataApiSearchService(apiKey: apiKey);
          try {
            tracks = await apiSearch.fetchPlaylistTracks(item.id);
          } finally {
            apiSearch.dispose();
          }
        } else {
          try {
            tracks = await service.fetchPlaylistTracks(item.id);
          } catch (e, s) {
            directError = e;
            AppLogger.error(
              'PlayerNotifier',
              'Direct playlist browse failed for "$displayTitle" (${item.id}), trying backend /playlist',
              e,
              s,
            );
          }

          if (tracks.isEmpty && state.streamProxyUrl.trim().isNotEmpty) {
            try {
              final backend = await BackendPlaylistService().fetchPlaylistMetadata(
                baseUrl: state.streamProxyUrl.trim(),
                playlistUrl: 'https://www.youtube.com/playlist?list=${item.id}',
                preset: state.dataSaverPreset,
              );
              tracks = [
                for (final t in backend.tracks)
                  YouTubeItem(
                    id: t.videoId,
                    title: t.title,
                    channel: t.artist,
                    thumbnailUrl:
                        'https://i.ytimg.com/vi/${t.videoId}/hqdefault.jpg',
                    publishedAt: DateTime.now(),
                    durationLabel: t.formattedDuration,
                  ),
              ];
            } catch (e, s) {
              AppLogger.error(
                'PlayerNotifier',
                'Backend /playlist fallback failed for "$displayTitle" (${item.id})',
                e,
                s,
              );
              if (directError != null) rethrow;
              rethrow;
            }
          } else if (tracks.isEmpty && directError != null) {
            throw directError;
          }
        }

        if (tracks.isEmpty) {
          ref
              .read(snackBarNoticeProvider.notifier)
              .show('No playable tracks found in "$displayTitle".');
          return;
        }
        await playQueue(tracks, startIndex: 0, playlistTitle: displayTitle);
      } catch (e, s) {
        AppLogger.error(
          'PlayerNotifier',
          'Could not load playlist "$displayTitle" (${item.id})',
          e,
          s,
        );
        ref
            .read(snackBarNoticeProvider.notifier)
            .show('Could not load playlist: $e');
      }
      return;
    }

    final offlineSongs = ref.read(offlineProvider).songs;
    final resolvedItem =
        offlineSongs.where((s) => s.id == item.id).firstOrNull ?? item;

    final existingIndex = state.queue.indexWhere((e) => e.id == resolvedItem.id);
    if (existingIndex != -1) {
      if (state.queue[existingIndex].isOffline != resolvedItem.isOffline) {
        final updatedQueue = [...state.queue];
        updatedQueue[existingIndex] = resolvedItem;
        state = state.copyWith(queue: updatedQueue);
      }
      await jumpToIndex(existingIndex);
      return;
    }

    final updatedQueue = [...state.queue, resolvedItem];
    state = state.copyWith(
      queue: updatedQueue,
      currentIndex: updatedQueue.length - 1,
      isPlaying: true,
      progress: 0.0,
      position: Duration.zero,
      clearError: true,
    );
    await _startTrack(resolvedItem);
  }

  /// Appends [item] to the end of the play queue, or starts playing it
  /// immediately if the queue is empty.
  Future<void> playNext(YouTubeItem item) async {
    if (item.isPlaylist) return;
    if (state.queue.isEmpty) {
      await playItem(item);
      return;
    }

    final offlineSongs = ref.read(offlineProvider).songs;
    final resolvedItem =
        offlineSongs.where((s) => s.id == item.id).firstOrNull ?? item;

    if (state.currentTrack?.id == resolvedItem.id) {
      ref.read(snackBarNoticeProvider.notifier).show(
            '"${resolvedItem.title}" is already playing.',
          );
      return;
    }

    final updatedQueue = [...state.queue];
    final existingIdx = updatedQueue.indexWhere((e) => e.id == resolvedItem.id);
    var adjustedCurrent = state.currentIndex;
    if (existingIdx != -1) {
      updatedQueue.removeAt(existingIdx);
      if (existingIdx < adjustedCurrent) {
        adjustedCurrent--;
      }
    }

    updatedQueue.add(resolvedItem);
    state = state.copyWith(
      queue: updatedQueue,
      currentIndex: adjustedCurrent,
    );
    _persistPlayerState();
  }

  Future<void> jumpToIndex(int index) async {
    if (index < 0 || index >= state.queue.length) return;
    state = state.copyWith(
      currentIndex: index,
      isPlaying: true,
      progress: 0.0,
      position: Duration.zero,
      clearError: true,
    );
    await _startTrack(state.queue[index]);
  }

  Future<void> _startTrack(YouTubeItem track) async {
    final gen = ++_playGeneration;
    final prevDownload = _activeProgressiveDownload;
    _activeProgressiveDownload = null;
    if (prevDownload != null) {
      unawaited(prevDownload.closeServer());
    }

    // Immediately pause any previous audio so it doesn't keep playing while
    // the newly selected song is connecting or buffering, without emitting
    // ProcessingState.idle (which would cause Android Auto to exit Now Playing).
    final audioHandler = ref.read(audioHandlerProvider);
    audioHandler?.setSwitchingTrack(true);
    audioHandler?.setCurrentTrack(track);
    audioHandler?.updateQueueItems(
      state.queue,
      currentIndex: state.currentIndex,
      title: state.activePlaylistTitle,
    );
    state = state.copyWith(
      isBuffering: true,
      isPlaying: false,
      position: Duration.zero,
      duration: Duration.zero,
      progress: 0.0,
      clearError: true,
    );
    await ref.read(audioPlaybackServiceProvider).pause();
    if (gen != _playGeneration) {
      audioHandler?.setSwitchingTrack(false);
      return;
    }

    // In Online Only mode, strictly use the official YouTube IFrame Player
    // and completely block all custom/external streaming server requests.
    if (state.onlineOnlyMode) {
      _hasLoadedAudioSource = false;
      await ref.read(audioPlaybackServiceProvider).stop();
      audioHandler?.setSwitchingTrack(false);
      if (track.isPlaylist || track.id.trim().isEmpty) {
        const msg = 'Unable to play this item with the Official YouTube Player.';
        state = state.copyWith(
          isBuffering: false,
          isPlaying: false,
          errorMessage: msg,
        );
        ref.read(snackBarNoticeProvider.notifier).show(msg);
        return;
      }
      state = state.copyWith(
        isBuffering: true,
        isPlaying: true,
        position: Duration.zero,
        duration: Duration.zero,
        progress: 0.0,
        clearError: true,
      );
      _persistPlayerState();
      if (_officialPlayerBridge != null) {
        await _officialPlayerBridge!.loadVideo(track.id);
      }
      return;
    }

    final offlineMatch =
        ref.read(offlineProvider).songs.where((s) => s.id == track.id).firstOrNull;
    var effectiveTrack = offlineMatch ?? track;
    if (offlineMatch != null && !track.isOffline) {
      final idx = state.queue.indexWhere((e) => e.id == track.id);
      if (idx != -1) {
        final updated = [...state.queue];
        updated[idx] = offlineMatch;
        state = state.copyWith(queue: updated);
      }
    }

    ref.read(usageProvider.notifier).recordTrackPlayed(isAudioOnly: true);
    _persistPlayerState();

    try {
      Uri? parallelPlayUri;
      if (!state.onlineOnlyMode &&
          !effectiveTrack.isOffline &&
          !effectiveTrack.isPlaylist) {
        final progressive = await ref
            .read(offlineProvider.notifier)
            .startProgressiveDownload(effectiveTrack, promoteToActive: true);
        if (gen != _playGeneration) {
          if (progressive != null) {
            await progressive.cancel();
          }
          return;
        }
        if (progressive != null) {
          _activeProgressiveDownload = progressive;
          parallelPlayUri = progressive.playUri;
          unawaited(
            progressive.completedItem.then((downloaded) {
              if (gen != _playGeneration) return;
              final idx = state.queue.indexWhere((e) => e.id == track.id);
              if (idx != -1) {
                final updated = [...state.queue];
                updated[idx] = downloaded;
                state = state.copyWith(queue: updated);
              }
            }).catchError((_) {}),
          );
        } else {
          final freshOffline = ref
              .read(offlineProvider)
              .songs
              .where((s) => s.id == track.id)
              .firstOrNull;
          if (freshOffline != null) {
            effectiveTrack = freshOffline;
          }
        }
      }

      if (gen != _playGeneration) return;
      state = state.copyWith(isBuffering: false, isPlaying: true);
      try {
        await ref.read(audioPlaybackServiceProvider).playItem(
              effectiveTrack,
              preset: state.dataSaverPreset,
              streamProxyBaseUrl: state.streamProxyUrl,
              overrideStreamUri: parallelPlayUri,
            );
        _hasLoadedAudioSource = true;
        audioHandler?.setSwitchingTrack(false);
      } catch (e, s) {
        final activeProg = _activeProgressiveDownload;
        if (parallelPlayUri != null &&
            activeProg != null &&
            gen == _playGeneration) {
          AppLogger.error(
            'PlayerNotifier',
            'Parallel stream failed, waiting for local file completion',
            e,
            s,
          );
          state = state.copyWith(isBuffering: true, isPlaying: false);
          final downloaded = await activeProg.completedItem;
          if (gen != _playGeneration) return;
          effectiveTrack = downloaded;
          state = state.copyWith(isBuffering: false, isPlaying: true);
          await ref.read(audioPlaybackServiceProvider).playItem(
                effectiveTrack,
                preset: state.dataSaverPreset,
                streamProxyBaseUrl: state.streamProxyUrl,
              );
          _hasLoadedAudioSource = true;
          audioHandler?.setSwitchingTrack(false);
        } else {
          rethrow;
        }
      }
    } catch (e, s) {
      audioHandler?.setSwitchingTrack(false);
      if (gen != _playGeneration) return;
      AppLogger.error(
        'PlayerNotifier',
        'Playback error for "${effectiveTrack.title}" (${effectiveTrack.id})',
        e,
        s,
      );
      state = state.copyWith(
        isBuffering: false,
        isPlaying: false,
        errorMessage: e.toString(),
      );
      ref.read(snackBarNoticeProvider.notifier).show('Playback error: $e');
    }
  }

  Future<void> togglePlayPause() async {
    if (state.queue.isEmpty) return;
    if (state.onlineOnlyMode) {
      final bridge = _officialPlayerBridge;
      if (bridge == null) return;
      if (state.isPlaying) {
        state = state.copyWith(isPlaying: false);
        await bridge.pause();
      } else {
        state = state.copyWith(isPlaying: true);
        await bridge.play();
      }
      _persistPlayerState();
      return;
    }
    final service = ref.read(audioPlaybackServiceProvider);
    try {
      if (state.isPlaying) {
        state = state.copyWith(isPlaying: false);
        await service.pause();
        _persistPlayerState();
      } else if (!_hasLoadedAudioSource && state.currentTrack != null) {
        final savedPosition = state.position;
        await _startTrack(state.currentTrack!);
        if (savedPosition > Duration.zero && _hasLoadedAudioSource) {
          await service.seek(savedPosition);
        }
      } else {
        state = state.copyWith(isPlaying: true);
        await service.resume();
      }
    } catch (e, s) {
      AppLogger.error('PlayerNotifier', 'togglePlayPause failed', e, s);
      state = state.copyWith(isPlaying: false, errorMessage: e.toString());
      ref.read(snackBarNoticeProvider.notifier).show('Playback error: $e');
    }
  }

  Future<void> skipPrevious() async {
    if (state.queue.isEmpty) return;
    final prev = state.currentIndex > 0
        ? state.currentIndex - 1
        : state.queue.length - 1;
    await jumpToIndex(prev);
  }

  Future<void> skipNext() async {
    if (state.queue.isEmpty) return;
    if (state.shuffleEnabled && state.queue.length > 1) {
      int next = _random.nextInt(state.queue.length);
      if (next == state.currentIndex) {
        next = (next + 1) % state.queue.length;
      }
      await jumpToIndex(next);
      return;
    }

    if (state.currentIndex + 1 >= state.queue.length &&
        state.repeatMode == QueueRepeatMode.off) {
      state = state.copyWith(isPlaying: false, progress: 0.0);
      return;
    }

    final next = (state.currentIndex + 1) % state.queue.length;
    await jumpToIndex(next);
  }

  Future<void> seekRatio(double ratio) async {
    final clamped = ratio.clamp(0.0, 1.0);
    state = state.copyWith(progress: clamped);
    if (state.onlineOnlyMode) {
      final totalSeconds = state.duration.inMilliseconds / 1000.0;
      if (_officialPlayerBridge != null && totalSeconds > 0) {
        await _officialPlayerBridge!.seekToSeconds(totalSeconds * clamped);
      }
      _persistPlayerState();
      return;
    }
    await ref.read(audioPlaybackServiceProvider).seekRatio(clamped);
    _persistPlayerState();
  }

  void toggleShuffle() {
    state = state.copyWith(shuffleEnabled: !state.shuffleEnabled);
    _persistPlayerState();
  }

  void cycleRepeatMode() {
    final next = switch (state.repeatMode) {
      QueueRepeatMode.off => QueueRepeatMode.all,
      QueueRepeatMode.all => QueueRepeatMode.one,
      QueueRepeatMode.one => QueueRepeatMode.off,
    };
    state = state.copyWith(repeatMode: next);
    _persistPlayerState();
  }

  void reorderQueue(int oldIndex, int newIndex) {
    if (oldIndex < 0 ||
        oldIndex >= state.queue.length ||
        newIndex < 0 ||
        newIndex >= state.queue.length ||
        oldIndex == newIndex) {
      return;
    }
    final updated = [...state.queue];
    final moved = updated.removeAt(oldIndex);
    updated.insert(newIndex, moved);

    var updatedCurrent = state.currentIndex;
    if (updatedCurrent == oldIndex) {
      updatedCurrent = newIndex;
    } else if (oldIndex < updatedCurrent && newIndex >= updatedCurrent) {
      updatedCurrent--;
    } else if (oldIndex > updatedCurrent && newIndex <= updatedCurrent) {
      updatedCurrent++;
    }

    state = state.copyWith(
      queue: updated,
      currentIndex: updatedCurrent,
    );
    _persistPlayerState();
  }

  Future<void> removeFromQueue(int index) async {
    if (index < 0 || index >= state.queue.length) return;
    if (state.queue.length == 1) {
      await clearQueue();
      return;
    }

    final updated = [...state.queue]..removeAt(index);
    if (index == state.currentIndex) {
      final nextIndex = index.clamp(0, updated.length - 1);
      state = state.copyWith(
        queue: updated,
        currentIndex: nextIndex,
        progress: 0.0,
        position: Duration.zero,
      );
      await _startTrack(updated[nextIndex]);
      return;
    }

    final updatedCurrent =
        index < state.currentIndex ? state.currentIndex - 1 : state.currentIndex;
    state = state.copyWith(
      queue: updated,
      currentIndex: updatedCurrent,
    );
    _persistPlayerState();
  }

  Future<void> clearQueue() async {
    ++_playGeneration;
    _hasLoadedAudioSource = false;
    _clearedInSession = true;
    final prevDownload = _activeProgressiveDownload;
    _activeProgressiveDownload = null;
    state = state.copyWith(
      queue: const [],
      currentIndex: 0,
      isPlaying: false,
      isBuffering: false,
      position: Duration.zero,
      duration: Duration.zero,
      progress: 0.0,
      clearPlaylistTitle: true,
      clearError: true,
    );
    final handler = ref.read(audioHandlerProvider);
    handler?.updateQueueItems(const []);
    handler?.mediaItem.add(null);
    await ref.read(localStorageServiceProvider).saveLastPlayerState(
          queue: const [],
          currentIndex: 0,
          position: Duration.zero,
          duration: Duration.zero,
          activePlaylistTitle: null,
          shuffleEnabled: state.shuffleEnabled,
          repeatMode: state.repeatMode,
        );
    if (prevDownload != null) {
      unawaited(prevDownload.closeServer());
    }
    await ref.read(audioPlaybackServiceProvider).stop();
  }

  void requestNotificationPermission() {
    state = state.copyWith(notificationPermissionGranted: true);
    ref
        .read(snackBarNoticeProvider.notifier)
        .show('Lock-screen and notification media controls enabled.');
  }

  Future<void> setDataSaverPreset(DataSaverPreset preset) async {
    state = state.copyWith(dataSaverPreset: preset);
    await ref.read(localStorageServiceProvider).saveDataSaverPreset(preset);
  }

  Future<void> setStreamProxyUrl(String url) async {
    final trimmed = url.trim();
    state = state.copyWith(streamProxyUrl: trimmed);
    await ref.read(localStorageServiceProvider).saveStreamProxyUrl(trimmed);
    ref.read(snackBarNoticeProvider.notifier).show(
          trimmed.isEmpty
              ? 'Cleared Audio Stream Backend URL.'
              : 'Saved Audio Stream Backend URL.',
        );
  }

  Future<void> setSkipThumbnails(bool skip) async {
    state = state.copyWith(skipThumbnails: skip);
    await ref.read(localStorageServiceProvider).saveSkipThumbnails(skip);
  }

  Future<void> setYoutubeApiKey(String key) async {
    final trimmed = key.trim();
    final nextOnlineOnly = trimmed.isEmpty ? false : state.onlineOnlyMode;
    state = state.copyWith(
      youtubeApiKey: trimmed,
      onlineOnlyMode: nextOnlineOnly,
    );
    final storage = ref.read(localStorageServiceProvider);
    await storage.saveYoutubeApiKey(trimmed);
    if (trimmed.isEmpty && state.onlineOnlyMode != nextOnlineOnly) {
      await storage.saveOnlineOnlyMode(false);
    }
    ref.read(snackBarNoticeProvider.notifier).show(
          trimmed.isEmpty
              ? 'Cleared YouTube API key.'
              : 'Saved YouTube API key.',
        );
  }

  Future<void> setOnlineOnlyMode(bool enabled) async {
    final wasPlaying = state.isPlaying;
    state = state.copyWith(onlineOnlyMode: enabled);
    await ref.read(onlineOnlyModeProvider.notifier).setEnabled(enabled);
    if (enabled) {
      _hasLoadedAudioSource = false;
      final activeProg = _activeProgressiveDownload;
      _activeProgressiveDownload = null;
      if (activeProg != null) {
        unawaited(activeProg.cancel());
      }
      await ref.read(audioPlaybackServiceProvider).stop();
      unawaited(ref.read(downloadQueueProvider.notifier).clearAllForOnlineOnly());
    } else {
      _hasLoadedAudioSource = false;
      if (wasPlaying && state.currentTrack != null) {
        unawaited(_startTrack(state.currentTrack!));
      } else {
        state = state.copyWith(isPlaying: false, isBuffering: false);
      }
    }
    ref.read(snackBarNoticeProvider.notifier).show(
          enabled
              ? 'Online Only mode enabled. All downloads disabled.'
              : 'Online Only mode disabled. Streaming servers & downloads enabled.',
        );
  }
}

class PlaylistsNotifier extends Notifier<List<UserPlaylist>> {
  static const _defaults = [
    UserPlaylist(
      id: 'pl-focus',
      name: 'Deep Focus Audio',
      category: 'Study & Focus',
      description: 'Low-bandwidth instrumental streams for deep coding.',
      tracks: [],
    ),
    UserPlaylist(
      id: 'pl-pods',
      name: 'Engineering Podcasts',
      category: 'Podcasts',
      description: 'Weekly software engineering and audio tech episodes.',
      tracks: [],
    ),
  ];

  @override
  List<UserPlaylist> build() {
    _hydrate();
    return _defaults;
  }

  Future<void> _hydrate() async {
    final saved = await ref.read(localStorageServiceProvider).loadPlaylists();
    if (saved != null && saved.isNotEmpty) {
      state = saved;
    }
  }

  Future<void> _persist() =>
      ref.read(localStorageServiceProvider).savePlaylists(state);

  void createPlaylist({
    required String name,
    String description = '',
    required String category,
    List<YouTubeItem> initialTracks = const [],
  }) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    final created = UserPlaylist(
      id: 'pl-${DateTime.now().millisecondsSinceEpoch}',
      name: trimmed,
      description: description.trim(),
      category: category.trim().isEmpty ? 'General' : category.trim(),
      tracks: initialTracks,
    );
    state = [created, ...state];
    _persist();
    ref.read(snackBarNoticeProvider.notifier).show('Created "$trimmed".');
  }

  void updatePlaylist({
    required String playlistId,
    required String name,
    required String description,
    required String category,
  }) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    state = [
      for (final pl in state)
        if (pl.id == playlistId)
          pl.copyWith(
            name: trimmed,
            description: description.trim(),
            category: category.trim().isEmpty ? 'General' : category.trim(),
          )
        else
          pl,
    ];
    _persist();
  }

  void deletePlaylist(String playlistId, {bool deleteOfflineSongs = false}) {
    final target = state.where((pl) => pl.id == playlistId).firstOrNull;
    state = state.where((pl) => pl.id != playlistId).toList();
    _persist();
    if (deleteOfflineSongs && target != null && target.tracks.isNotEmpty) {
      final removedCount = ref
          .read(offlineProvider.notifier)
          .deleteSongs(target.tracks.map((t) => t.id), showNotice: false);
      ref.read(snackBarNoticeProvider.notifier).show(
            removedCount > 0
                ? 'Deleted "${target.name}" and $removedCount offline song${removedCount == 1 ? '' : 's'}.'
                : 'Playlist "${target.name}" deleted.',
          );
      return;
    }
    ref.read(snackBarNoticeProvider.notifier).show('Playlist deleted.');
  }

  void reorderPlaylists(
    int oldIndex,
    int newIndex, {
    List<UserPlaylist>? visibleList,
  }) {
    if (visibleList == null) {
      if (oldIndex < 0 ||
          oldIndex >= state.length ||
          newIndex < 0 ||
          newIndex >= state.length) {
        return;
      }
      final updated = [...state];
      final moved = updated.removeAt(oldIndex);
      updated.insert(newIndex, moved);
      state = updated;
      _persist();
      return;
    }

    if (oldIndex < 0 ||
        oldIndex >= visibleList.length ||
        newIndex < 0 ||
        newIndex >= visibleList.length) {
      return;
    }
    final movedId = visibleList[oldIndex].id;
    final targetId = visibleList[newIndex].id;
    final fromIdx = state.indexWhere((p) => p.id == movedId);
    final toIdx = state.indexWhere((p) => p.id == targetId);
    if (fromIdx == -1 || toIdx == -1) return;
    final updated = [...state];
    final moved = updated.removeAt(fromIdx);
    updated.insert(toIdx, moved);
    state = updated;
    _persist();
  }

  void reorderTrackInPlaylist(String playlistId, int oldIndex, int newIndex) {
    state = [
      for (final playlist in state)
        if (playlist.id == playlistId)
          () {
            if (oldIndex < 0 ||
                oldIndex >= playlist.tracks.length ||
                newIndex < 0 ||
                newIndex >= playlist.tracks.length) {
              return playlist;
            }
            final updatedTracks = [...playlist.tracks];
            final moved = updatedTracks.removeAt(oldIndex);
            updatedTracks.insert(newIndex, moved);
            return playlist.copyWith(tracks: updatedTracks);
          }()
        else
          playlist,
    ];
    _persist();
  }

  void addTrackToPlaylist(String playlistId, YouTubeItem track) {
    state = [
      for (final playlist in state)
        if (playlist.id == playlistId)
          playlist.copyWith(
            tracks: playlist.tracks.any((t) => t.id == track.id)
                ? playlist.tracks
                : [...playlist.tracks, track],
          )
        else
          playlist,
    ];
    _persist();
    ref
        .read(snackBarNoticeProvider.notifier)
        .show('Added "${track.title}" to playlist.');
  }

  void removeTrackFromPlaylist(String playlistId, String trackId) {
    state = [
      for (final playlist in state)
        if (playlist.id == playlistId)
          playlist.copyWith(
            tracks: playlist.tracks.where((t) => t.id != trackId).toList(),
          )
        else
          playlist,
    ];
    _persist();
  }

  void createPlaylistAndAdd({
    required String name,
    String description = '',
    required String category,
    required YouTubeItem track,
  }) {
    createPlaylist(
      name: name,
      description: description,
      category: category,
      initialTracks: [track],
    );
  }

  void saveYouTubePlaylist(YouTubeItem playlistItem) {
    final exists = state.any((p) => p.id == playlistItem.id);
    if (!exists) {
      state = [
        UserPlaylist(
          id: playlistItem.id,
          name: playlistItem.title,
          category: 'General',
          isYouTubeSource: true,
          tracks: [playlistItem],
        ),
        ...state,
      ];
      _persist();
    }
    ref
        .read(snackBarNoticeProvider.notifier)
        .show('Saved playlist "${playlistItem.title}".');
  }

  /// Creates or updates a YouTube-sourced playlist with its resolved tracks
  /// using [playlistId] as the stable playlist ID.
  void upsertYouTubePlaylist({
    required String playlistId,
    required String name,
    required List<YouTubeItem> tracks,
    String category = 'Music',
  }) {
    final trimmedName = name.trim().isEmpty ? 'YouTube Playlist' : name.trim();
    final idx = state.indexWhere((p) => p.id == playlistId);
    if (idx != -1) {
      final existing = state[idx];
      final updated = [...state];
      updated[idx] = existing.copyWith(
        name: trimmedName,
        isYouTubeSource: true,
        tracks: tracks,
      );
      state = updated;
      _persist();
      return;
    }

    final created = UserPlaylist(
      id: playlistId,
      name: trimmedName,
      category: category,
      isYouTubeSource: true,
      tracks: tracks,
    );
    state = [created, ...state];
    _persist();
  }
}

class OfflineNotifier extends Notifier<OfflineState> {
  @override
  OfflineState build() {
    _hydrate();
    return const OfflineState();
  }

  Future<void> _hydrate() async {
    final storage = ref.read(localStorageServiceProvider);
    final songs = await storage.loadOfflineTracks();
    final playlists = await storage.loadPlaylists(offline: true);
    if (!ref.mounted) return;
    state = state.copyWith(
      songs: songs ?? state.songs,
      playlists: playlists ?? state.playlists,
    );
  }

  Future<void> _persistSongs() =>
      ref.read(localStorageServiceProvider).saveOfflineTracks(state.songs);

  Future<void> _persistPlaylists() => ref
      .read(localStorageServiceProvider)
      .savePlaylists(state.playlists, offline: true);

  void saveItem(YouTubeItem item) {
    final offlineItem = item.copyWith(isOffline: true);
    if (state.songs.any((e) => e.id == offlineItem.id)) return;
    state = state.copyWith(songs: [offlineItem, ...state.songs]);
    _persistSongs();
  }

  void importSongs(List<YouTubeItem> imported) {
    if (imported.isEmpty) return;
    final existingIds = state.songs.map((e) => e.id).toSet();
    final fresh = [
      for (final item in imported)
        if (!existingIds.contains(item.id)) item.copyWith(isOffline: true),
    ];
    if (fresh.isEmpty) return;
    state = state.copyWith(songs: [...fresh, ...state.songs]);
    _persistSongs();
    ref
        .read(snackBarNoticeProvider.notifier)
        .show('Imported ${fresh.length} audio file(s) to Offline Library.');
  }

  /// Cancels an active download or removes a queued download.
  Future<void> cancelDownload(String trackId) =>
      ref.read(downloadQueueProvider.notifier).cancelOrRemove(trackId);

  /// Starts or reuses a sequential download and resolves as soon as enough
  /// bytes are buffered for parallel playback.
  Future<ProgressiveTrackDownload?> startProgressiveDownload(
    YouTubeItem item, {
    bool promoteToActive = false,
  }) {
    if (ref.read(onlineOnlyModeProvider)) {
      return Future.value(null);
    }
    return ref
        .read(downloadQueueProvider.notifier)
        .enqueueSong(item, promoteToActive: promoteToActive);
  }

  Future<YouTubeItem?> downloadTrack(
    YouTubeItem item, {
    bool silentStart = false,
  }) async {
    if (item.isPlaylist) return null;
    if (ref.read(onlineOnlyModeProvider)) {
      if (!silentStart) {
        ref.read(snackBarNoticeProvider.notifier).show(
              'Downloads are disabled in Online Only mode.',
            );
      }
      return null;
    }
    final existing = state.songs.where((s) => s.id == item.id).firstOrNull;
    if (existing != null) {
      if (!silentStart) {
        ref.read(snackBarNoticeProvider.notifier).show(
              '"${item.title}" is already saved offline.',
              showOfflineAction: true,
            );
      }
      return existing;
    }

    try {
      final progressive =
          await ref.read(downloadQueueProvider.notifier).enqueueSong(item);
      if (progressive == null) {
        return state.songs.where((s) => s.id == item.id).firstOrNull;
      }
      return await progressive.completedItem;
    } catch (e, s) {
      if (e.toString().contains('Download cancelled')) {
        return null;
      }
      AppLogger.error('OfflineDownload', 'Failed saving "${item.title}"', e, s);
      ref
          .read(snackBarNoticeProvider.notifier)
          .show('Offline download failed: $e');
      return null;
    }
  }

  void deleteSong(String songId) {
    deleteSongs([songId]);
  }

  /// Batch-deletes all offline songs matching [songIds] in a single state
  /// update and persistence write, returning how many offline songs were removed.
  int deleteSongs(Iterable<String> songIds, {bool showNotice = true}) {
    final idSet = songIds.toSet();
    if (idSet.isEmpty) return 0;
    final downloadService = ref.read(offlineDownloadServiceProvider);
    var removedCount = 0;
    for (final song in state.songs) {
      if (idSet.contains(song.id)) {
        downloadService.deleteLocalFile(song.streamUrl);
        removedCount++;
      }
    }
    if (removedCount == 0) return 0;

    state = state.copyWith(
      songs: state.songs.where((s) => !idSet.contains(s.id)).toList(),
      playlists: [
        for (final pl in state.playlists)
          pl.copyWith(
            tracks: pl.tracks.where((t) => !idSet.contains(t.id)).toList(),
          ),
      ],
    );
    _persistSongs();
    _persistPlaylists();
    if (showNotice) {
      ref.read(snackBarNoticeProvider.notifier).show(
            removedCount == 1
                ? 'Removed offline track.'
                : 'Removed $removedCount offline tracks.',
          );
    }
    return removedCount;
  }

  void setActiveDownload(AutoSaveProgress? progress) {
    state = progress == null
        ? state.copyWith(clearDownload: true)
        : state.copyWith(activeDownload: progress);
  }

  void createOfflinePlaylist({
    required String name,
    required String category,
    List<YouTubeItem> initialTracks = const [],
  }) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    final created = UserPlaylist(
      id: 'off-pl-${DateTime.now().millisecondsSinceEpoch}',
      name: trimmed,
      category: category.trim().isEmpty ? 'General' : category.trim(),
      isOffline: true,
      tracks: initialTracks,
    );
    state = state.copyWith(playlists: [created, ...state.playlists]);
    _persistPlaylists();
    ref
        .read(snackBarNoticeProvider.notifier)
        .show('Created offline playlist "$trimmed".');
  }

  void updateOfflinePlaylist({
    required String playlistId,
    required String name,
    required String category,
  }) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    state = state.copyWith(
      playlists: [
        for (final pl in state.playlists)
          if (pl.id == playlistId)
            pl.copyWith(
              name: trimmed,
              category: category.trim().isEmpty ? 'General' : category.trim(),
            )
          else
            pl,
      ],
    );
    _persistPlaylists();
  }

  void deleteOfflinePlaylist(String playlistId) {
    state = state.copyWith(
      playlists: state.playlists.where((pl) => pl.id != playlistId).toList(),
    );
    _persistPlaylists();
    ref.read(snackBarNoticeProvider.notifier).show('Offline playlist deleted.');
  }

  void addTrackToOfflinePlaylist(String playlistId, YouTubeItem track) {
    state = state.copyWith(
      playlists: [
        for (final pl in state.playlists)
          if (pl.id == playlistId)
            pl.copyWith(
              tracks: pl.tracks.any((t) => t.id == track.id)
                  ? pl.tracks
                  : [...pl.tracks, track],
            )
          else
            pl,
      ],
    );
    _persistPlaylists();
    ref
        .read(snackBarNoticeProvider.notifier)
        .show('Added "${track.title}" to offline playlist.');
  }

  void removeTrackFromOfflinePlaylist(String playlistId, String trackId) {
    state = state.copyWith(
      playlists: [
        for (final pl in state.playlists)
          if (pl.id == playlistId)
            pl.copyWith(
              tracks: pl.tracks.where((t) => t.id != trackId).toList(),
            )
          else
            pl,
      ],
    );
    _persistPlaylists();
  }
}

class ProfileNotifier extends Notifier<UserProfile> {
  @override
  UserProfile build() {
    _hydrate();
    return const UserProfile();
  }

  Future<void> _hydrate() async {
    final loaded = await ref.read(localStorageServiceProvider).loadProfile();
    if (loaded != null) {
      state = loaded;
    }
  }

  Future<void> updateProfile({
    required String displayName,
    required String email,
    required String phone,
    required String bio,
    required String favoriteCategory,
  }) async {
    state = state.copyWith(
      displayName: displayName.trim().isEmpty ? 'Guest Listener' : displayName.trim(),
      email: email.trim(),
      phone: phone.trim(),
      bio: bio.trim(),
      favoriteCategory: favoriteCategory.trim().isEmpty
          ? 'Music'
          : favoriteCategory.trim(),
    );
    await ref.read(localStorageServiceProvider).saveProfile(state);
    ref.read(snackBarNoticeProvider.notifier).show('Profile saved locally.');
  }

  Future<void> signInWithProvider({
    required AuthProviderType provider,
    String? displayName,
    String? email,
    String? phone,
  }) async {
    final resolvedName = (displayName != null && displayName.trim().isNotEmpty)
        ? displayName.trim()
        : (state.displayName == 'Guest Listener'
            ? '${provider.label} Listener'
            : state.displayName);
    state = state.copyWith(
      provider: provider,
      displayName: resolvedName,
      email: email ?? state.email,
      phone: phone ?? state.phone,
      uid: '${provider.name}-${DateTime.now().millisecondsSinceEpoch}',
    );
    await ref.read(localStorageServiceProvider).saveProfile(state);
    ref.read(snackBarNoticeProvider.notifier).show(
          'Signed in via ${provider.label} & merged local library.',
        );
  }

  Future<void> signOut() async {
    state = state.copyWith(
      provider: AuthProviderType.local,
      uid: 'local-guest',
    );
    await ref.read(localStorageServiceProvider).saveProfile(state);
    ref.read(snackBarNoticeProvider.notifier).show('Returned to local guest mode.');
  }
}

class UsageNotifier extends Notifier<UsageState> {
  Timer? _timer;
  final DateTime _sessionStartedAt = DateTime.now();
  final String _liveSessionId =
      'sess-live-${DateTime.now().millisecondsSinceEpoch}';

  static final List<UsageSession> _seedSessions = [
    UsageSession(
      id: 'sess-1',
      startedAt: DateTime.now().subtract(const Duration(hours: 4)),
      durationSeconds: 1840,
      tracksPlayed: 7,
      rxBytes: 18 * 1024 * 1024,
      txBytes: 720 * 1024,
      isAudioOnly: true,
    ),
    UsageSession(
      id: 'sess-2',
      startedAt: DateTime.now().subtract(const Duration(days: 1, hours: 2)),
      durationSeconds: 1260,
      tracksPlayed: 4,
      rxBytes: 42 * 1024 * 1024,
      txBytes: 1200 * 1024,
      isAudioOnly: false,
    ),
    UsageSession(
      id: 'sess-3',
      startedAt: DateTime.now().subtract(const Duration(days: 2, hours: 5)),
      durationSeconds: 2410,
      tracksPlayed: 9,
      rxBytes: 22 * 1024 * 1024,
      txBytes: 850 * 1024,
      isAudioOnly: true,
    ),
  ];

  @override
  UsageState build() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _onTick());
    ref.onDispose(() => _timer?.cancel());
    _hydrate();
    return UsageState(sessions: _seedSessions);
  }

  Future<void> _hydrate() async {
    final storage = ref.read(localStorageServiceProvider);
    final sessions = await storage.loadUsageSessions();
    if (sessions != null && sessions.isNotEmpty) {
      state = state.copyWith(sessions: sessions);
    }
    await ref.read(trafficMeterServiceProvider).sampleDelta();
  }

  Future<void> _onTick() async {
    final nextElapsed = state.liveElapsedSeconds + 1;
    final player = ref.read(playerProvider);
    final track = player.currentTrack;
    final isOfflinePlayback = track?.isOffline ?? false;

    int deltaRx = 0;
    int deltaTx = 0;

    if (!isOfflinePlayback) {
      final sampled = await ref.read(trafficMeterServiceProvider).sampleDelta();
      if (sampled != null && (sampled.rxBytes > 0 || sampled.txBytes > 0)) {
        deltaRx = sampled.rxBytes;
        deltaTx = sampled.txBytes;
      } else if (player.isPlaying && track != null) {
        final shouldEstimate = sampled == null;
        if (shouldEstimate) {
          deltaRx = switch (player.dataSaverPreset) {
            DataSaverPreset.maxAudioSaver => 6 * 1024,
            DataSaverPreset.audioOnly => 16 * 1024,
          };
          deltaTx = (deltaRx * 0.03).round();
        }
      }
    }

    final totalDelta = deltaRx + deltaTx;
    final nextRx = state.liveRxBytes + deltaRx;
    final nextTx = state.liveTxBytes + deltaTx;

    state = state.copyWith(
      liveElapsedSeconds: nextElapsed,
      liveRxBytes: nextRx,
      liveTxBytes: nextTx,
      liveAudioOnlyBytes: state.liveAudioOnlyBytes + totalDelta,
    );

    if (nextElapsed % 30 == 0 && (nextRx + nextTx) > 0) {
      _persistLiveSessionSnapshot(isAudioOnly: true);
    }
  }

  void _persistLiveSessionSnapshot({required bool isAudioOnly}) {
    final snapshot = UsageSession(
      id: _liveSessionId,
      startedAt: _sessionStartedAt,
      durationSeconds: state.liveElapsedSeconds,
      tracksPlayed: state.liveTracksPlayed,
      rxBytes: state.liveRxBytes,
      txBytes: state.liveTxBytes,
      isAudioOnly: isAudioOnly,
    );
    final updated = [
      snapshot,
      ...state.sessions.where((s) => s.id != _liveSessionId),
    ].take(30).toList();
    state = state.copyWith(sessions: updated);
    ref.read(localStorageServiceProvider).saveUsageSessions(updated);
  }

  void recordDownloadTraffic({required int rxBytes}) {
    if (rxBytes <= 0) return;
    final txBytes = (rxBytes * 0.02).round();
    state = state.copyWith(
      liveRxBytes: state.liveRxBytes + rxBytes,
      liveTxBytes: state.liveTxBytes + txBytes,
      liveAudioOnlyBytes: state.liveAudioOnlyBytes + rxBytes + txBytes,
    );
  }

  void recordNetworkTraffic({required int rxBytes, required int txBytes}) {
    if (rxBytes <= 0 && txBytes <= 0) return;
    final player = ref.read(playerProvider);
    final track = player.currentTrack;
    if (track?.isOffline == true) return;
    final total = rxBytes + txBytes;

    state = state.copyWith(
      liveRxBytes: state.liveRxBytes + rxBytes,
      liveTxBytes: state.liveTxBytes + txBytes,
      liveAudioOnlyBytes: state.liveAudioOnlyBytes + total,
    );
  }

  void recordTrackPlayed({required bool isAudioOnly}) {
    state = state.copyWith(
      liveTracksPlayed: state.liveTracksPlayed + 1,
    );
  }

  void setGranularity(UsageGranularity granularity) {
    state = state.copyWith(granularity: granularity);
  }
}

class DiscoverNotifier extends Notifier<DiscoverState> {
  @override
  DiscoverState build() {
    _hydrateRecentQueries();
    return const DiscoverState();
  }

  Future<void> _hydrateRecentQueries() async {
    final saved =
        await ref.read(localStorageServiceProvider).loadRecentQueries();
    if (saved != null && saved.isNotEmpty) {
      state = state.copyWith(recentQueries: saved);
    }
  }

  Future<void> removeRecentQuery(String query) async {
    final updated = state.recentQueries
        .where((q) => q.toLowerCase() != query.toLowerCase())
        .toList();
    state = state.copyWith(recentQueries: updated);
    await ref.read(localStorageServiceProvider).saveRecentQueries(updated);
  }

  Future<void> search(String rawQuery) async {
    final trimmed = rawQuery.trim();
    if (trimmed.isEmpty) return;

    final updatedRecent = [
      trimmed,
      ...state.recentQueries.where(
        (q) => q.toLowerCase() != trimmed.toLowerCase(),
      ),
    ].take(10).toList();

    state = state.copyWith(
      query: trimmed,
      isLoading: true,
      clearError: true,
      recentQueries: updatedRecent,
    );
    ref.read(localStorageServiceProvider).saveRecentQueries(updatedRecent);

    try {
      final results = await ref.read(youtubeSearchServiceProvider).search(
            trimmed,
            filter: state.filter,
            sortOrder: state.sortOrder,
          );
      state = state.copyWith(
        isLoading: false,
        hasSearched: true,
        results: results,
      );
    } on YouTubeSearchException catch (e, s) {
      AppLogger.error('DiscoverNotifier', 'YouTubeSearchException', e, s);
      state = state.copyWith(
        isLoading: false,
        hasSearched: true,
        errorMessage: e.message,
      );
    } catch (e, s) {
      AppLogger.error('DiscoverNotifier', 'Unexpected search error', e, s);
      state = state.copyWith(
        isLoading: false,
        hasSearched: true,
        errorMessage: e.toString(),
      );
    }
  }

  void setFilter(DiscoverContentFilter filter) {
    state = state.copyWith(filter: filter);
    if (state.query.isNotEmpty) {
      search(state.query);
    }
  }

  void setSortOrder(DiscoverSortOrder sortOrder) {
    state = state.copyWith(sortOrder: sortOrder);
    if (state.query.isNotEmpty) {
      search(state.query);
    }
  }

  void clearSearch() {
    state = state.copyWith(
      query: '',
      results: const [],
      hasSearched: false,
      clearError: true,
    );
  }

  Future<void> playUrl(String rawUrl) async {
    final trimmed = rawUrl.trim();
    if (trimmed.isEmpty) return;

    final resolver = UrlFeedResolver();
    try {
      final resolved = await resolver.resolve(trimmed);
      if (resolved.items.isEmpty) return;

      await ref.read(playerProvider.notifier).playQueue(resolved.items);

      if (resolved.shouldAutoSaveOffline) {
        final first = resolved.items.first;
        final progress = AutoSaveProgress(
          title: first.title,
          mbDownloaded: 1.4,
          progress: 0.55,
        );
        state = state.copyWith(autoSaveProgress: progress);
        ref.read(offlineProvider.notifier).setActiveDownload(progress);

        await Future<void>.delayed(const Duration(milliseconds: 350));
        for (final item in resolved.items) {
          ref.read(offlineProvider.notifier).saveItem(item);
        }

        state = state.copyWith(clearAutoSave: true);
        ref.read(offlineProvider.notifier).setActiveDownload(null);
      }
    } finally {
      resolver.dispose();
    }
  }
}

final localStorageServiceProvider = Provider<LocalStorageService>(
  (ref) => LocalStorageService(),
);

final trafficMeterServiceProvider = Provider<TrafficMeterService>(
  (ref) => TrafficMeterService(),
);

final sharedAudioPlayerProvider = Provider<AudioPlayer?>((ref) => null);

final initialLastPlayerStateProvider = Provider<Map<String, dynamic>?>(
  (ref) => null,
);

PlayerState? restorePlayerStateFromMap(
  Map<String, dynamic>? last, {
  List<YouTubeItem> offlineSongs = const [],
}) {
  if (last == null) return null;
  try {
    final rawQueue = (last['queue'] as List<dynamic>?) ?? const [];
    final parsedQueue = rawQueue
        .map(
          (e) => YouTubeItem.fromJson(Map<String, dynamic>.from(e as Map)),
        )
        .toList();
    if (parsedQueue.isEmpty) return null;

    final restoredQueue = [
      for (final item in parsedQueue)
        offlineSongs.where((s) => s.id == item.id).firstOrNull ?? item,
    ];
    final rawIdx = (last['currentIndex'] as num?)?.toInt() ?? 0;
    final restoredIndex = rawIdx.clamp(0, restoredQueue.length - 1);
    final restoredPos = Duration(
      milliseconds: (last['positionMs'] as num?)?.toInt() ?? 0,
    );
    final restoredDur = Duration(
      milliseconds: (last['durationMs'] as num?)?.toInt() ?? 0,
    );
    final restoredProgress = restoredDur.inMilliseconds > 0
        ? (restoredPos.inMilliseconds / restoredDur.inMilliseconds)
            .clamp(0.0, 1.0)
        : 0.0;
    final repeatName = last['repeatMode'] as String?;
    final restoredRepeat = QueueRepeatMode.values.firstWhere(
      (e) => e.name == repeatName,
      orElse: () => QueueRepeatMode.off,
    );
    return PlayerState(
      queue: restoredQueue,
      currentIndex: restoredIndex,
      position: restoredPos,
      duration: restoredDur,
      progress: restoredProgress,
      activePlaylistTitle: last['activePlaylistTitle'] as String?,
      shuffleEnabled: (last['shuffleEnabled'] as bool?) ?? false,
      repeatMode: restoredRepeat,
      isPlaying: false,
    );
  } catch (_) {
    return null;
  }
}

final audioHandlerProvider = Provider<TubePulseAudioHandler?>((ref) => null);

class OnlineOnlyModeNotifier extends Notifier<bool> {
  @override
  bool build() {
    _hydrate();
    return true;
  }

  Future<void> _hydrate() async {
    final value =
        await ref.read(localStorageServiceProvider).loadOnlineOnlyMode();
    if (!ref.mounted) return;
    state = value;
  }

  Future<void> setEnabled(bool enabled) async {
    state = enabled;
    await ref.read(localStorageServiceProvider).saveOnlineOnlyMode(enabled);
  }
}

final onlineOnlyModeProvider = NotifierProvider<OnlineOnlyModeNotifier, bool>(
  OnlineOnlyModeNotifier.new,
);

final audioPlaybackServiceProvider = Provider<AudioPlaybackService>((ref) {
  final sharedPlayer = ref.watch(sharedAudioPlayerProvider);
  final handler = ref.watch(audioHandlerProvider);
  final service = JustAudioPlaybackService(
    player: sharedPlayer,
    audioHandler: handler,
    isOnlineOnlyMode: () => ref.read(onlineOnlyModeProvider),
  );
  ref.onDispose(service.dispose);
  return service;
});

final youtubeSearchServiceProvider = Provider<YouTubeSearchService>((ref) {
  final onlineOnly = ref.watch(onlineOnlyModeProvider);
  final apiKey = ref.watch(playerProvider.select((s) => s.youtubeApiKey));
  final service = (onlineOnly && apiKey.trim().isNotEmpty)
      ? YouTubeDataApiSearchService(apiKey: apiKey.trim())
      : KeylessYouTubeSearchService();
  ref.onDispose(service.dispose);
  return service;
});

final offlineDownloadServiceProvider = Provider<OfflineDownloadService>((ref) {
  final service = OfflineDownloadService();
  ref.onDispose(service.dispose);
  return service;
});

final themeModeProvider = NotifierProvider<ThemeModeNotifier, ThemeMode>(
  ThemeModeNotifier.new,
);

final snackBarNoticeProvider =
    NotifierProvider<SnackBarNoticeNotifier, SnackBarNotice?>(
  SnackBarNoticeNotifier.new,
);

final playerProvider = NotifierProvider<PlayerNotifier, PlayerState>(
  PlayerNotifier.new,
);

final playlistsProvider =
    NotifierProvider<PlaylistsNotifier, List<UserPlaylist>>(
  PlaylistsNotifier.new,
);

final offlineProvider = NotifierProvider<OfflineNotifier, OfflineState>(
  OfflineNotifier.new,
);

final profileProvider = NotifierProvider<ProfileNotifier, UserProfile>(
  ProfileNotifier.new,
);

final usageProvider = NotifierProvider<UsageNotifier, UsageState>(
  UsageNotifier.new,
);

final discoverProvider = NotifierProvider<DiscoverNotifier, DiscoverState>(
  DiscoverNotifier.new,
);
