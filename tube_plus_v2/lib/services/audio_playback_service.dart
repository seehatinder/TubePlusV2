import 'dart:async';
import 'dart:convert';

import 'package:audio_session/audio_session.dart';
import 'package:http/http.dart' as http;
import 'package:just_audio/just_audio.dart';
import 'package:tube_plus_v2/models/tubepulse_models.dart';
import 'package:tube_plus_v2/services/background_audio_handler.dart';
import 'package:tube_plus_v2/services/online_stream_relay.dart';
import 'package:tube_plus_v2/services/youtube_stream_resolver.dart';
import 'package:tube_plus_v2/utils/app_logger.dart';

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
    String streamProxyBaseUrl = '',
    Uri? overrideStreamUri,
  });
  Future<void> stop();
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
    this.audioHandler,
    YouTubeStreamResolver? resolver,
    http.Client? httpClient,
    this.isOnlineOnlyMode,
  })  : _player = player ?? AudioPlayer(),
        _resolver = resolver ?? YouTubeStreamResolver(),
        _http = httpClient ?? http.Client() {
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
  final TubePulseAudioHandler? audioHandler;
  final YouTubeStreamResolver _resolver;
  final http.Client _http;
  final bool Function()? isOnlineOnlyMode;
  OnlineStreamRelayHandle? _activeRelay;

  Future<void> _closeRelay() async {
    final relay = _activeRelay;
    _activeRelay = null;
    if (relay != null) {
      await relay.close();
    }
  }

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
    String streamProxyBaseUrl = '',
    Uri? overrideStreamUri,
  }) async {
    if (isOnlineOnlyMode?.call() == true &&
        streamProxyBaseUrl.trim().isNotEmpty) {
      throw StateError(
        'Custom/external streaming servers are blocked in Online Only mode.',
      );
    }
    await _closeRelay();
    audioHandler?.setCurrentTrack(item);

    if (overrideStreamUri != null) {
      AppLogger.info(
        'JustAudio',
        'Playing parallel progressive local stream: $overrideStreamUri',
      );
      await _player.setAudioSource(AudioSource.uri(overrideStreamUri));
      await _player.play();
      return null;
    }

    if (item.isOffline &&
        item.streamUrl != null &&
        !item.streamUrl!.startsWith('http')) {
      final rawUrl = item.streamUrl!;
      final uri = rawUrl.startsWith('content://')
          ? Uri.parse(rawUrl)
          : Uri.file(rawUrl);
      await _player.setAudioSource(AudioSource.uri(uri));
      await _player.play();
      return null;
    }

    if (item.isDirectUrl && item.streamUrl != null) {
      final uri = Uri.parse(item.streamUrl!);
      if (!item.isOffline) {
        _rxBytesController.add(256 * 1024);
      }
      AppLogger.info('JustAudio', 'Full stream URL: $uri');
      await _player.setAudioSource(AudioSource.uri(uri));
      await _player.play();
      return null;
    }

    try {
      final resolved = await _resolver.resolve(
        item.id,
        preset: preset,
        streamProxyBaseUrl: streamProxyBaseUrl,
      );

      AppLogger.info('JustAudio', 'Full stream URL: ${resolved.audioUrl}');

      if (streamProxyBaseUrl.trim().isNotEmpty) {
        await _warmBackendStream(resolved.audioUrl);
        await _player.setAudioSource(
          AudioSource.uri(
            resolved.audioUrl,
            headers: resolved.audioHeaders,
          ),
        );
      } else if (!resolved.audioUrl.path.endsWith('.m3u8')) {
        final relay = await startOnlineStreamRelay(
          sourceUri: resolved.audioUrl,
          headers: resolved.audioHeaders,
          totalBytes: resolved.audioSizeBytes,
        );
        if (relay != null) {
          _activeRelay = relay;
          await _player.setAudioSource(AudioSource.uri(relay.playUri));
        } else {
          await _player.setAudioSource(
            AudioSource.uri(
              resolved.audioUrl,
              headers: resolved.audioHeaders,
            ),
          );
        }
      } else {
        await _player.setAudioSource(
          AudioSource.uri(
            resolved.audioUrl,
            headers: resolved.audioHeaders,
          ),
        );
      }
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

  /// Wakes the backend (e.g. Render cold start) and pre-warms its yt-dlp cache
  /// with a 45s timeout so ExoPlayer's 8s HTTP read timeout doesn't expire.
  Future<void> _warmBackendStream(Uri streamUri) async {
    final healthUri = streamUri.replace(path: '/health', queryParameters: {});
    try {
      final health =
          await _http.get(healthUri).timeout(const Duration(seconds: 20));
      if (health.statusCode < 200 || health.statusCode >= 300) {
        throw StateError(
          'Server ${streamUri.host} health check returned HTTP ${health.statusCode}.',
        );
      }
    } catch (e, s) {
      AppLogger.error(
        'JustAudio',
        'Backend unreachable at ${healthUri.origin}',
        e,
        s,
      );
      throw StateError(
        'Server ${streamUri.host} is unreachable or timed out. Try switching servers at the top.',
      );
    }

    try {
      final req = http.Request('GET', streamUri)
        ..headers['Range'] = 'bytes=0-1';
      final res = await _http.send(req).timeout(const Duration(seconds: 45));
      await res.stream.drain<void>().timeout(const Duration(seconds: 10));
      AppLogger.info(
        'JustAudio',
        'Pre-warmed backend stream (${res.statusCode}) for ${streamUri.host}',
      );
      if (res.statusCode >= 400) {
        throw StateError(
          'Backend ${streamUri.host} returned HTTP ${res.statusCode} for stream.',
        );
      }
    } catch (e, s) {
      AppLogger.error(
        'JustAudio',
        'Backend stream pre-warm failed for ${streamUri.host}',
        e,
        s,
      );
      rethrow;
    }
  }

  @override
  Future<void> stop() async {
    await _closeRelay();
    await _player.stop();
    await _player.seek(Duration.zero);
    _positionController.add(Duration.zero);
    _durationController.add(Duration.zero);
    _progressController.add(0.0);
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
      final browseId =
          playlistId.startsWith('VL') ? playlistId : 'VL$playlistId';
      final response = await _http.post(
        Uri.parse(
          'https://www.youtube.com/youtubei/v1/browse?prettyPrint=false',
        ),
        headers: const {'Content-Type': 'application/json'},
        body: jsonEncode({
          'context': {
            'client': {
              'clientName': 'WEB',
              'clientVersion': '2.20250312.04.00',
              'hl': 'en',
              'gl': 'US',
            },
          },
          'browseId': browseId,
        }),
      );
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw StateError('Playlist browse returned HTTP ${response.statusCode}');
      }

      final json = jsonDecode(response.body);
      final items = <YouTubeItem>[];
      final seenIds = <String>{};
      _collectPlaylistVideos(json, items, seenIds);

      if (items.isEmpty) {
        final nextResponse = await _http.post(
          Uri.parse(
            'https://www.youtube.com/youtubei/v1/next?prettyPrint=false',
          ),
          headers: const {'Content-Type': 'application/json'},
          body: jsonEncode({
            'context': {
              'client': {
                'clientName': 'WEB',
                'clientVersion': '2.20250312.04.00',
                'hl': 'en',
                'gl': 'US',
              },
            },
            'playlistId': playlistId,
          }),
        );
        if (nextResponse.statusCode >= 200 && nextResponse.statusCode < 300) {
          final nextJson = jsonDecode(nextResponse.body);
          _collectPlaylistVideos(nextJson, items, seenIds);
        }
      }

      return items.take(25).toList();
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

  void _collectPlaylistVideos(
    dynamic node,
    List<YouTubeItem> out,
    Set<String> seenIds,
  ) {
    if (out.length >= 25) return;
    if (node is Map) {
      final renderer = node['playlistVideoRenderer'] ??
          node['playlistPanelVideoRenderer'] ??
          node['gridVideoRenderer'];
      if (renderer is Map) {
        final id = renderer['videoId'] as String?;
        final titleMap = renderer['title'] as Map?;
        final titleRuns = titleMap?['runs'] as List<dynamic>?;
        final title = titleRuns
                ?.whereType<Map>()
                .map((r) => r['text']?.toString() ?? '')
                .join() ??
            titleMap?['simpleText'] as String? ??
            '';
        final channelMap = (renderer['shortBylineText'] ??
            renderer['longBylineText']) as Map?;
        final channelRuns = channelMap?['runs'] as List<dynamic>?;
        final channel = channelRuns
                ?.whereType<Map>()
                .map((r) => r['text']?.toString() ?? '')
                .join() ??
            channelMap?['simpleText'] as String? ??
            'YouTube';
        final dur = renderer['lengthText']?['simpleText'] as String? ?? '';
        if (id != null &&
            id.isNotEmpty &&
            title.isNotEmpty &&
            seenIds.add(id)) {
          out.add(
            YouTubeItem(
              id: id,
              title: title,
              channel: channel,
              thumbnailUrl: 'https://i.ytimg.com/vi/$id/hqdefault.jpg',
              publishedAt: DateTime.now(),
              durationLabel: dur,
            ),
          );
        }
        return;
      }
      for (final value in node.values) {
        _collectPlaylistVideos(value, out, seenIds);
      }
    } else if (node is List) {
      for (final entry in node) {
        _collectPlaylistVideos(entry, out, seenIds);
      }
    }
  }

  @override
  void dispose() {
    unawaited(_closeRelay());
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
    _http.close();
  }
}
