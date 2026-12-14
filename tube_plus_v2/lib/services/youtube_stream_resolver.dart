import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:tube_plus_v2/models/tubepulse_models.dart';
import 'package:tube_plus_v2/utils/app_logger.dart';

class ResolvedMediaStream {
  const ResolvedMediaStream({
    required this.audioUrl,
    this.audioHeaders = const {},
    this.audioSizeBytes = 0,
    this.videoId,
  });

  final Uri audioUrl;
  final Map<String, String> audioHeaders;
  final int audioSizeBytes;
  final String? videoId;
}

class _InnertubeClientConfig {
  const _InnertubeClientConfig({
    required this.name,
    required this.userAgent,
    required this.clientPayload,
  });

  final String name;
  final String userAgent;
  final Map<String, dynamic> clientPayload;
}

/// Resolves playable YouTube audio streams via:
/// 1. Configured Audio Stream Backend URL (takes YouTube URL & streams audio)
/// 2. Direct non-PO-token HLS / Innertube audio streams
class YouTubeStreamResolver {
  YouTubeStreamResolver({http.Client? client})
      : _http = client ?? http.Client();

  final http.Client _http;

  static const _playerEndpoint =
      'https://www.youtube.com/youtubei/v1/player?prettyPrint=false';

  static const _androidVrClient = _InnertubeClientConfig(
    name: 'ANDROID_VR',
    userAgent:
        'com.google.android.apps.youtube.vr.oculus/1.60.19 (Linux; U; Android 12L; eureka-user Build/SQ3A.220605.009.A1) gzip',
    clientPayload: {
      'clientName': 'ANDROID_VR',
      'clientVersion': '1.60.19',
      'deviceMake': 'Oculus',
      'deviceModel': 'Quest 3',
      'androidSdkVersion': 32,
      'osName': 'Android',
      'osVersion': '12L',
      'hl': 'en',
      'gl': 'US',
    },
  );

  static const _iosClient = _InnertubeClientConfig(
    name: 'IOS',
    userAgent:
        'com.google.ios.youtube/20.10.4 (iPhone16,2; U; CPU iOS 18_3_2 like Mac OS X;)',
    clientPayload: {
      'clientName': 'IOS',
      'clientVersion': '20.10.4',
      'deviceMake': 'Apple',
      'deviceModel': 'iPhone16,2',
      'osName': 'iPhone',
      'osVersion': '18.3.2.22D82',
      'hl': 'en',
      'gl': 'US',
    },
  );

  static const _androidClient = _InnertubeClientConfig(
    name: 'ANDROID',
    userAgent: 'com.google.android.youtube/20.10.38 (Linux; U; Android 11) gzip',
    clientPayload: {
      'clientName': 'ANDROID',
      'clientVersion': '20.10.38',
      'osName': 'Android',
      'osVersion': '11',
      'hl': 'en',
      'gl': 'US',
    },
  );

