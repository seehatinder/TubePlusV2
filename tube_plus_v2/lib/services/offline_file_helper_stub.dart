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

/// Web fallback: no local filesystem storage; returns null so stream URL is indexed.
Future<String?> saveStreamBytesToFile({
  required String fileName,
  required Stream<List<int>> byteStream,
  required int contentLength,
  required void Function(double progress, double mbDownloaded) onProgress,
}) async {
  return null;
}

Future<ProgressiveDownloadHandle?> startProgressiveStreamToFile({
  required String fileName,
  required Stream<List<int>> byteStream,
  required int contentLength,
  required String contentType,
  required void Function(double progress, double mbDownloaded) onProgress,
  int initialBufferBytes = 64 * 1024,
}) async {
  return null;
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

Future<List<ImportedAudioFile>> listAudioFilesInDirectory(
  String directoryPath,
) async =>
    const [];

Future<void> deleteOfflineFileIfExists(String? path) async {}
