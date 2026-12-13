import 'package:tube_plus_v2/models/tubepulse_models.dart';

enum DownloadItemStatus {
  queued,
  downloading,
  completed,
  failed,
  cancelled,
}

class DownloadQueueItem {
  const DownloadQueueItem({
    required this.track,
    required this.status,
    required this.addedAt,
    this.progress = 0.0,
    this.mbDownloaded = 0.0,
    this.errorMessage,
  });

  final YouTubeItem track;
  final DownloadItemStatus status;
  final DateTime addedAt;
  final double progress;
  final double mbDownloaded;
  final String? errorMessage;

  DownloadQueueItem copyWith({
    YouTubeItem? track,
    DownloadItemStatus? status,
    DateTime? addedAt,
    double? progress,
    double? mbDownloaded,
    String? errorMessage,
    bool clearError = false,
  }) {
    return DownloadQueueItem(
      track: track ?? this.track,
      status: status ?? this.status,
      addedAt: addedAt ?? this.addedAt,
      progress: progress ?? this.progress,
      mbDownloaded: mbDownloaded ?? this.mbDownloaded,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class DownloadQueueState {
  const DownloadQueueState({
    this.currentDownload,
    this.queuedSongs = const [],
    this.completedOrFailedSongs = const [],
  });

  final DownloadQueueItem? currentDownload;
  final List<DownloadQueueItem> queuedSongs;
  final List<DownloadQueueItem> completedOrFailedSongs;

  bool get isDownloading => currentDownload != null;

  bool isTrackActive(String trackId) => currentDownload?.track.id == trackId;

  bool isTrackQueued(String trackId) =>
      queuedSongs.any((item) => item.track.id == trackId);

  bool hasTrack(String trackId) =>
      isTrackActive(trackId) || isTrackQueued(trackId);

  DownloadQueueState copyWith({
    DownloadQueueItem? currentDownload,
    bool clearCurrent = false,
    List<DownloadQueueItem>? queuedSongs,
    List<DownloadQueueItem>? completedOrFailedSongs,
  }) {
    return DownloadQueueState(
      currentDownload:
          clearCurrent ? null : (currentDownload ?? this.currentDownload),
      queuedSongs: queuedSongs ?? this.queuedSongs,
      completedOrFailedSongs:
          completedOrFailedSongs ?? this.completedOrFailedSongs,
    );
  }
}
