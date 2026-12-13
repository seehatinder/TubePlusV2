import 'dart:async';

import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:tube_plus_v2/models/tubepulse_models.dart';
import 'package:tube_plus_v2/services/youtube_stream_resolver.dart';
import 'package:tube_plus_v2/utils/app_logger.dart';
import 'package:youtube_explode_dart/youtube_explode_dart.dart';

abstract interface class AudioPlaybackService {
  Stream<bool> get playingStream;
  Stream<bool> get bufferingStream;
  Stream<Duration> get positionStream;
  Stream<Duration> get durationStream;
  Stream<double> get progressStream;
  Stream<int> get rxBytesDeltaStream;
  Stream<void> get completedStream;

  Future<ResolvedMediaStream?> playItem(
    YouTubeItem item, {
    required DataSaverPreset preset,
  });
  Future<void> pause();
  Future<void> resume();
  Future<void> seek(Duration position);
  Future<void> seekRatio(double ratio);
  Future<List<YouTubeItem>> fetchPlaylistTracks(String playlistId);
  void dispose();
}

class JustAudioPlaybackService implements AudioPlaybackService {
  JustAudioPlaybackService({
    AudioPlayer? player,
    YoutubeExplode? yt,
    YouTubeStreamResolver? resolver,
  })  : _player = player ?? AudioPlayer(),
        _yt = yt ?? YoutubeExplode(),
        _resolver = resolver ?? YouTubeStreamResolver() {
    _initAudioSession();
    _playbackEventSub = _player.playbackEventStream.listen(
      (_) {},
      onError: (Object e, StackTrace s) {
        AppLogger.error('JustAudio', 'ExoPlayer playbackEventStream error', e, s);
      },
    );
    _playerSub = _player.playerStateStream.listen((state) {
      _playingController.add(state.playing);
      _bufferingController.add(
        state.processingState == ProcessingState.loading ||
            state.processingState == ProcessingState.buffering,
      );
      if (state.processingState == ProcessingState.completed) {
        _completedController.add(null);
      }
    });
    _durationSub = _player.durationStream.listen((dur) {
      if (dur != null) {
        _durationController.add(dur);
      }
    });
    _positionSub = _player.positionStream.listen((pos) {
      _positionController.add(pos);
      final duration = _player.duration;
      if (duration != null && duration.inMilliseconds > 0) {
        _progressController.add(
          (pos.inMilliseconds / duration.inMilliseconds).clamp(0.0, 1.0),
        );
      }
    });
  }

  final AudioPlayer _player;
  final YoutubeExplode _yt;
  final YouTubeStreamResolver _resolver;

  final _playingController = StreamController<bool>.broadcast();
  final _bufferingController = StreamController<bool>.broadcast();
  final _positionController = StreamController<Duration>.broadcast();
  final _durationController = StreamController<Duration>.broadcast();
  final _progressController = StreamController<double>.broadcast();
  final _rxBytesController = StreamController<int>.broadcast();
  final _completedController = StreamController<void>.broadcast();

  StreamSubscription<PlaybackEvent>? _playbackEventSub;
  StreamSubscription<PlayerState>? _playerSub;
  StreamSubscription<Duration?>? _durationSub;
  StreamSubscription<Duration>? _positionSub;

  Future<void> _initAudioSession() async {
    try {
      final session = await AudioSession.instance;
      await session.configure(const AudioSessionConfiguration.music());
    } catch (_) {
      // Ignore on platforms where audio_session is a no-op.
    }
  }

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
  Stream<int> get rxBytesDeltaStream => _rxBytesController.stream;

  @override
  Stream<void> get completedStream => _completedController.stream;

  @override
  Future<ResolvedMediaStream?> playItem(
    YouTubeItem item, {
    required DataSaverPreset preset,
  }) async {
    if (item.isOffline &&
        item.streamUrl != null &&
        !item.streamUrl!.startsWith('http')) {
      final uri = Uri.file(item.streamUrl!);
      await _player.setAudioSource(AudioSource.uri(uri));
      await _player.play();
      return null;
    }

    if (item.isDirectUrl && item.streamUrl != null) {
      final uri = Uri.parse(item.streamUrl!);
      if (!item.isOffline) {
        _rxBytesController.add(256 * 1024);
      }
      await _player.setAudioSource(AudioSource.uri(uri));
      await _player.play();
      return null;
    }

    if (kIsWeb) {
      await _player.pause();
      return ResolvedMediaStream.iframeFallback(item.id);
    }

    try {
      final resolved = await _resolver.resolve(item.id, preset: preset);
      if (resolved.useIframeFallback || resolved.audioUrl == null) {
        AppLogger.info(
          'JustAudio',
          'Using YouTube IFrame playback for videoId=${item.id}',
        );
        await _player.pause();
        return resolved;
      }

      AppLogger.info(
        'JustAudio',
        'Loading direct audio for videoId=${item.id} host=${resolved.audioUrl!.host}',
      );
      await _player.setAudioSource(
        AudioSource.uri(
          resolved.audioUrl!,
          headers: resolved.audioHeaders,
        ),
      );
      if (resolved.audioSizeBytes > 0) {
        _rxBytesController.add(resolved.audioSizeBytes);
      }
      await _player.play();
      return resolved;
    } catch (e, s) {
      AppLogger.error(
        'JustAudio',
        'Failed playing YouTube item videoId=${item.id} title="${item.title}"',
        e,
        s,
      );
      rethrow;
    }
  }

  @override
  Future<void> pause() => _player.pause();

  @override
  Future<void> resume() => _player.play();

  @override
  Future<void> seek(Duration position) => _player.seek(position);

  @override
  Future<void> seekRatio(double ratio) async {
    final duration = _player.duration;
    if (duration == null) return;
    final targetMs = (duration.inMilliseconds * ratio.clamp(0.0, 1.0)).round();
    await _player.seek(Duration(milliseconds: targetMs));
  }

  @override
  Future<List<YouTubeItem>> fetchPlaylistTracks(String playlistId) async {
    try {
      final videos = await _yt.playlists.getVideos(playlistId).take(15).toList();
      return [
        for (final video in videos)
          YouTubeItem(
            id: video.id.value,
            title: video.title,
            channel: video.author,
            thumbnailUrl: video.thumbnails.highResUrl,
            publishedAt: video.uploadDate ?? DateTime.now(),
            durationLabel: video.duration?.toString().split('.').first ?? '',
          ),
      ];
    } catch (e, s) {
      AppLogger.error(
        'YouTubePlaylist',
        'Failed to fetch tracks for playlistId=$playlistId',
        e,
        s,
      );
      rethrow;
    }
  }

  @override
  void dispose() {
    _playbackEventSub?.cancel();
    _playerSub?.cancel();
    _durationSub?.cancel();
    _positionSub?.cancel();
    _playingController.close();
    _bufferingController.close();
    _positionController.close();
    _durationController.close();
    _progressController.close();
    _rxBytesController.close();
    _completedController.close();
    _player.dispose();
    _resolver.dispose();
    _yt.close();
  }
}
