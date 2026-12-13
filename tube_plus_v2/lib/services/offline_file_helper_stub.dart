/// Web fallback: no local filesystem storage; returns null so stream URL is indexed.
Future<String?> saveStreamBytesToFile({
  required String fileName,
  required Stream<List<int>> byteStream,
  required int contentLength,
  required void Function(double progress, double mbDownloaded) onProgress,
}) async {
  return null;
}

Future<void> deleteOfflineFileIfExists(String? path) async {}
