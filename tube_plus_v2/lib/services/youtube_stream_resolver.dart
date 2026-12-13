import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:tube_plus_v2/models/tubepulse_models.dart';
import 'package:tube_plus_v2/utils/app_logger.dart';

class ResolvedMediaStream {
  const ResolvedMediaStream({
    this.audioUrl,
    this.audioHeaders = const {},
    this.audioSizeBytes = 0,
    this.videoUrl,
    this.videoHeaders = const {},
    this.videoHasAudio = false,
    this.useIframeFallback = false,
    this.videoId,
  });

  factory ResolvedMediaStream.iframeFallback(String videoId) =>
      ResolvedMediaStream(
        useIframeFallback: true,
        videoId: videoId,
      );

  final Uri? audioUrl;
  final Map<String, String> audioHeaders;
  final int audioSizeBytes;
  final Uri? videoUrl;
  final Map<String, String> videoHeaders;
  final bool videoHasAudio;
  final bool useIframeFallback;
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

/// Resolves playable YouTube audio, muxed video, and HLS streams via Innertube,
/// probing past byte 262,144 to detect PO-Token blocks and cleanly fall back to
/// the official YouTube IFrame player when YouTube restricts direct URLs.
class YouTubeStreamResolver {
  YouTubeStreamResolver({http.Client? client})
      : _http = client ?? http.Client();

  final http.Client _http;

  static const _playerEndpoint =
      'https://www.youtube.com/youtubei/v1/player?prettyPrint=false';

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
  }) async {
    if (kIsWeb) {
      return ResolvedMediaStream.iframeFallback(videoId);
    }

    final iosData = await _fetchPlayer(_iosClient, videoId);
    final androidData = await _fetchPlayer(_androidClient, videoId);

    // 1. HLS manifest (live streams & full HLS VODs — ExoPlayer plays directly!)
    final iosHls = iosData?['streamingData']?['hlsManifestUrl'] as String?;
    if (iosHls != null && iosHls.isNotEmpty) {
      final hlsUri = Uri.parse(iosHls);
      final headers = {'User-Agent': _iosClient.userAgent};
      if (await _probeHls(hlsUri, headers)) {
        return ResolvedMediaStream(
          audioUrl: hlsUri,
          audioHeaders: headers,
          videoUrl: hlsUri,
          videoHeaders: headers,
          videoHasAudio: true,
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
          videoUrl: hlsUri,
          videoHeaders: headers,
          videoHasAudio: true,
          videoId: videoId,
        );
      }
    }

    // 2. Adaptive audio streams (verify NOT PO-token locked past 256 KB!)
    final audioCandidates = <_FormatEntry>[
      ..._extractFormats(iosData, 'adaptiveFormats', _iosClient.userAgent)
          .where((f) => f.mimeType.startsWith('audio/mp4')),
      ..._extractFormats(
        androidData,
        'adaptiveFormats',
        _androidClient.userAgent,
      ).where((f) => f.mimeType.startsWith('audio/mp4')),
    ];
    audioCandidates.sort((a, b) => a.bitrate.compareTo(b.bitrate));

    _FormatEntry? workingAudio;
    if (audioCandidates.isNotEmpty) {
      final ordered = preset == DataSaverPreset.maxAudioSaver
          ? audioCandidates
          : audioCandidates.reversed.toList();
      for (final candidate in ordered.take(2)) {
        if (await _probeDirectStream(candidate)) {
          workingAudio = candidate;
          break;
        }
      }
    }

    // 3. Muxed MP4 streams (itag 18 360p — works without PO token on many VODs!)
    final muxedCandidates = <_FormatEntry>[
      ..._extractFormats(androidData, 'formats', _androidClient.userAgent),
      ..._extractFormats(iosData, 'formats', _iosClient.userAgent),
    ];
    _FormatEntry? workingMuxed;
    for (final candidate in muxedCandidates) {
      if (await _probeDirectStream(candidate)) {
        workingMuxed = candidate;
        break;
      }
    }

    if (workingAudio != null || workingMuxed != null) {
      final chosenAudio = workingAudio ?? workingMuxed!;
      return ResolvedMediaStream(
        audioUrl: Uri.parse(chosenAudio.url),
        audioHeaders: {'User-Agent': chosenAudio.userAgent},
        audioSizeBytes: chosenAudio.contentLength,
        videoUrl: workingMuxed != null ? Uri.parse(workingMuxed.url) : null,
        videoHeaders: workingMuxed != null
            ? {'User-Agent': workingMuxed.userAgent}
            : const {},
        videoHasAudio: workingMuxed != null,
        videoId: videoId,
      );
    }

    // 4. Direct streams are PO-Token-locked -> use official YouTube IFrame player!
    AppLogger.info(
      'YouTubeStream',
      'Direct streams blocked/unavailable for videoId=$videoId; falling back to YouTube IFrame.',
    );
    return ResolvedMediaStream.iframeFallback(videoId);
  }

  Future<bool> _probeHls(Uri uri, Map<String, String> headers) async {
    try {
      final res = await _http.get(uri, headers: headers);
      final ok = res.statusCode >= 200 &&
          res.statusCode < 300 &&
          res.body.contains('#EXTM3U');
      if (!ok) {
        AppLogger.error(
          'YouTubeStream',
          'HLS probe failed: HTTP ${res.statusCode} (${uri.host})',
        );
      }
      return ok;
    } catch (e, s) {
      AppLogger.error('YouTubeStream', 'HLS probe exception', e, s);
      return false;
    }
  }

  /// Probes past byte 262,144 so PO-token-gated streams (which return 206 for
  /// bytes 0..262143 and 403 thereafter) are detected immediately.
  Future<bool> _probeDirectStream(_FormatEntry entry) async {
    try {
      final probeStart = entry.contentLength > 300000 ? 262144 : 0;
      final probeEnd = probeStart + 1023;
      final req = http.Request('GET', Uri.parse(entry.url))
        ..headers['User-Agent'] = entry.userAgent
        ..headers['Range'] = 'bytes=$probeStart-$probeEnd';
      final res = await _http.send(req);
      await res.stream.drain<void>();
      final ok = res.statusCode == 200 || res.statusCode == 206;
      if (!ok) {
        AppLogger.error(
          'YouTubeStream',
          'Direct stream probe failed (likely PO-token): mime=${entry.mimeType} bytes=$probeStart-$probeEnd -> HTTP ${res.statusCode}',
        );
      }
      return ok;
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
        AppLogger.error(
          'YouTubePlayerAPI',
          'Innertube ${cfg.name} HTTP ${response.statusCode} for videoId=$videoId',
        );
        return null;
      }
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final status = data['playabilityStatus']?['status'];
      final reason = data['playabilityStatus']?['reason'];
      if (status != 'OK') {
        AppLogger.error(
          'YouTubePlayerAPI',
          'Innertube ${cfg.name} playabilityStatus=$status reason=$reason for videoId=$videoId',
        );
      }
      return data;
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
