import 'package:http/http.dart' as http;
import 'package:tube_plus_v2/models/tubepulse_models.dart';
import 'package:tube_plus_v2/utils/app_logger.dart';
import 'package:xml/xml.dart';

class ResolvedUrlResult {
  const ResolvedUrlResult({
    required this.items,
    required this.shouldAutoSaveOffline,
  });

  final List<YouTubeItem> items;
  final bool shouldAutoSaveOffline;
}

/// Parses YouTube links, direct audio URLs, RSS/Atom feeds, and M3U/M3U8 playlists.
class UrlFeedResolver {
  UrlFeedResolver({http.Client? httpClient})
      : _httpClient = httpClient ?? http.Client();

  final http.Client _httpClient;

  static const _audioExtensions = [
    '.mp3',
    '.m4a',
    '.ogg',
    '.wav',
    '.aac',
    '.flac',
    '.opus',
  ];

  Future<ResolvedUrlResult> resolve(String rawUrl) async {
    final trimmed = rawUrl.trim();
    final uri = Uri.tryParse(trimmed);
    final lower = trimmed.toLowerCase();

    final isYouTube =
        lower.contains('youtube.com') || lower.contains('youtu.be');
    if (isYouTube) {
      final listId = uri?.queryParameters['list'];
      if (listId != null && listId.isNotEmpty && !uri!.queryParameters.containsKey('v')) {
        return ResolvedUrlResult(
          shouldAutoSaveOffline: false,
          items: [
            YouTubeItem(
              id: listId,
              title: 'YouTube Playlist',
              channel: 'YouTube',
              thumbnailUrl: '',
              publishedAt: DateTime.now(),
              isPlaylist: true,
              streamUrl: trimmed,
            ),
          ],
        );
      }

      final videoId = uri?.queryParameters['v'] ??
          (uri != null && uri.pathSegments.isNotEmpty
              ? uri.pathSegments.last
              : trimmed);
      return ResolvedUrlResult(
        shouldAutoSaveOffline: false,
        items: [
          YouTubeItem(
            id: videoId,
            title: 'YouTube Stream ($videoId)',
            channel: 'YouTube',
            thumbnailUrl: 'https://i.ytimg.com/vi/$videoId/hqdefault.jpg',
            publishedAt: DateTime.now(),
            streamUrl: trimmed,
          ),
        ],
      );
    }

    if (_audioExtensions.any(lower.endsWith)) {
      final title = (uri != null && uri.pathSegments.isNotEmpty)
          ? uri.pathSegments.last
          : trimmed;
      return ResolvedUrlResult(
        shouldAutoSaveOffline: true,
        items: [
          YouTubeItem(
            id: 'url-${DateTime.now().millisecondsSinceEpoch}',
            title: title,
            channel: uri?.host ?? 'Direct Audio',
            thumbnailUrl: '',
            publishedAt: DateTime.now(),
            isOffline: true,
            isDirectUrl: true,
            streamUrl: trimmed,
            fileSizeBytes: 3 * 1024 * 1024,
          ),
        ],
      );
    }

    if (lower.endsWith('.m3u') || lower.endsWith('.m3u8')) {
      final tracks = await _parseM3u(trimmed, uri);
      return ResolvedUrlResult(
        shouldAutoSaveOffline: true,
        items: tracks,
      );
    }

    if (lower.contains('rss') || lower.contains('feed') || lower.endsWith('.xml')) {
      final tracks = await _parseRssFeed(trimmed, uri);
      return ResolvedUrlResult(
        shouldAutoSaveOffline: true,
        items: tracks,
      );
    }

    // Fallback direct URL
    final label = (uri != null && uri.pathSegments.isNotEmpty)
        ? uri.pathSegments.last
        : trimmed;
    return ResolvedUrlResult(
      shouldAutoSaveOffline: true,
      items: [
        YouTubeItem(
          id: 'url-${DateTime.now().millisecondsSinceEpoch}',
          title: label.isEmpty ? trimmed : label,
          channel: uri?.host ?? 'Direct Stream',
          thumbnailUrl: '',
          publishedAt: DateTime.now(),
          isOffline: true,
          isDirectUrl: true,
          streamUrl: trimmed,
          fileSizeBytes: 2 * 1024 * 1024,
        ),
      ],
    );
  }

