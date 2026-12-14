import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:http/http.dart' as http;
import 'package:tube_plus_v2/utils/app_logger.dart';

typedef OnlineStreamRelayHandle = ({
  Uri playUri,
  Future<void> Function() close,
});

/// Streams a remote audio URL through a local loopback HTTP server using
/// bounded byte-range requests via Dart's [http.Client], without writing
/// anything to disk.
Future<OnlineStreamRelayHandle?> startOnlineStreamRelay({
  required Uri sourceUri,
  required Map<String, String> headers,
  int totalBytes = 0,
}) async {
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  final client = http.Client();
  var closed = false;
  const chunkSize = 262144; // 256 KB per Range request

  server.listen((HttpRequest req) async {
    if (closed) {
      req.response.statusCode = HttpStatus.serviceUnavailable;
      await req.response.close();
      return;
    }
    try {
      final rangeHeader = req.headers.value(HttpHeaders.rangeHeader);
      final parsedRange = _parseRangeHeader(rangeHeader, totalBytes);

      // If totalBytes is known, serve using bounded 256 KB Range requests
      // because googlevideo.com c=IOS/ANDROID URLs often reject unbounded GETs
      // with HTTP 403 while allowing bounded Range requests (206).
      if (totalBytes > 0) {
        final start = parsedRange?.start ?? 0;
        final end = parsedRange?.end ?? (totalBytes - 1);
        final length = (end - start + 1).clamp(0, totalBytes);

        req.response.statusCode =
            rangeHeader != null ? HttpStatus.partialContent : HttpStatus.ok;
        req.response.headers.set(HttpHeaders.contentTypeHeader, 'audio/mp4');
        req.response.headers.set(HttpHeaders.acceptRangesHeader, 'bytes');
        if (rangeHeader != null) {
          req.response.headers.set(
            HttpHeaders.contentRangeHeader,
            'bytes $start-$end/$totalBytes',
          );
        }
        req.response.contentLength = length;

        if (req.method.toUpperCase() == 'HEAD') {
          await req.response.close();
          return;
        }

        var offset = start;
        while (offset <= end && !closed) {
          final chunkEnd = min(offset + chunkSize - 1, end);
          final upstreamReq = http.Request('GET', sourceUri)
            ..headers.addAll(headers)
            ..headers[HttpHeaders.rangeHeader] = 'bytes=$offset-$chunkEnd';
          final upstreamRes = await client.send(upstreamReq);
          if (upstreamRes.statusCode != 200 && upstreamRes.statusCode != 206) {
            AppLogger.error(
              'OnlineRelay',
              'Upstream HTTP ${upstreamRes.statusCode} for bytes=$offset-$chunkEnd',
            );
            await upstreamRes.stream.drain<void>();
            break;
          }
          await for (final bytes in upstreamRes.stream) {
            if (closed) break;
            req.response.add(bytes);
          }
          offset = chunkEnd + 1;
        }
        await req.response.close();
        return;
      }

      // Fallback when totalBytes is unknown: direct streaming proxy.
      final upstreamReq = http.Request(req.method, sourceUri)
        ..headers.addAll(headers);
      if (rangeHeader != null && rangeHeader.isNotEmpty) {
        upstreamReq.headers[HttpHeaders.rangeHeader] = rangeHeader;
      }

      final upstreamRes = await client.send(upstreamReq);
      req.response.statusCode = upstreamRes.statusCode;

      final contentType = upstreamRes.headers['content-type'];
      req.response.headers.set(
        HttpHeaders.contentTypeHeader,
        (contentType != null && contentType.isNotEmpty)
            ? contentType
            : 'audio/mp4',
      );
      final contentRange = upstreamRes.headers['content-range'];
      if (contentRange != null && contentRange.isNotEmpty) {
        req.response.headers.set(HttpHeaders.contentRangeHeader, contentRange);
      }
      if (upstreamRes.contentLength != null && upstreamRes.contentLength! >= 0) {
        req.response.contentLength = upstreamRes.contentLength!;
      }
      req.response.headers.set(HttpHeaders.acceptRangesHeader, 'bytes');

      if (req.method.toUpperCase() == 'HEAD') {
        await upstreamRes.stream.drain<void>();
        await req.response.close();
        return;
      }

      await for (final chunk in upstreamRes.stream) {
        if (closed) break;
        req.response.add(chunk);
      }
      await req.response.close();
    } catch (e, s) {
      AppLogger.error('OnlineRelay', 'Relay error', e, s);
      try {
        await req.response.close();
      } catch (_) {}
    }
  });

  return (
    playUri: Uri.parse('http://127.0.0.1:${server.port}/stream.m4a'),
    close: () async {
      if (closed) return;
      closed = true;
      client.close();
      await server.close(force: true);
    },
  );
}

({int start, int end})? _parseRangeHeader(String? header, int totalBytes) {
  if (header == null || !header.startsWith('bytes=') || totalBytes <= 0) {
    return null;
  }
  final spec = header.substring(6).split(',').first.trim();
  final parts = spec.split('-');
  if (parts.length != 2) return null;
  final start = int.tryParse(parts[0].trim()) ?? 0;
  final rawEnd = int.tryParse(parts[1].trim());
  final end = (rawEnd != null && rawEnd < totalBytes) ? rawEnd : (totalBytes - 1);
  if (start < 0 || start > end) return null;
  return (start: start, end: end);
}
