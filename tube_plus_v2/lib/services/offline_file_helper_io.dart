import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:path_provider/path_provider.dart';

class ProgressiveDownloadHandle {
  ProgressiveDownloadHandle({
    required this.localPlayUrl,
    required this.filePath,
    required this.completed,
    required this.cancel,
    required this.closeServer,
  });

  final Uri? localPlayUrl;
  final String? filePath;
  final Future<int> completed;
  final Future<void> Function() cancel;
  final Future<void> Function() closeServer;
}

Future<Directory> _ensureOfflineDir() async {
  final docsDir = await getApplicationDocumentsDirectory();
  final offlineDir = Directory('${docsDir.path}/offline_audio');
  if (!await offlineDir.exists()) {
    await offlineDir.create(recursive: true);
  }
  return offlineDir;
}

Future<String?> saveStreamBytesToFile({
  required String fileName,
  required Stream<List<int>> byteStream,
  required int contentLength,
  required void Function(double progress, double mbDownloaded) onProgress,
}) async {
  final offlineDir = await _ensureOfflineDir();
  final file = File('${offlineDir.path}/$fileName');
  final sink = file.openWrite();
  var received = 0;

  try {
    await for (final chunk in byteStream) {
      sink.add(chunk);
      received += chunk.length;
      final mb = received / (1024 * 1024);
      final ratio = contentLength > 0
          ? (received / contentLength).clamp(0.0, 1.0)
          : 0.0;
      onProgress(ratio, mb);
    }
    await sink.flush();
  } finally {
    await sink.close();
  }

  return file.path;
}

Future<ProgressiveDownloadHandle?> startProgressiveStreamToFile({
  required String fileName,
  required Stream<List<int>> byteStream,
  required int contentLength,
  required String contentType,
  required void Function(double progress, double mbDownloaded) onProgress,
  int initialBufferBytes = 64 * 1024,
}) async {
  final offlineDir = await _ensureOfflineDir();
  final file = File('${offlineDir.path}/$fileName');
  final raf = await file.open(mode: FileMode.write);

  final updates = StreamController<void>.broadcast();
  final initialReadyCompleter = Completer<void>();
  final completedCompleter = Completer<int>();

  var bytesWritten = 0;
  var isDone = false;
  var isCancelled = false;
  Object? downloadError;

  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  final localUri = Uri.parse('http://127.0.0.1:${server.port}/audio.m4a');

  Future<void> closeServer() async {
    try {
      await server.close(force: true);
    } catch (_) {}
  }

  // Serve range requests from the growing local file so ExoPlayer / just_audio
  // can play in parallel while the single network download completes.
  server.listen((HttpRequest request) async {
    final response = request.response;
    try {
      response.bufferOutput = false;
      response.headers.set(HttpHeaders.contentTypeHeader, contentType);
      response.headers.set(HttpHeaders.acceptRangesHeader, 'bytes');

      final rangeHeader = request.headers.value(HttpHeaders.rangeHeader);
      var start = 0;
      var end = contentLength > 0 ? contentLength - 1 : -1;

      if (rangeHeader != null && rangeHeader.startsWith('bytes=')) {
        final spec = rangeHeader.substring(6).split(',').first.trim();
        final parts = spec.split('-');
        if (parts.length == 2) {
          if (parts[0].isNotEmpty) {
            start = int.tryParse(parts[0]) ?? 0;
          }
          if (parts[1].isNotEmpty) {
            end = int.tryParse(parts[1]) ?? end;
          } else if (contentLength > 0) {
            end = contentLength - 1;
          }
        }
      }

      if (contentLength > 0) {
        start = start.clamp(0, contentLength - 1);
        end = (end < 0 || end >= contentLength) ? contentLength - 1 : end;
        if (end < start) end = start;
        if (rangeHeader != null) {
          response.statusCode = HttpStatus.partialContent;
          response.headers.set(
            HttpHeaders.contentRangeHeader,
            'bytes $start-$end/$contentLength',
          );
          response.headers.contentLength = end - start + 1;
        } else {
          response.statusCode = HttpStatus.ok;
          response.headers.contentLength = contentLength;
        }
      } else {
        response.statusCode = HttpStatus.ok;
      }

      if (request.method == 'HEAD') {
        await response.close();
        return;
      }

      final reader = await file.open(mode: FileMode.read);
      try {
        var cursor = start;
        const readChunkSize = 32 * 1024;
        while (!isCancelled) {
          if (downloadError != null) {
            break;
          }
          final available = bytesWritten;
          final targetEnd = end >= 0 ? min(end + 1, available) : available;
          if (cursor < targetEnd) {
            await reader.setPosition(cursor);
            final toRead = min(readChunkSize, targetEnd - cursor);
            final bytes = await reader.read(toRead);
            if (bytes.isNotEmpty) {
              response.add(bytes);
              await response.flush();
              cursor += bytes.length;
            }
            if (end >= 0 && cursor > end) {
              break;
            }
          } else if (isDone) {
            break;
          } else {
            await updates.stream.first.timeout(
              const Duration(seconds: 2),
              onTimeout: () {},
            );
          }
        }
      } finally {
        await reader.close();
      }
      await response.close();
    } catch (_) {
      try {
        await response.close();
      } catch (_) {}
    }
  });

  late final StreamSubscription<List<int>> sub;
  sub = byteStream.listen(
    (chunk) {
      if (isCancelled) return;
      try {
        raf.writeFromSync(chunk);
        bytesWritten += chunk.length;
        final mb = bytesWritten / (1024 * 1024);
        final ratio = contentLength > 0
            ? (bytesWritten / contentLength).clamp(0.0, 1.0)
            : 0.0;
        onProgress(ratio, mb);
        if (!updates.isClosed) updates.add(null);
        if (!initialReadyCompleter.isCompleted &&
            bytesWritten >= initialBufferBytes) {
          initialReadyCompleter.complete();
        }
      } catch (e, s) {
        downloadError = e;
        if (!updates.isClosed) updates.add(null);
        if (!initialReadyCompleter.isCompleted) {
          initialReadyCompleter.completeError(e, s);
        }
        if (!completedCompleter.isCompleted) {
          completedCompleter.completeError(e, s);
        }
      }
    },
    onError: (Object e, StackTrace s) async {
      downloadError = e;
      isDone = true;
      try {
        await raf.close();
      } catch (_) {}
      if (!updates.isClosed) updates.add(null);
      if (!initialReadyCompleter.isCompleted) {
        initialReadyCompleter.completeError(e, s);
      }
      if (!completedCompleter.isCompleted) {
        completedCompleter.completeError(e, s);
      }
      await updates.close();
    },
    onDone: () async {
      isDone = true;
      try {
        await raf.flush();
        await raf.close();
      } catch (_) {}
      if (!updates.isClosed) updates.add(null);
      if (!initialReadyCompleter.isCompleted) {
        initialReadyCompleter.complete();
      }
      if (!completedCompleter.isCompleted) {
        completedCompleter.complete(bytesWritten);
      }
      await updates.close();
    },
    cancelOnError: true,
  );

  Future<void> cancel() async {
    if (isCancelled) return;
    isCancelled = true;
    await sub.cancel();
    try {
      await raf.close();
      if (!isDone && await file.exists()) {
        await file.delete();
      }
    } catch (_) {}
    if (!updates.isClosed) {
      updates.add(null);
      await updates.close();
    }
    await closeServer();
    if (!completedCompleter.isCompleted) {
      completedCompleter.completeError(StateError('Download cancelled'));
    }
    if (!initialReadyCompleter.isCompleted) {
      initialReadyCompleter.completeError(StateError('Download cancelled'));
    }
  }

  try {
    await initialReadyCompleter.future;
  } catch (e) {
    await cancel();
    rethrow;
  }

  return ProgressiveDownloadHandle(
    localPlayUrl: localUri,
    filePath: file.path,
    completed: completedCompleter.future,
    cancel: cancel,
    closeServer: closeServer,
  );
}