  Future<ResolvedMediaStream> resolve(
    String videoId, {
    required DataSaverPreset preset,
    String streamProxyBaseUrl = '',
  }) async {
    final proxyBase = streamProxyBaseUrl.trim();
    if (proxyBase.isNotEmpty) {
      final watchUrl = 'https://www.youtube.com/watch?v=$videoId';
      final baseUri = Uri.parse(proxyBase);
      final normalizedPath = (baseUri.path.isEmpty || baseUri.path == '/')
          ? '/stream'
          : baseUri.path;
      final proxyUri = baseUri.replace(
        path: normalizedPath,
        queryParameters: {
          ...baseUri.queryParameters,
          'url': watchUrl,
          'preset': preset.name,
        },
      );
      AppLogger.info(
        'YouTubeStream',
        'Using Audio Stream Backend for videoId=$videoId -> $proxyUri',
      );
      return ResolvedMediaStream(
        audioUrl: proxyUri,
        videoId: videoId,
      );
    }

    if (kIsWeb) {
      throw StateError(
        'Configure an Audio Stream Backend URL in Usage to stream YouTube audio on Web.',
      );
    }

    final vrData = await _fetchPlayer(_androidVrClient, videoId);
    final iosData = await _fetchPlayer(_iosClient, videoId);
    final androidData = await _fetchPlayer(_androidClient, videoId);

    // 1. Direct non-PO-token audio/mp4 streams (prefer ANDROID_VR -> IOS -> ANDROID)
    final audioCandidates = <_FormatEntry>[
      ..._extractFormats(
        vrData,
        'adaptiveFormats',
        _androidVrClient.userAgent,
      ).where((f) => f.mimeType.startsWith('audio/mp4')),
      ..._extractFormats(iosData, 'adaptiveFormats', _iosClient.userAgent)
          .where((f) => f.mimeType.startsWith('audio/mp4')),
      ..._extractFormats(
        androidData,
        'adaptiveFormats',
        _androidClient.userAgent,
      ).where((f) => f.mimeType.startsWith('audio/mp4')),
    ];
    audioCandidates.sort((a, b) => a.bitrate.compareTo(b.bitrate));

    if (audioCandidates.isNotEmpty) {
      final ordered = preset == DataSaverPreset.maxAudioSaver
          ? audioCandidates
          : audioCandidates.reversed.toList();
      for (final candidate in ordered.take(4)) {
        if (await _probeDirectStream(candidate)) {
          return ResolvedMediaStream(
            audioUrl: Uri.parse(candidate.url),
            audioHeaders: {'User-Agent': candidate.userAgent},
            audioSizeBytes: candidate.contentLength,
            videoId: videoId,
          );
        }
      }
    }

    // 2. HLS manifest (live streams & HLS VODs)
    final iosHls = iosData?['streamingData']?['hlsManifestUrl'] as String?;
    if (iosHls != null && iosHls.isNotEmpty) {
      final hlsUri = Uri.parse(iosHls);
      final headers = {'User-Agent': _iosClient.userAgent};
      if (await _probeHls(hlsUri, headers)) {
        return ResolvedMediaStream(
          audioUrl: hlsUri,
          audioHeaders: headers,
          videoId: videoId,
        );
      }
    }

    final androidHls =
        androidData?['streamingData']?['hlsManifestUrl'] as String?;
    if (androidHls != null && androidHls.isNotEmpty) {
      final hlsUri = Uri.parse(androidHls);
      final headers = {'User-Agent': _androidClient.userAgent};
      if (await _probeHls(hlsUri, headers)) {
        return ResolvedMediaStream(
          audioUrl: hlsUri,
          audioHeaders: headers,
          videoId: videoId,
        );
      }
    }

    // 3. Muxed MP4 fallback (itag 18)
    final muxedCandidates = <_FormatEntry>[
      ..._extractFormats(vrData, 'formats', _androidVrClient.userAgent),
      ..._extractFormats(androidData, 'formats', _androidClient.userAgent),
      ..._extractFormats(iosData, 'formats', _iosClient.userAgent),
    ];
    for (final candidate in muxedCandidates) {
      if (await _probeDirectStream(candidate)) {
        return ResolvedMediaStream(
          audioUrl: Uri.parse(candidate.url),
          audioHeaders: {'User-Agent': candidate.userAgent},
          audioSizeBytes: candidate.contentLength,
          videoId: videoId,
        );
      }
    }

    throw StateError(
      'Direct YouTube audio stream is restricted (HTTP 403) for this track. '
      'Turn off Online Only to stream via your server.',
    );
  }

