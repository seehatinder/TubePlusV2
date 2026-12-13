import 'package:audio_service/audio_service.dart';
import 'package:just_audio/just_audio.dart';
import 'package:tube_plus_v2/models/tubepulse_models.dart';

/// Background audio & Android Auto / Apple CarPlay media browser handler.
class TubePulseAudioHandler extends BaseAudioHandler
    with QueueHandler, SeekHandler {
  TubePulseAudioHandler(this._player) {
    _player.playbackEventStream.map(_transformEvent).pipe(playbackState);
  }

  final AudioPlayer _player;

  List<MediaItem> _offlineItems = const [];
  List<UserPlaylist> _offlinePlaylists = const [];
  List<UserPlaylist> _savedPlaylists = const [];

  void updateMediaTree({
    required List<YouTubeItem> offlineTracks,
    required List<UserPlaylist> offlinePlaylists,
    required List<UserPlaylist> savedPlaylists,
  }) {
    _offlineItems = offlineTracks.map(_toMediaItem).toList();
    _offlinePlaylists = offlinePlaylists;
    _savedPlaylists = savedPlaylists;
  }

  static MediaItem _toMediaItem(YouTubeItem item) => MediaItem(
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
  Future<void> play() => _player.play();

  @override
  Future<void> pause() => _player.pause();

  @override
  Future<void> seek(Duration position) => _player.seek(position);

  @override
  Future<void> stop() => _player.stop();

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
