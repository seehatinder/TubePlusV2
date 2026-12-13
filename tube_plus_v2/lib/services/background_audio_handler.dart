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
  }

  final AudioPlayer _player;
  StreamSubscription<PlaybackEvent>? _eventSub;

  Future<void> Function()? onSkipNext;
  Future<void> Function()? onSkipPrevious;
  Future<void> Function()? onExternalPlay;
  Future<void> Function()? onExternalPause;
  Future<void> Function(Duration position)? onExternalSeek;
  bool _externalMode = false;

  List<MediaItem> _offlineItems = const [];
  List<UserPlaylist> _offlinePlaylists = const [];
  List<UserPlaylist> _savedPlaylists = const [];

  void setCurrentTrack(YouTubeItem item) {
    final media = toMediaItem(item);
    mediaItem.add(media);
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

  void updateQueueItems(List<YouTubeItem> items) {
    queue.add(items.map(toMediaItem).toList());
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

  static MediaItem toMediaItem(YouTubeItem item) => MediaItem(
        id: item.id,
        title: item.title,
        artist: item.channel,
        artUri:
            item.thumbnailUrl.isNotEmpty ? Uri.tryParse(item.thumbnailUrl) : null,
      );

  @override
  Future<List<MediaItem>> getChildren(
    String parentMediaId, [
    Map<String, dynamic>? options,
  ]) async {
    return switch (parentMediaId) {
      AudioService.browsableRootId => const [
          MediaItem(
            id: 'folder_offline_library',
            title: 'Offline Library',
            playable: false,
          ),
          MediaItem(
            id: 'folder_offline_playlists',
            title: 'Offline Playlists',
            playable: false,
          ),
          MediaItem(
            id: 'folder_saved_playlists',
            title: 'Saved Playlists',
            playable: false,
          ),
          MediaItem(
            id: 'folder_recent_playback',
            title: 'Recent Playback',
            playable: false,
          ),
        ],
      'folder_offline_library' => _offlineItems,
      'folder_offline_playlists' => [
          for (final pl in _offlinePlaylists)
            MediaItem(
              id: 'pl_${pl.id}',
              title: pl.name,
              album: pl.category,
              playable: false,
            ),
        ],
      'folder_saved_playlists' => [
          for (final pl in _savedPlaylists)
            MediaItem(
              id: 'pl_${pl.id}',
              title: pl.name,
              album: pl.category,
              playable: false,
            ),
        ],
      _ => queue.value,
    };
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
      await onSkipNext!();
    }
  }

  @override
  Future<void> skipToPrevious() async {
    if (onSkipPrevious != null) {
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
    await stop();
  }

  PlaybackState _transformEvent(PlaybackEvent event) {
    return PlaybackState(
      controls: [
        MediaControl.skipToPrevious,
        if (_player.playing) MediaControl.pause else MediaControl.play,
        MediaControl.skipToNext,
        MediaControl.stop,
      ],
      systemActions: const {
        MediaAction.seek,
        MediaAction.seekForward,
        MediaAction.seekBackward,
      },
      androidCompactActionIndices: const [0, 1, 2],
      processingState: const {
        ProcessingState.idle: AudioProcessingState.idle,
        ProcessingState.loading: AudioProcessingState.loading,
        ProcessingState.buffering: AudioProcessingState.buffering,
        ProcessingState.ready: AudioProcessingState.ready,
        ProcessingState.completed: AudioProcessingState.completed,
      }[_player.processingState]!,
      playing: _player.playing,
      updatePosition: _player.position,
      bufferedPosition: _player.bufferedPosition,
      speed: _player.speed,
      queueIndex: event.currentIndex,
    );
  }
}
