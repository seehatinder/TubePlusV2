import 'package:http/http.dart' as http;
import 'package:tube_plus_v2/models/tubepulse_models.dart';
import 'package:tube_plus_v2/services/offline_file_helper.dart';
import 'package:tube_plus_v2/services/youtube_stream_resolver.dart';
import 'package:tube_plus_v2/utils/app_logger.dart';

class ProgressiveTrackDownload {
  ProgressiveTrackDownload({
    required this.playUri,
    required this.completedItem,
    required this.cancel,
    required this.closeServer,
  });

  final Uri playUri;
  final Future<YouTubeItem> completedItem;
  final Future<void> Function() cancel;
  final Future<void> Function() closeServer;
}

/// Downloads audio streams to app-private offline storage (`offline_audio/`).
class OfflineDownloadService {
  OfflineDownloadService({
    http.Client? httpClient,
    YouTubeStreamResolver? resolver,
  })  : _http = httpClient ?? http.Client(),
        _resolver = resolver ?? YouTubeStreamResolver();

  final http.Client _http;
  final YouTubeStreamResolver _resolver;

  Future<YouTubeItem> downloadTrack(
    YouTubeItem item, {
    required DataSaverPreset preset,
    required String streamProxyBaseUrl,
    required void Function(double progress, double mbDownloaded) onProgress,
  }) async {
    final Uri sourceUri;
    Map<String, String> headers = const {};

    if (item.isDirectUrl && item.streamUrl != null) {
      sourceUri = Uri.parse(item.streamUrl!);
    } else {
      final resolved = await _resolver.resolve(
        item.id,
        preset: preset,
        streamProxyBaseUrl: streamProxyBaseUrl,
      );
      sourceUri = resolved.audioUrl;
      headers = resolved.audioHeaders;
    }

    AppLogger.info(
      'OfflineDownload',
      'Downloading "${item.title}" from $sourceUri',
    );

    final req = http.Request('GET', sourceUri)..headers.addAll(headers);
    final response =
        await _http.send(req).timeout(const Duration(seconds: 45));

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw StateError(
        'Download failed with HTTP ${response.statusCode}.',
      );
    }

    final contentLength = response.contentLength ?? 0;
    final safeId = item.id.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    final fileName = '$safeId.m4a';

    var lastMb = 0.0;
    final savedPath = await saveStreamBytesToFile(
      fileName: fileName,
      byteStream: response.stream,
      contentLength: contentLength,
      onProgress: (ratio, mb) {
        lastMb = mb;
        onProgress(ratio, mb);
      },
    );

    final finalBytes =
        contentLength > 0 ? contentLength : (lastMb * 1024 * 1024).round();

    return item.copyWith(
      isOffline: true,
      isDirectUrl: true,
      streamUrl: savedPath ?? sourceUri.toString(),
      fileSizeBytes: finalBytes,
    );
  }

  /// Starts downloading [item] once to `offline_audio/` and returns as soon as
  /// the initial buffer is ready so playback can run in parallel.
  Future<ProgressiveTrackDownload> startProgressiveDownload(
    YouTubeItem item, {
    required DataSaverPreset preset,
    required String streamProxyBaseUrl,
    required void Function(double progress, double mbDownloaded) onProgress,
  }) async {
    final Uri sourceUri;
    Map<String, String> headers = const {};

    if (item.isDirectUrl && item.streamUrl != null) {
      sourceUri = Uri.parse(item.streamUrl!);
    } else {
      final resolved = await _resolver.resolve(
        item.id,
        preset: preset,
        streamProxyBaseUrl: streamProxyBaseUrl,
      );
      sourceUri = resolved.audioUrl;
      headers = resolved.audioHeaders;
    }

    AppLogger.info(
      'OfflineDownload',
      'Progressive download "${item.title}" from $sourceUri',
    );

    final req = http.Request('GET', sourceUri)..headers.addAll(headers);
    final response =
        await _http.send(req).timeout(const Duration(seconds: 45));

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw StateError(
        'Download failed with HTTP ${response.statusCode}.',
      );
    }

    final contentLength = response.contentLength ?? 0;
    final contentType = response.headers['content-type'] ?? 'audio/mp4';
    final safeId = item.id.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    final fileName = '$safeId.m4a';

    final handle = await startProgressiveStreamToFile(
      fileName: fileName,
      byteStream: response.stream,
      contentLength: contentLength,
      contentType: contentType,
      onProgress: onProgress,
    );

    if (handle == null || handle.localPlayUrl == null) {
      // Web fallback: stream directly without local file caching.
      return ProgressiveTrackDownload(
        playUri: sourceUri,
        completedItem: Future.value(
          item.copyWith(
            isOffline: false,
            isDirectUrl: true,
            streamUrl: sourceUri.toString(),
            fileSizeBytes: contentLength,
          ),
        ),
        cancel: () async {},
        closeServer: () async {},
      );
    }

    return ProgressiveTrackDownload(
      playUri: handle.localPlayUrl!,
      completedItem: handle.completed.then(
        (writtenBytes) => item.copyWith(
          isOffline: true,
          isDirectUrl: true,
          streamUrl: handle.filePath ?? sourceUri.toString(),
          fileSizeBytes: contentLength > 0 ? contentLength : writtenBytes,
        ),
      ),
      cancel: handle.cancel,
      closeServer: handle.closeServer,
    );
  }

  Future<void> deleteLocalFile(String? path) =>
      deleteOfflineFileIfExists(path);

  void dispose() {
    _http.close();
    _resolver.dispose();
  }
}