  Future<List<YouTubeItem>> _parseM3u(String url, Uri? baseUri) async {
    try {
      final response = await _httpClient.get(Uri.parse(url));
      if (response.statusCode >= 200 && response.statusCode < 300) {
        final lines = response.body
            .split(RegExp(r'\r?\n'))
            .map((l) => l.trim())
            .where((l) => l.isNotEmpty)
            .toList();

        final items = <YouTubeItem>[];
        String? pendingTitle;
        for (final line in lines) {
          if (line.startsWith('#EXTINF:')) {
            final comma = line.indexOf(',');
            if (comma != -1 && comma + 1 < line.length) {
              pendingTitle = line.substring(comma + 1).trim();
            }
          } else if (!line.startsWith('#')) {
            final trackUri = Uri.tryParse(line);
            final title = pendingTitle ??
                (trackUri?.pathSegments.isNotEmpty == true
                    ? trackUri!.pathSegments.last
                    : line);
            items.add(
              YouTubeItem(
                id: 'm3u-${items.length}-${DateTime.now().millisecondsSinceEpoch}',
                title: title,
                channel: baseUri?.host ?? 'M3U Stream',
                thumbnailUrl: '',
                publishedAt: DateTime.now(),
                isOffline: true,
                isDirectUrl: true,
                streamUrl: line,
                fileSizeBytes: 2 * 1024 * 1024,
              ),
            );
            pendingTitle = null;
          }
        }
        if (items.isNotEmpty) return items;
      }
    } catch (e, s) {
      AppLogger.error('UrlFeedResolver', 'Failed to parse M3U ($url)', e, s);
      // Fallback below when offline or blocked by CORS.
    }

    return [
      YouTubeItem(
        id: 'm3u-${DateTime.now().millisecondsSinceEpoch}',
        title: baseUri?.pathSegments.lastOrNull ?? 'M3U Playlist',
        channel: baseUri?.host ?? 'M3U Stream',
        thumbnailUrl: '',
        publishedAt: DateTime.now(),
        isPlaylist: true,
        isOffline: true,
        isDirectUrl: true,
        streamUrl: url,
        fileSizeBytes: 2 * 1024 * 1024,
      ),
    ];
  }

  Future<List<YouTubeItem>> _parseRssFeed(String url, Uri? baseUri) async {
    try {
      final response = await _httpClient.get(Uri.parse(url));
      if (response.statusCode >= 200 && response.statusCode < 300) {
        final doc = XmlDocument.parse(response.body);
        final channelTitle = doc
                .findAllElements('channel')
                .firstOrNull
                ?.getElement('title')
                ?.innerText
                .trim() ??
            (baseUri?.host ?? 'Podcast Feed');

        final items = <YouTubeItem>[];
        for (final entry in doc.findAllElements('item').take(15)) {
          final title =
              entry.getElement('title')?.innerText.trim() ?? 'Podcast Episode';
          final enclosure = entry.getElement('enclosure');
          final audioUrl = enclosure?.getAttribute('url');
          if (audioUrl != null && audioUrl.isNotEmpty) {
            final length =
                int.tryParse(enclosure?.getAttribute('length') ?? '') ??
                    4 * 1024 * 1024;
            items.add(
              YouTubeItem(
                id: 'rss-${items.length}-${DateTime.now().millisecondsSinceEpoch}',
                title: title,
                channel: channelTitle,
                thumbnailUrl: '',
                publishedAt: DateTime.now(),
                isOffline: true,
                isDirectUrl: true,
                streamUrl: audioUrl,
                fileSizeBytes: length,
              ),
            );
          }
        }
        if (items.isNotEmpty) return items;
      }
    } catch (e, s) {
      AppLogger.error('UrlFeedResolver', 'Failed to parse RSS feed ($url)', e, s);
      // Fallback below when offline or blocked by CORS.
    }

    return [
      YouTubeItem(
        id: 'rss-${DateTime.now().millisecondsSinceEpoch}',
        title: baseUri?.pathSegments.lastOrNull ?? 'Podcast RSS Feed',
        channel: baseUri?.host ?? 'Podcast',
        thumbnailUrl: '',
        publishedAt: DateTime.now(),
        isOffline: true,
        isDirectUrl: true,
        streamUrl: url,
        fileSizeBytes: 4 * 1024 * 1024,
      ),
    ];
  }

  void dispose() {
    _httpClient.close();
  }
}
