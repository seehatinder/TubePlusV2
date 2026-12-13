import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:just_audio/just_audio.dart';
import 'package:tube_plus_v2/models/tubepulse_models.dart';

/// Background audio & Android Auto / Apple CarPlay media browser handler.
class TubePulseAudioHandler extends BaseAudioHandler
    with QueueHandler, SeekHandler {
  TubePulseAudioHandler(this._player) {
    _eventSub = _player.playbackEventStream.listen((event) {
      if (!_externalMode) {
        playbackState.add(_transformEvent(event));
      }
    });
    _durationSub = _player.durationStream.listen((dur) {
      final current = mediaItem.value;
      if (dur != null &&
          dur > Duration.zero &&
          current != null &&
          current.duration != dur) {
        mediaItem.add(current.copyWith(duration: dur));
      }
    });
  }

  final AudioPlayer _player;
  StreamSubscription<PlaybackEvent>? _eventSub;
  StreamSubscription<Duration?>? _durationSub;

  Future<void> Function()? onSkipNext;
  Future<void> Function()? onSkipPrevious;
  Future<void> Function(int index)? onSkipToQueueItem;
  Future<void> Function(String mediaId, Map<String, dynamic>? extras)?
      onPlayMediaId;
  Future<void> Function(String query)? onPlayFromSearch;
  Future<void> Function()? onExternalPlay;
  Future<void> Function()? onExternalPause;
  Future<void> Function(Duration position)? onExternalSeek;
  bool _externalMode = false;
  bool _isSwitchingTrack = false;
  int? _queueIndex;
  List<String> _lastQueueIds = const [];
  String? _lastQueueTitle;

  List<MediaItem> _offlineItems = const [];
  List<UserPlaylist> _offlinePlaylists = const [];
  List<UserPlaylist> _savedPlaylists = const [];

  void setCurrentTrack(YouTubeItem item) {
    final media = toMediaItem(item);
    mediaItem.add(media);
  }

  void setSwitchingTrack(bool switching) {
    _isSwitchingTrack = switching;
    if (!_externalMode) {
      playbackState.add(_transformEvent(_player.playbackEvent));
    }
  }

  void setExternalMode(bool enabled) {
    _externalMode = enabled;
  }

  void setExternalPlaybackState({
    required bool playing,
    required bool buffering,
    Duration position = Duration.zero,
  }) {
    _externalMode = true;
    playbackState.add(
      PlaybackState(
        controls: [
          MediaControl.skipToPrevious,
          if (playing) MediaControl.pause else MediaControl.play,
          MediaControl.skipToNext,
          MediaControl.stop,
        ],
        systemActions: const {
          MediaAction.seek,
          MediaAction.seekForward,
          MediaAction.seekBackward,
        },
        androidCompactActionIndices: const [0, 1, 2],
        processingState: buffering
            ? AudioProcessingState.buffering
            : AudioProcessingState.ready,
        playing: playing,
        updatePosition: position,
      ),
    );
  }

  void updateQueueItems(
    List<YouTubeItem> items, {
    int? currentIndex,
    String? title,
  }) {
    final nextTitle = title ?? 'Up Next';
    if (items.isEmpty) {
      _queueIndex = null;
      if (_lastQueueIds.isNotEmpty) {
        _lastQueueIds = const [];
        queue.add(const []);
      }
      if (_lastQueueTitle != nextTitle) {
        _lastQueueTitle = nextTitle;
        queueTitle.add(nextTitle);
      }
      return;
    }

    final clampedIndex = currentIndex?.clamp(0, items.length - 1);
    final indexChanged = clampedIndex != null && clampedIndex != _queueIndex;
    if (clampedIndex != null) {
      _queueIndex = clampedIndex;
    }
    if (_lastQueueTitle != nextTitle) {
      _lastQueueTitle = nextTitle;
      queueTitle.add(nextTitle);
    }

    var changed = items.length != _lastQueueIds.length;
    if (!changed) {
      for (var i = 0; i < items.length; i++) {
        if (items[i].id != _lastQueueIds[i]) {
          changed = true;
          break;
        }
      }
    }
    if (changed) {
      _lastQueueIds = [for (final item in items) item.id];
      queue.add(items.map(toMediaItem).toList());
    }
    if ((changed || indexChanged) && !_externalMode) {
      playbackState.add(_transformEvent(_player.playbackEvent));
    }
  }

  void updateMediaTree({
    required List<YouTubeItem> offlineTracks,
    required List<UserPlaylist> offlinePlaylists,
    required List<UserPlaylist> savedPlaylists,
  }) {
    _offlineItems = offlineTracks.map(toMediaItem).toList();
    _offlinePlaylists = offlinePlaylists;
    _savedPlaylists = savedPlaylists;
  }

  static Duration? _parseDurationLabel(String label) {
    final trimmed = label.trim();
    if (trimmed.isEmpty) return null;
    final parts = trimmed.split(':').map(int.tryParse).toList();
    if (parts.any((p) => p == null)) return null;
    if (parts.length == 2) {
      return Duration(minutes: parts[0]!, seconds: parts[1]!);
    }
    if (parts.length == 3) {
      return Duration(hours: parts[0]!, minutes: parts[1]!, seconds: parts[2]!);
    }
    return null;
  }

  static MediaItem toMediaItem(YouTubeItem item) => MediaItem(
        id: item.id,
        title: item.title,
        artist: item.channel,
        duration: _parseDurationLabel(item.durationLabel),
        artUri:
            item.thumbnailUrl.isNotEmpty ? Uri.tryParse(item.thumbnailUrl) : null,
      );

  @override
  Future<List<MediaItem>> getChildren(
    String parentMediaId, [
    Map<String, dynamic>? options,
  ]) async {
    if (parentMediaId == AudioService.browsableRootId) {
      return const [
        MediaItem(
          id: 'folder_offline_library',
          title: 'Offline Library',
          playable: false,
        ),
        MediaItem(
          id: 'folder_saved_playlists',
          title: 'Playlists',
          playable: false,
        ),
        MediaItem(
          id: 'folder_current_queue',
          title: 'Up Next Queue',
          playable: false,
        ),
      ];
    }
    if (parentMediaId == 'folder_offline_library') {
      return _offlineItems;
    }
    if (parentMediaId == 'folder_offline_playlists') {
      return [
        for (final pl in _offlinePlaylists)
          MediaItem(
            id: 'pl_${pl.id}',
            title: pl.name,
            album: '${pl.category} · ${pl.tracks.length} tracks',
            playable: false,
          ),
      ];
    }
    if (parentMediaId == 'folder_saved_playlists') {
      return [
        for (final pl in _savedPlaylists)
          MediaItem(
            id: 'pl_${pl.id}',
            title: pl.name,
            album: '${pl.category} · ${pl.tracks.length} tracks',
            playable: false,
          ),
      ];
    }
    if (parentMediaId.startsWith('pl_')) {
      final plId = parentMediaId.substring(3);
      final pl = [..._savedPlaylists, ..._offlinePlaylists]
          .where((p) => p.id == plId)
          .firstOrNull;
      if (pl != null) {
        return [
          for (var i = 0; i < pl.tracks.length; i++)
            toMediaItem(pl.tracks[i]).copyWith(
              album: pl.name,
              extras: {'playlistId': pl.id, 'index': i},
            ),
        ];
      }
    }
    if (parentMediaId == 'folder_current_queue') {
      return queue.value;
    }
    return queue.value;
  }

  @override
  Future<void> playFromMediaId(
    String mediaId, [
    Map<String, dynamic>? extras,
  ]) async {
    if (onPlayMediaId != null) {
      await onPlayMediaId!(mediaId, extras);
    }
  }

  @override
  Future<void> playFromSearch(
    String query, [
    Map<String, dynamic>? extras,
  ]) async {
    if (onPlayFromSearch != null) {
      await onPlayFromSearch!(query);
    }
  }

  @override
  Future<List<MediaItem>> search(
    String query, [
    Map<String, dynamic>? extras,
  ]) async {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return _offlineItems;
    return _offlineItems
        .where(
          (item) =>
              item.title.toLowerCase().contains(q) ||
              (item.artist?.toLowerCase().contains(q) ?? false),
        )
        .toList();
  }

  @override
  Future<void> skipToQueueItem(int index) async {
    if (onSkipToQueueItem != null) {
      await onSkipToQueueItem!(index);
    }
  }

  @override
  Future<void> play() =>
      _externalMode && onExternalPlay != null ? onExternalPlay!() : _player.play();

  @override
  Future<void> pause() =>
      _externalMode && onExternalPause != null ? onExternalPause!() : _player.pause();

  @override
  Future<void> seek(Duration position) =>
      _externalMode && onExternalSeek != null
          ? onExternalSeek!(position)
          : _player.seek(position);

  @override
  Future<void> skipToNext() async {
    if (onSkipNext != null) {
      setSwitchingTrack(true);
      await onSkipNext!();
    }
  }

  @override
  Future<void> skipToPrevious() async {
    if (onSkipPrevious != null) {
      setSwitchingTrack(true);
      await onSkipPrevious!();
    }
  }

  @override
  Future<void> stop() async {
    _externalMode = false;
    await _player.stop();
  }

  @override
  Future<void> onTaskRemoved() async {
    await _eventSub?.cancel();
    await _durationSub?.cancel();
    await stop();
  }

  PlaybackState _transformEvent(PlaybackEvent event) {
    final mappedState = (_isSwitchingTrack &&
            _player.processingState == ProcessingState.idle)
        ? AudioProcessingState.buffering
        : const {
            ProcessingState.idle: AudioProcessingState.idle,
            ProcessingState.loading: AudioProcessingState.loading,
            ProcessingState.buffering: AudioProcessingState.buffering,
            ProcessingState.ready: AudioProcessingState.ready,
            ProcessingState.completed: AudioProcessingState.completed,
          }[_player.processingState]!;

    return PlaybackState(
      controls: [
        MediaControl.skipToPrevious,
        if (_player.playing || _isSwitchingTrack)
          MediaControl.pause
        else
          MediaControl.play,
        MediaControl.skipToNext,
        MediaControl.stop,
      ],
      systemActions: const {
        MediaAction.seek,
        MediaAction.seekForward,
        MediaAction.seekBackward,
      },
      androidCompactActionIndices: const [0, 1, 2],
      processingState: mappedState,
      playing: _player.playing || _isSwitchingTrack,
      updatePosition: _player.position,
      bufferedPosition: _player.bufferedPosition,
      speed: _player.speed,
      queueIndex: _queueIndex ?? event.currentIndex,
    );
  }
}
