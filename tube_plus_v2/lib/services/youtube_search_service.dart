import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:tube_plus_v2/models/tubepulse_models.dart';
import 'package:tube_plus_v2/utils/app_logger.dart';

class YouTubeSearchException implements Exception {
  const YouTubeSearchException(this.message);
  final String message;

  @override
  String toString() => message;
}

abstract interface class YouTubeSearchService {
  Future<List<YouTubeItem>> search(
    String query, {
    required DiscoverContentFilter filter,
    required DiscoverSortOrder sortOrder,
  });

  void dispose();
}

/// Keyless YouTube search using Innertube `/youtubei/v1/search` with defensive
/// JSON parsing (immune to live-stream/lockup schema quirks).
class KeylessYouTubeSearchService implements YouTubeSearchService {
  KeylessYouTubeSearchService({http.Client? client})
      : _http = client ?? http.Client();

  final http.Client _http;

  static const _searchEndpoint =
      'https://www.youtube.com/youtubei/v1/search?prettyPrint=false';

  @override
  Future<List<YouTubeItem>> search(
    String query, {
    required DiscoverContentFilter filter,
    required DiscoverSortOrder sortOrder,
  }) async {
    try {
      final params = switch (filter) {
        DiscoverContentFilter.all => null,
        DiscoverContentFilter.videos => 'EgIQAQ%3D%3D',
        DiscoverContentFilter.playlists => 'EgIQAw%3D%3D',
      };

      final body = <String, dynamic>{
        'context': {
          'client': {
            'clientName': 'WEB',
            'clientVersion': '2.20250312.04.00',
            'hl': 'en',
            'gl': 'US',
          },
        },
        'query': query,
        if (params != null) 'params': Uri.decodeComponent(params),
      };

      final response = await _http.post(
        Uri.parse(_searchEndpoint),
        headers: const {'Content-Type': 'application/json'},
        body: jsonEncode(body),
      );

      if (response.statusCode < 200 || response.statusCode >= 300) {
        AppLogger.error(
          'YouTubeSearch',
          'HTTP ${response.statusCode} for query="$query"',
        );
        throw YouTubeSearchException(
          'YouTube search returned HTTP ${response.statusCode}.',
        );
      }

      final json = jsonDecode(response.body) as Map<String, dynamic>;
      final sections = (json['contents']?['twoColumnSearchResultsRenderer']
                  ?['primaryContents']?['sectionListRenderer']?['contents']
              as List<dynamic>?) ??
          const [];

      final items = <YouTubeItem>[];
      for (final section in sections) {
        if (section is! Map) continue;
        final contents =
            (section['itemSectionRenderer']?['contents'] as List<dynamic>?) ??
                const [];
        for (final entry in contents) {
          if (entry is! Map) continue;

          if (entry['videoRenderer'] is Map &&
              filter != DiscoverContentFilter.playlists) {
            final parsed = _parseVideoRenderer(
              Map<String, dynamic>.from(entry['videoRenderer'] as Map),
            );
            if (parsed != null) items.add(parsed);
          } else if (entry['playlistRenderer'] is Map &&
              filter != DiscoverContentFilter.videos) {
            final parsed = _parsePlaylistRenderer(
              Map<String, dynamic>.from(entry['playlistRenderer'] as Map),
            );
            if (parsed != null) items.add(parsed);
          } else if (entry['lockupViewModel'] is Map &&
              filter != DiscoverContentFilter.videos) {
            final parsed = _parseLockupPlaylist(
              Map<String, dynamic>.from(entry['lockupViewModel'] as Map),
            );
            if (parsed != null) items.add(parsed);
          }
        }
      }

      if (sortOrder == DiscoverSortOrder.views) {
        items.sort((a, b) => b.viewCount.compareTo(a.viewCount));
      }

      return items;
    } catch (e, s) {
      AppLogger.error('YouTubeSearch', 'Search failed for query="$query"', e, s);
      if (e is YouTubeSearchException) rethrow;
      if (kIsWeb) {
        throw const YouTubeSearchException(
          'Browser CORS blocks direct keyless YouTube search on Web. '
          'Use Android/iOS for keyless search, or paste a link via Play URL.',
        );
      }
      throw YouTubeSearchException(
        'Could not search YouTube right now ($e).',
      );
    }
  }