class ImportedAudioFile {
  const ImportedAudioFile({
    required this.path,
    required this.name,
    required this.sizeBytes,
  });

  final String path;
  final String name;
  final int sizeBytes;
}

const Set<String> _kSupportedAudioExtensions = {
  '.mp3',
  '.m4a',
  '.wav',
  '.ogg',
  '.aac',
  '.flac',
  '.opus',
};

Future<List<ImportedAudioFile>> listAudioFilesInDirectory(
  String directoryPath,
) async {
  final dir = Directory(directoryPath);
  if (!await dir.exists()) return const [];

  final results = <ImportedAudioFile>[];
  await for (final entity in dir.list(recursive: true, followLinks: false)) {
    if (entity is! File) continue;
    final name = entity.uri.pathSegments.isNotEmpty
        ? entity.uri.pathSegments.last
        : entity.path.split(Platform.pathSeparator).last;
    if (name.startsWith('.')) continue;
    final dotIdx = name.lastIndexOf('.');
    if (dotIdx == -1) continue;
    final ext = name.substring(dotIdx).toLowerCase();
    if (!_kSupportedAudioExtensions.contains(ext)) continue;

    final stat = await entity.stat();
    results.add(
      ImportedAudioFile(
        path: entity.path,
        name: name,
        sizeBytes: stat.size,
      ),
    );
  }
  results.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  return results;
}

Future<void> deleteOfflineFileIfExists(String? path) async {
  if (path == null || path.isEmpty || path.startsWith('http')) return;
  try {
    final file = File(path);
    if (await file.exists()) {
      await file.delete();
    }
  } catch (_) {
    // Ignore file cleanup errors.
  }
}
