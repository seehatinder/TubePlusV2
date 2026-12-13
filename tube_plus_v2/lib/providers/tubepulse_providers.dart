import 'dart:async';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tube_plus_v2/models/tubepulse_models.dart';
import 'package:tube_plus_v2/services/audio_playback_service.dart';
import 'package:tube_plus_v2/services/local_storage_service.dart';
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
    this.activeVideoUrl,
    this.activeVideoHeaders = const {},
    this.useYouTubeIframe = false,
    this.iframeVideoId,
    this.iframeSeekTarget,
    this.iframeSeekNonce = 0,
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
  final Uri? activeVideoUrl;
  final Map<String, String> activeVideoHeaders;
  final bool useYouTubeIframe;
  final String? iframeVideoId;
  final double? iframeSeekTarget;
  final int iframeSeekNonce;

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
    Uri? activeVideoUrl,
    bool clearVideo = false,
    Map<String, String>? activeVideoHeaders,
    bool? useYouTubeIframe,
    String? iframeVideoId,
    bool clearIframe = false,
    double? iframeSeekTarget,
    int? iframeSeekNonce,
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
      activeVideoUrl:
          clearVideo ? null : (activeVideoUrl ?? this.activeVideoUrl),
      activeVideoHeaders: clearVideo
          ? const {}
          : (activeVideoHeaders ?? this.activeVideoHeaders),
      useYouTubeIframe:
          clearIframe ? false : (useYouTubeIframe ?? this.useYouTubeIframe),
      iframeVideoId:
          clearIframe ? null : (iframeVideoId ?? this.iframeVideoId),
      iframeSeekTarget: iframeSeekTarget ?? this.iframeSeekTarget,
      iframeSeekNonce: iframeSeekNonce ?? this.iframeSeekNonce,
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

  @override
  PlayerState build() {
    final service = ref.watch(audioPlaybackServiceProvider);
    _playingSub?.cancel();
    _bufferingSub?.cancel();
    _positionSub?.cancel();
    _durationSub?.cancel();
    _progressSub?.cancel();
    _rxSub?.cancel();
    _completedSub?.cancel();

    _playingSub = service.playingStream.listen((playing) {
      state = state.copyWith(isPlaying: playing);
    });
    _bufferingSub = service.bufferingStream.listen((buffering) {
      state = state.copyWith(isBuffering: buffering);
    });
    _positionSub = service.positionStream.listen((pos) {
      state = state.copyWith(position: pos);
    });
    _durationSub = service.durationStream.listen((dur) {
      state = state.copyWith(duration: dur);
    });
    _progressSub = service.progressStream.listen((progress) {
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
    });

    _hydratePrefs();
    return const PlayerState();
  }

  Future<void> _hydratePrefs() async {
    final storage = ref.read(localStorageServiceProvider);
    final preset = await storage.loadDataSaverPreset();
    final skipThumbs = await storage.loadSkipThumbnails();
    state = state.copyWith(
      dataSaverPreset: preset,
      skipThumbnails: skipThumbs,
    );
  }

  Future<void> playQueue(
    List<YouTubeItem> items, {
    int startIndex = 0,
    String? playlistTitle,
  }) async {
    if (items.isEmpty) return;
    final safeIndex = startIndex.clamp(0, items.length - 1);
    state = state.copyWith(
      queue: items,
      currentIndex: safeIndex,
      isPlaying: true,
      progress: 0.0,
      position: Duration.zero,
      clearError: true,
      activePlaylistTitle: playlistTitle,
      clearPlaylistTitle: playlistTitle == null,
    );
    await _startTrack(items[safeIndex]);
  }

  Future<void> playItem(YouTubeItem item) async {
    final service = ref.read(audioPlaybackServiceProvider);

    if (item.isPlaylist && !item.isDirectUrl) {
      try {
        final tracks = await service.fetchPlaylistTracks(item.id);
        if (tracks.isEmpty) {
          ref
              .read(snackBarNoticeProvider.notifier)
              .show('No playable tracks found in "${item.title}".');
          return;
        }
        await playQueue(tracks, startIndex: 0, playlistTitle: item.title);
      } catch (e, s) {
        AppLogger.error(
          'PlayerNotifier',
          'Could not load playlist "${item.title}" (${item.id})',
          e,
          s,
        );
        ref
            .read(snackBarNoticeProvider.notifier)
            .show('Could not load playlist: $e');
      }
      return;
    }

    final existingIndex = state.queue.indexWhere((e) => e.id == item.id);
    if (existingIndex != -1) {
      await jumpToIndex(existingIndex);
      return;
    }

    final updatedQueue = [...state.queue, item];
    state = state.copyWith(
      queue: updatedQueue,
      currentIndex: updatedQueue.length - 1,
      isPlaying: true,
      progress: 0.0,
      position: Duration.zero,
      clearError: true,
    );
    await _startTrack(item);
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
    ref.read(usageProvider.notifier).recordTrackPlayed(
          isAudioOnly: track.isOffline || state.dataSaverPreset.isAudioOnly,
        );
    state = state.copyWith(clearVideo: true, clearIframe: true, clearError: true);
    try {
      final resolved = await ref.read(audioPlaybackServiceProvider).playItem(
            track,
            preset: state.dataSaverPreset,
          );
      if (resolved != null) {
        if (resolved.useIframeFallback || resolved.audioUrl == null) {
          state = state.copyWith(
            useYouTubeIframe: true,
            iframeVideoId: resolved.videoId ?? track.id,
            isPlaying: true,
            isBuffering: true,
          );
        } else if (resolved.videoUrl != null) {
          state = state.copyWith(
            activeVideoUrl: resolved.videoUrl,
            activeVideoHeaders: resolved.videoHeaders,
          );
        }
      }
    } catch (e, s) {
      AppLogger.error(
        'PlayerNotifier',
        'Playback error for "${track.title}" (${track.id})',
        e,
        s,
      );
      if (!track.isDirectUrl && !track.isOffline) {
        AppLogger.info(
          'PlayerNotifier',
          'Falling back to YouTube IFrame for "${track.title}" (${track.id})',
        );
        // Guaranteed fallback to YouTube IFrame player instead of failing with Source error.
        state = state.copyWith(
          useYouTubeIframe: true,
          iframeVideoId: track.id,
          isPlaying: true,
          clearError: true,
        );
        return;
      }
      state = state.copyWith(
        isPlaying: false,
        errorMessage: e.toString(),
      );
      ref.read(snackBarNoticeProvider.notifier).show('Playback error: $e');
    }
  }

  void updateIframePlayback({
    bool? isPlaying,
    bool? isBuffering,
    Duration? position,
    Duration? duration,
    bool completed = false,
    String? errorMessage,
  }) {
    if (!state.useYouTubeIframe) return;
    final pos = position ?? state.position;
    final dur = duration ?? state.duration;
    final progress = dur.inMilliseconds > 0
        ? (pos.inMilliseconds / dur.inMilliseconds).clamp(0.0, 1.0)
        : state.progress;
    state = state.copyWith(
      isPlaying: isPlaying ?? state.isPlaying,
      isBuffering: isBuffering ?? state.isBuffering,
      position: pos,
      duration: dur,
      progress: progress,
      errorMessage: errorMessage,
    );
    if (errorMessage != null) {
      ref.read(snackBarNoticeProvider.notifier).show(errorMessage);
    }
    if (completed) {
      if (state.repeatMode == QueueRepeatMode.one && state.currentTrack != null) {
        state = state.copyWith(
          iframeSeekTarget: 0,
          iframeSeekNonce: state.iframeSeekNonce + 1,
          isPlaying: true,
        );
      } else {
        skipNext();
      }
    }
  }

  Future<void> togglePlayPause() async {
    if (state.queue.isEmpty) return;
    if (state.useYouTubeIframe) {
      state = state.copyWith(isPlaying: !state.isPlaying);
      return;
    }
    final service = ref.read(audioPlaybackServiceProvider);
    try {
      if (state.isPlaying) {
        state = state.copyWith(isPlaying: false);
        await service.pause();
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
    if (state.useYouTubeIframe) {
      if (state.duration.inSeconds > 0) {
        state = state.copyWith(
          iframeSeekTarget: state.duration.inSeconds * clamped,
          iframeSeekNonce: state.iframeSeekNonce + 1,
        );
      }
      return;
    }
    await ref.read(audioPlaybackServiceProvider).seekRatio(clamped);
  }

  void toggleShuffle() {
    state = state.copyWith(shuffleEnabled: !state.shuffleEnabled);
  }

  void cycleRepeatMode() {
    final next = switch (state.repeatMode) {
      QueueRepeatMode.off => QueueRepeatMode.all,
      QueueRepeatMode.all => QueueRepeatMode.one,
      QueueRepeatMode.one => QueueRepeatMode.off,
    };
    state = state.copyWith(repeatMode: next);
  }

  void requestNotificationPermission() {
    state = state.copyWith(notificationPermissionGranted: true);
    ref
        .read(snackBarNoticeProvider.notifier)
        .show('Lock-screen and notification media controls enabled.');
  }

  Future<void> setDataSaverPreset(DataSaverPreset preset) async {
    final track = state.currentTrack;
    final switchingToIframeVideo = !preset.isAudioOnly &&
        track != null &&
        !track.isOffline &&
        !track.isDirectUrl &&
        state.activeVideoUrl == null &&
        !state.useYouTubeIframe;

    if (switchingToIframeVideo) {
      await ref.read(audioPlaybackServiceProvider).pause();
      state = state.copyWith(
        dataSaverPreset: preset,
        useYouTubeIframe: true,
        iframeVideoId: track.id,
      );
    } else {
      state = state.copyWith(dataSaverPreset: preset);
    }
    await ref.read(localStorageServiceProvider).saveDataSaverPreset(preset);
  }

  Future<void> setSkipThumbnails(bool skip) async {
    state = state.copyWith(skipThumbnails: skip);
    await ref.read(localStorageServiceProvider).saveSkipThumbnails(skip);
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

  void deletePlaylist(String playlistId) {
    state = state.where((pl) => pl.id != playlistId).toList();
    _persist();
    ref.read(snackBarNoticeProvider.notifier).show('Playlist deleted.');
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

  void deleteSong(String songId) {
    state = state.copyWith(
      songs: state.songs.where((s) => s.id != songId).toList(),
      playlists: [
        for (final pl in state.playlists)
          pl.copyWith(
            tracks: pl.tracks.where((t) => t.id != songId).toList(),
          ),
      ],
    );
    _persistSongs();
    _persistPlaylists();
    ref.read(snackBarNoticeProvider.notifier).show('Removed offline track.');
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
  int _zeroTrafficPlayingStreak = 0;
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
    final isAudioOnly = isOfflinePlayback || player.dataSaverPreset.isAudioOnly;

    int deltaRx = 0;
    int deltaTx = 0;

    if (!isOfflinePlayback) {
      final sampled = await ref.read(trafficMeterServiceProvider).sampleDelta();
      if (sampled != null && (sampled.rxBytes > 0 || sampled.txBytes > 0)) {
        _zeroTrafficPlayingStreak = 0;
        deltaRx = sampled.rxBytes;
        deltaTx = sampled.txBytes;
      } else if (player.isPlaying && track != null) {
        final shouldEstimate = sampled == null ||
            (player.useYouTubeIframe && ++_zeroTrafficPlayingStreak >= 2);
        if (shouldEstimate) {
          deltaRx = switch (player.dataSaverPreset) {
            DataSaverPreset.maxAudioSaver => 6 * 1024,
            DataSaverPreset.audioOnly => 16 * 1024,
            DataSaverPreset.standardVideo => 180 * 1024,
          };
          deltaTx = (deltaRx * 0.03).round();
        }
      } else {
        _zeroTrafficPlayingStreak = 0;
      }
    }

    final totalDelta = deltaRx + deltaTx;
    final nextRx = state.liveRxBytes + deltaRx;
    final nextTx = state.liveTxBytes + deltaTx;

    state = state.copyWith(
      liveElapsedSeconds: nextElapsed,
      liveRxBytes: nextRx,
      liveTxBytes: nextTx,
      liveAudioOnlyBytes:
          state.liveAudioOnlyBytes + (isAudioOnly ? totalDelta : 0),
      liveVideoBytes: state.liveVideoBytes + (!isAudioOnly ? totalDelta : 0),
    );

    if (nextElapsed % 30 == 0 && (nextRx + nextTx) > 0) {
      _persistLiveSessionSnapshot(isAudioOnly: isAudioOnly);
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

  void recordNetworkTraffic({required int rxBytes, required int txBytes}) {
    if (rxBytes <= 0 && txBytes <= 0) return;
    final player = ref.read(playerProvider);
    final track = player.currentTrack;
    if (track?.isOffline == true) return;
    final isAudioOnly = player.dataSaverPreset.isAudioOnly;
    final total = rxBytes + txBytes;

    state = state.copyWith(
      liveRxBytes: state.liveRxBytes + rxBytes,
      liveTxBytes: state.liveTxBytes + txBytes,
      liveAudioOnlyBytes:
          state.liveAudioOnlyBytes + (isAudioOnly ? total : 0),
      liveVideoBytes: state.liveVideoBytes + (!isAudioOnly ? total : 0),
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
        ref.read(snackBarNoticeProvider.notifier).show(
              'Saved "${first.title}" to Offline.',
              showOfflineAction: true,
            );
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

final audioPlaybackServiceProvider = Provider<AudioPlaybackService>((ref) {
  final service = JustAudioPlaybackService();
  ref.onDispose(service.dispose);
  return service;
});

final youtubeSearchServiceProvider = Provider<YouTubeSearchService>((ref) {
  final service = KeylessYouTubeSearchService();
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
