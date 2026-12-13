import 'dart:io';

import 'package:path_provider/path_provider.dart';

Future<String?> saveStreamBytesToFile({
  required String fileName,
  required Stream<List<int>> byteStream,
  required int contentLength,
  required void Function(double progress, double mbDownloaded) onProgress,
}) async {
  final docsDir = await getApplicationDocumentsDirectory();
  final offlineDir = Directory('${docsDir.path}/offline_audio');
  if (!await offlineDir.exists()) {
    await offlineDir.create(recursive: true);
  }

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
