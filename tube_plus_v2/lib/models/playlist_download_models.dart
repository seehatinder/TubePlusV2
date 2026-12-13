import 'package:tube_plus_v2/models/tubepulse_models.dart';

class BackendPlaylistTrack {
  const BackendPlaylistTrack({
    required this.videoId,
    required this.title,
    required this.artist,
    required this.durationSeconds,
    required this.youtubeUrl,
    required this.streamPath,
  });

  final String videoId;
  final String title;
  final String artist;
  final int durationSeconds;
  final String youtubeUrl;
  final String streamPath;

  String get formattedDuration {
    if (durationSeconds <= 0) return '';
    final hours = durationSeconds ~/ 3600;
    final mins = (durationSeconds % 3600) ~/ 60;
    final secs = durationSeconds % 60;
    if (hours > 0) {
      return '$hours:${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
    }
    return '$mins:${secs.toString().padLeft(2, '0')}';
  }

  factory BackendPlaylistTrack.fromJson(Map<String, dynamic> json) {
    return BackendPlaylistTrack(
      videoId: json['video_id'] as String? ?? '',
      title: json['title'] as String? ?? 'Unknown Track',
      artist: json['artist'] as String? ?? 'YouTube',
      durationSeconds: (json['duration_seconds'] as num?)?.toInt() ?? 0,
      youtubeUrl: json['youtube_url'] as String? ?? '',
      streamPath: json['stream_path'] as String? ?? '',
    );
  }
}

class BackendPlaylistResponse {
  const BackendPlaylistResponse({
    required this.playlistId,
    required this.title,
    required this.trackCount,
    required this.tracks,
  });

  final String playlistId;
  final String title;
  final int trackCount;
  final List<BackendPlaylistTrack> tracks;

  factory BackendPlaylistResponse.fromJson(Map<String, dynamic> json) {
    final rawTracks = (json['tracks'] as List<dynamic>? ?? const []);
    final parsedTracks = rawTracks
        .whereType<Map>()
        .map((e) => BackendPlaylistTrack.fromJson(Map<String, dynamic>.from(e)))
        .where((t) => t.videoId.isNotEmpty && t.streamPath.isNotEmpty)
        .toList();
    return BackendPlaylistResponse(
      playlistId: json['playlist_id'] as String? ?? '',
      title: json['title'] as String? ?? 'YouTube Playlist',
      trackCount: (json['track_count'] as num?)?.toInt() ?? parsedTracks.length,
      tracks: parsedTracks,
    );
  }
}

enum BackendTrackDownloadStatus {
  pending,
  downloading,
  completed,
  failed,
  skipped,
  cancelled,
}

class BackendPlaylistTrackState {
  const BackendPlaylistTrackState({
    required this.track,
    required this.status,
    this.progress = 0.0,
    this.mbDownloaded = 0.0,
    this.errorMessage,
    this.savedItem,
  });

  final BackendPlaylistTrack track;
  final BackendTrackDownloadStatus status;
  final double progress;
  final double mbDownloaded;
  final String? errorMessage;
  final YouTubeItem? savedItem;

  BackendPlaylistTrackState copyWith({
    BackendTrackDownloadStatus? status,
    double? progress,
    double? mbDownloaded,
    String? errorMessage,
    bool clearError = false,
    YouTubeItem? savedItem,
  }) {
    return BackendPlaylistTrackState(
      track: track,
      status: status ?? this.status,
      progress: progress ?? this.progress,
      mbDownloaded: mbDownloaded ?? this.mbDownloaded,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      savedItem: savedItem ?? this.savedItem,
    );
  }
}

class BackendPlaylistDownloadState {
  const BackendPlaylistDownloadState({
    this.isVisible = false,
    this.isFetchingMetadata = false,
    this.awaitingConfirmation = false,
    this.isCancelled = false,
    this.playlistId = '',
    this.playlistTitle = '',
    this.trackCount = 0,
    this.baseUrl = '',
    this.tracks = const [],
    this.fetchError,
  });

  final bool isVisible;
  final bool isFetchingMetadata;
  final bool awaitingConfirmation;
  final bool isCancelled;
  final String playlistId;
  final String playlistTitle;
  final int trackCount;
  final String baseUrl;
  final List<BackendPlaylistTrackState> tracks;
  final String? fetchError;

  int get completedCount => tracks
      .where((t) => t.status == BackendTrackDownloadStatus.completed)
      .length;

  int get failedCount =>
      tracks.where((t) => t.status == BackendTrackDownloadStatus.failed).length;

  int get activeCount => tracks
      .where((t) => t.status == BackendTrackDownloadStatus.downloading)
      .length;

  bool get isRunning =>
      !awaitingConfirmation &&
      (isFetchingMetadata ||
          tracks.any(
            (t) =>
                t.status == BackendTrackDownloadStatus.pending ||
                t.status == BackendTrackDownloadStatus.downloading,
          ));

  BackendPlaylistDownloadState copyWith({
    bool? isVisible,
    bool? isFetchingMetadata,
    bool? awaitingConfirmation,
    bool? isCancelled,
    String? playlistId,
    String? playlistTitle,
    int? trackCount,
    String? baseUrl,
    List<BackendPlaylistTrackState>? tracks,
    String? fetchError,
    bool clearFetchError = false,
  }) {
    return BackendPlaylistDownloadState(
      isVisible: isVisible ?? this.isVisible,
      isFetchingMetadata: isFetchingMetadata ?? this.isFetchingMetadata,
      awaitingConfirmation: awaitingConfirmation ?? this.awaitingConfirmation,
      isCancelled: isCancelled ?? this.isCancelled,
      playlistId: playlistId ?? this.playlistId,
      playlistTitle: playlistTitle ?? this.playlistTitle,
      trackCount: trackCount ?? this.trackCount,
      baseUrl: baseUrl ?? this.baseUrl,
      tracks: tracks ?? this.tracks,
      fetchError: clearFetchError ? null : (fetchError ?? this.fetchError),
    );
  }
}