  YouTubeItem? _parseVideoRenderer(Map<String, dynamic> v) {
    final id = v['videoId'] as String?;
    if (id == null || id.isEmpty) return null;

    final title = _extractText(v['title']);
    if (title.isEmpty) return null;

    final channel = _extractText(v['ownerText']).isNotEmpty
        ? _extractText(v['ownerText'])
        : _extractText(v['longBylineText']);
    final duration = _extractText(v['lengthText']);
    final published = _extractText(v['publishedTimeText']);
    final viewText = _extractText(v['viewCountText']);
    final digits = viewText.replaceAll(RegExp(r'[^0-9]'), '');
    final views = int.tryParse(digits) ?? 0;

    final thumbnails = (v['thumbnail']?['thumbnails'] as List<dynamic>?) ?? [];
    final thumbUrl = thumbnails.isNotEmpty
        ? ((thumbnails.last as Map)['url'] as String? ?? '')
        : 'https://i.ytimg.com/vi/$id/hqdefault.jpg';

    final isLive = duration.isEmpty && viewText.toLowerCase().contains('watching');

    return YouTubeItem(
      id: id,
      title: title,
      channel: channel.isEmpty ? 'YouTube' : channel,
      thumbnailUrl: thumbUrl,
      publishedAt: DateTime.now(),
      publishedLabel: published.isNotEmpty
          ? published
          : (isLive ? 'LIVE' : duration),
      viewCount: views,
      isPlaylist: false,
      durationLabel: isLive ? 'LIVE' : duration,
    );
  }

  YouTubeItem? _parsePlaylistRenderer(Map<String, dynamic> p) {
    final id = p['playlistId'] as String?;
    if (id == null || id.isEmpty || id.startsWith('RD')) return null;

    final title = _extractText(p['title']);
    if (title.isEmpty) return null;

    final count = _extractText(p['videoCountText']);
    final thumbnails = (p['thumbnails'] as List<dynamic>?) ?? [];
    var thumbUrl = '';
    if (thumbnails.isNotEmpty && thumbnails.first is Map) {
      final inner =
          ((thumbnails.first as Map)['thumbnails'] as List<dynamic>?) ?? [];
      if (inner.isNotEmpty && inner.last is Map) {
        thumbUrl = (inner.last as Map)['url'] as String? ?? '';
      }
    }

    return YouTubeItem(
      id: id,
      title: title,
      channel: _extractText(p['shortBylineText']).isNotEmpty
          ? _extractText(p['shortBylineText'])
          : 'YouTube Playlist',
      thumbnailUrl: thumbUrl,
      publishedAt: DateTime.now(),
      publishedLabel: count.isNotEmpty ? count : 'Playlist',
      isPlaylist: true,
      durationLabel: count,
    );
  }

  YouTubeItem? _parseLockupPlaylist(Map<String, dynamic> l) {
    final id = l['contentId'] as String?;
    // Skip dynamic auto-generated YouTube Mixes (RD...) which aren't browsable playlists.
    if (id == null || id.isEmpty || id.startsWith('RD')) return null;
    final contentType = l['contentType'] as String? ?? '';
    if (contentType.isNotEmpty && !contentType.contains('PLAYLIST')) {
      return null;
    }

    final title =
        l['metadata']?['lockupMetadataViewModel']?['title']?['content']
            as String? ??
        '';
    if (title.isEmpty) return null;

    final sources = (l['contentImage']?['collectionThumbnailViewModel']
            ?['primaryThumbnail']?['thumbnailViewModel']?['image']?['sources']
        as List<dynamic>?) ??
        const [];
    final thumbUrl = sources.isNotEmpty && sources.last is Map
        ? ((sources.last as Map)['url'] as String? ?? '')
        : '';

    return YouTubeItem(
      id: id,
      title: title,
      channel: 'YouTube Playlist',
      thumbnailUrl: thumbUrl,
      publishedAt: DateTime.now(),
      publishedLabel: 'Playlist',
      isPlaylist: true,
    );
  }

  String _extractText(dynamic node) {
    if (node == null) return '';
    if (node is String) return node;
    if (node is Map) {
      if (node['simpleText'] is String) return node['simpleText'] as String;
      if (node['content'] is String) return node['content'] as String;
      if (node['runs'] is List) {
        return (node['runs'] as List)
            .whereType<Map>()
            .map((r) => r['text']?.toString() ?? '')
            .join();
      }
    }
    return '';
  }

  @override
  void dispose() {
    _http.close();
  }
}
