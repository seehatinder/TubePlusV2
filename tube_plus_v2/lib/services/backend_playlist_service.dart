import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:tube_plus_v2/models/playlist_download_models.dart';
import 'package:tube_plus_v2/models/tubepulse_models.dart';
import 'package:tube_plus_v2/services/offline_file_helper.dart';
import 'package:tube_plus_v2/utils/app_logger.dart';

/// Resolves YouTube playlist metadata via `GET /playlist` and streams each
/// track's `.m4a` file directly to disk from `GET <stream_path>`.
class BackendPlaylistService {
  BackendPlaylistService({http.Client? httpClient})
      : _http = httpClient ?? http.Client();

  static const Duration requestTimeout = Duration(seconds: 60);

  final http.Client _http;

  String _normalizeBaseUrl(String rawBaseUrl) {
    final trimmed = rawBaseUrl.trim();
    return trimmed.endsWith('/')
        ? trimmed.substring(0, trimmed.length - 1)
        : trimmed;
  }

  Uri buildPlaylistUri({
    required String baseUrl,
    required String playlistUrl,
    required DataSaverPreset preset,
  }) {
    final cleanBase = _normalizeBaseUrl(baseUrl);
    final base = Uri.parse(cleanBase);
    final basePath = base.path.endsWith('/')
        ? base.path.substring(0, base.path.length - 1)
        : base.path;
    return base.replace(
      path: '$basePath/playlist',
      queryParameters: {
        'url': playlistUrl.trim(),
        'preset': preset.name,
      },
    );
  }

  Uri buildTrackStreamUri({
    required String baseUrl,
    required String streamPath,
  }) {
    final cleanBase = _normalizeBaseUrl(baseUrl);
    final cleanPath = streamPath.startsWith('/') ? streamPath : '/$streamPath';
    return Uri.parse('$cleanBase$cleanPath');
  }

  Future<BackendPlaylistResponse> fetchPlaylistMetadata({
    required String baseUrl,
    required String playlistUrl,
    required DataSaverPreset preset,
  }) async {
    final uri = buildPlaylistUri(
      baseUrl: baseUrl,
      playlistUrl: playlistUrl,
      preset: preset,
    );
    AppLogger.info('BackendPlaylist', 'Fetching playlist metadata: $uri');

    final response = await _http.get(uri).timeout(requestTimeout);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw StateError(
        'Backend /playlist returned HTTP ${response.statusCode}.',
      );
    }

    final decoded = jsonDecode(response.body);
    if (decoded is! Map) {
      throw StateError('Invalid JSON returned by /playlist.');
    }
    return BackendPlaylistResponse.fromJson(
      Map<String, dynamic>.from(decoded),
    );
  }

  /// Streams a single track's `.m4a` directly to disk without buffering the
  /// entire file in memory.
  Future<({String? savedPath, int bytesWritten})> streamTrackToDisk({
    required Uri streamUri,
    required String videoId,
    required void Function(double progress, double mbDownloaded) onProgress,
    required bool Function() isCancelled,
  }) async {
    final req = http.Request('GET', streamUri);
    final response = await _http.send(req).timeout(requestTimeout);

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw StateError(
        'Stream download failed with HTTP ${response.statusCode}.',
      );
    }

    final contentLength = response.contentLength ?? 0;
    final safeId = videoId.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    final fileName = '$safeId.m4a';

    var lastMb = 0.0;
    final controller = StreamController<List<int>>();
    late final StreamSubscription<List<int>> sub;
    sub = response.stream.timeout(requestTimeout).listen(
      (chunk) {
        if (isCancelled()) {
          sub.cancel();
          if (!controller.isClosed) {
            controller.addError(StateError('Download cancelled'));
            controller.close();
          }
          return;
        }
        controller.add(chunk);
      },
      onError: (Object e, StackTrace s) {
        if (!controller.isClosed) {
          controller.addError(e, s);
          controller.close();
        }
      },
      onDone: () {
        if (!controller.isClosed) {
          controller.close();
        }
      },
      cancelOnError: true,
    );

    try {
      final savedPath = await saveStreamBytesToFile(
        fileName: fileName,
        byteStream: controller.stream,
        contentLength: contentLength,
        onProgress: (ratio, mb) {
          lastMb = mb;
          onProgress(ratio, mb);
        },
      );

      final finalBytes =
          contentLength > 0 ? contentLength : (lastMb * 1024 * 1024).round();
      return (savedPath: savedPath, bytesWritten: finalBytes);
    } catch (e) {
      await sub.cancel();
      rethrow;
    }
  }

  void dispose() {
    _http.close();
  }
}