  Future<bool> _probeHls(
    Uri uri,
    Map<String, String> headers, {
    int depth = 0,
  }) async {
    try {
      final res = await _http.get(uri, headers: headers);
      if (res.statusCode < 200 ||
          res.statusCode >= 300 ||
          !res.body.contains('#EXTM3U')) {
        return false;
      }
      final firstUrlLine = res.body
          .split('\n')
          .map((l) => l.trim())
          .where((l) => l.isNotEmpty && !l.startsWith('#'))
          .firstOrNull;
      if (firstUrlLine == null) return true;
      final subUri = uri.resolve(firstUrlLine);
      if (depth == 0 && subUri.path.endsWith('.m3u8')) {
        return await _probeHls(subUri, headers, depth: 1);
      }
      final req = http.Request('GET', subUri)..headers.addAll(headers);
      final subRes = await _http.send(req);
      await subRes.stream.drain<void>();
      return subRes.statusCode >= 200 && subRes.statusCode < 300;
    } catch (e, s) {
      AppLogger.error('YouTubeStream', 'HLS probe exception', e, s);
      return false;
    }
  }

  Future<bool> _probeDirectStream(_FormatEntry entry) async {
    try {
      final headers = {'User-Agent': entry.userAgent};
      final req1 = http.Request('GET', Uri.parse(entry.url))
        ..headers.addAll(headers)
        ..headers['Range'] = 'bytes=0-1023';
      final res1 = await _http.send(req1);
      await res1.stream.drain<void>();
      if (res1.statusCode != 200 && res1.statusCode != 206) {
        return false;
      }
      if (entry.contentLength > 100000) {
        final req2 = http.Request('GET', Uri.parse(entry.url))
          ..headers.addAll(headers)
          ..headers['Range'] = 'bytes=65536-66559';
        final res2 = await _http.send(req2);
        await res2.stream.drain<void>();
        return res2.statusCode == 200 || res2.statusCode == 206;
      }
      return true;
    } catch (e, s) {
      AppLogger.error('YouTubeStream', 'Direct stream probe exception', e, s);
      return false;
    }
  }

  Future<Map<String, dynamic>?> _fetchPlayer(
    _InnertubeClientConfig cfg,
    String videoId,
  ) async {
    try {
      final response = await _http.post(
        Uri.parse(_playerEndpoint),
        headers: {
          'Content-Type': 'application/json',
          'User-Agent': cfg.userAgent,
        },
        body: jsonEncode({
          'videoId': videoId,
          'context': {'client': cfg.clientPayload},
          'contentCheckOk': true,
          'racyCheckOk': true,
        }),
      );
      if (response.statusCode < 200 || response.statusCode >= 300) {
        return null;
      }
      return jsonDecode(response.body) as Map<String, dynamic>;
    } catch (e, s) {
      AppLogger.error(
        'YouTubePlayerAPI',
        'Innertube ${cfg.name} fetch error for videoId=$videoId',
        e,
        s,
      );
      return null;
    }
  }

  List<_FormatEntry> _extractFormats(
    Map<String, dynamic>? data,
    String key,
    String userAgent,
  ) {
    final list = (data?['streamingData']?[key] as List<dynamic>?) ?? const [];
    final out = <_FormatEntry>[];
    for (final raw in list) {
      if (raw is! Map) continue;
      final url = raw['url'] as String?;
      if (url == null || url.isEmpty) continue;
      final mime = raw['mimeType'] as String? ?? '';
      final bitrate = (raw['bitrate'] as num?)?.toInt() ?? 0;
      final contentLength =
          int.tryParse(raw['contentLength']?.toString() ?? '') ?? 0;
      out.add(
        _FormatEntry(
          url: url,
          mimeType: mime,
          bitrate: bitrate,
          contentLength: contentLength,
          userAgent: userAgent,
        ),
      );
    }
    return out;
  }

  void dispose() {
    _http.close();
  }
}

class _FormatEntry {
  const _FormatEntry({
    required this.url,
    required this.mimeType,
    required this.bitrate,
    required this.contentLength,
    required this.userAgent,
  });

  final String url;
  final String mimeType;
  final int bitrate;
  final int contentLength;
  final String userAgent;
}
