const List<String> kPresetPlaylistCategories = [
  'General',
  'Music',
  'Podcasts',
  'Study & Focus',
  'Workout',
  'Chill',
  'Road Trip',
  'Tech & Dev',
];

enum DataSaverPreset {
  maxAudioSaver(
    shortLabel: 'Max Saver',
    title: 'Max Audio Saver',
    description: '144p audio stream · lowest mobile data',
    headerSubtitle: 'MAX DATA SAVER · 144P AUDIO',
  ),
  audioOnly(
    shortLabel: 'Audio Only',
    title: 'Audio Only',
    description: 'High-clarity audio stream · zero video',
    headerSubtitle: 'AUDIO ONLY · ZERO VIDEO',
  );

  const DataSaverPreset({
    required this.shortLabel,
    required this.title,
    required this.description,
    required this.headerSubtitle,
  });

  final String shortLabel;
  final String title;
  final String description;
  final String headerSubtitle;
}

enum StreamServerPreset {
  oracleOci(
    label: 'Oracle (OCI)',
    baseUrl: 'http://147.5.121.207:8000',
  ),
  render(
    label: 'Render',
    baseUrl: 'https://tubepulsev2be.onrender.com',
  ),
  localLan(
    label: 'Local LAN',
    baseUrl: 'http://192.168.68.107:8000',
  ),
  localhost(
    label: 'Localhost',
    baseUrl: 'http://localhost:8000',
  );

  const StreamServerPreset({
    required this.label,
    required this.baseUrl,
  });

  final String label;
  final String baseUrl;

  /// Resolves the matching [StreamServerPreset] for [url], treating any custom
  /// `http://` LAN address as [StreamServerPreset.localLan].
  static StreamServerPreset fromUrl(String url) {
    final trimmed = url.trim();
    for (final preset in values) {
      if (preset.baseUrl == trimmed) return preset;
    }
    final uri = Uri.tryParse(trimmed);
    final host = uri?.host.toLowerCase() ?? '';
    if (host == 'localhost' || host == '127.0.0.1') {
      return StreamServerPreset.localhost;
    }
    if (trimmed.startsWith('http://') && host.isNotEmpty) {
      return StreamServerPreset.localLan;
    }
    return StreamServerPreset.render;
  }
}

enum DiscoverContentFilter {
  all('All'),
  videos('Videos'),
  playlists('Playlists');

  const DiscoverContentFilter(this.label);
  final String label;
}

enum DiscoverSortOrder {
  relevance('Relevance'),
  views('Views'),
  date('Date');

  const DiscoverSortOrder(this.label);
  final String label;
}

enum QueueRepeatMode {
  off('Off'),
  all('All'),
  one('One');

  const QueueRepeatMode(this.label);
  final String label;
}

enum AuthProviderType {
  local('Local'),
  google('Google'),
  phone('Phone'),
  email('Email'),
  microsoft('Microsoft'),
  facebook('Facebook'),
  instagram('Instagram');

  const AuthProviderType(this.label);
  final String label;
}

enum UsageGranularity {
  sessions('Sessions'),
  hourly('Hourly'),
  daily('Daily'),
  summary('Summary');

  const UsageGranularity(this.label);
  final String label;
}

class YouTubeItem {
  const YouTubeItem({
    required this.id,
    required this.title,
    required this.channel,
    required this.thumbnailUrl,
    required this.publishedAt,
    this.publishedLabel,
    this.viewCount = 0,
    this.isPlaylist = false,
    this.durationLabel = '',
    this.isOffline = false,
    this.isDirectUrl = false,
    this.streamUrl,
    this.fileSizeBytes = 0,
  });

  final String id;
  final String title;
  final String channel;
  final String thumbnailUrl;
  final DateTime publishedAt;
  final String? publishedLabel;
  final int viewCount;
  final bool isPlaylist;
  final String durationLabel;
  final bool isOffline;
  final bool isDirectUrl;
  final String? streamUrl;
  final int fileSizeBytes;

  YouTubeItem copyWith({
    String? id,
    String? title,
    String? channel,
    String? thumbnailUrl,
    DateTime? publishedAt,
    String? publishedLabel,
    int? viewCount,
    bool? isPlaylist,
    String? durationLabel,
    bool? isOffline,
    bool? isDirectUrl,
    String? streamUrl,
    int? fileSizeBytes,
  }) {
    return YouTubeItem(
      id: id ?? this.id,
      title: title ?? this.title,
      channel: channel ?? this.channel,
      thumbnailUrl: thumbnailUrl ?? this.thumbnailUrl,
      publishedAt: publishedAt ?? this.publishedAt,
      publishedLabel: publishedLabel ?? this.publishedLabel,
      viewCount: viewCount ?? this.viewCount,
      isPlaylist: isPlaylist ?? this.isPlaylist,
      durationLabel: durationLabel ?? this.durationLabel,
      isOffline: isOffline ?? this.isOffline,
      isDirectUrl: isDirectUrl ?? this.isDirectUrl,
      streamUrl: streamUrl ?? this.streamUrl,
      fileSizeBytes: fileSizeBytes ?? this.fileSizeBytes,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'channel': channel,
        'thumbnailUrl': thumbnailUrl,
        'publishedAt': publishedAt.toIso8601String(),
        'publishedLabel': publishedLabel,
        'viewCount': viewCount,
        'isPlaylist': isPlaylist,
        'durationLabel': durationLabel,
        'isOffline': isOffline,
        'isDirectUrl': isDirectUrl,
        'streamUrl': streamUrl,
        'fileSizeBytes': fileSizeBytes,
      };

  factory YouTubeItem.fromJson(Map<String, dynamic> json) => YouTubeItem(
        id: json['id'] as String? ?? '',
        title: json['title'] as String? ?? '',
        channel: json['channel'] as String? ?? '',
        thumbnailUrl: json['thumbnailUrl'] as String? ?? '',
        publishedAt: DateTime.tryParse(json['publishedAt'] as String? ?? '') ??
            DateTime.now(),
        publishedLabel: json['publishedLabel'] as String?,
        viewCount: json['viewCount'] as int? ?? 0,
        isPlaylist: json['isPlaylist'] as bool? ?? false,
        durationLabel: json['durationLabel'] as String? ?? '',
        isOffline: json['isOffline'] as bool? ?? false,
        isDirectUrl: json['isDirectUrl'] as bool? ?? false,
        streamUrl: json['streamUrl'] as String?,
        fileSizeBytes: json['fileSizeBytes'] as int? ?? 0,
      );
}

class UserPlaylist {
  const UserPlaylist({
    required this.id,
    required this.name,
    required this.category,
    required this.tracks,
    this.description = '',
    this.isYouTubeSource = false,
    this.isOffline = false,
  });

  final String id;
  final String name;
  final String category;
  final List<YouTubeItem> tracks;
  final String description;
  final bool isYouTubeSource;
  final bool isOffline;

  int get totalBytes =>
      tracks.fold<int>(0, (sum, track) => sum + track.fileSizeBytes);

  UserPlaylist copyWith({
    String? id,
    String? name,
    String? category,
    List<YouTubeItem>? tracks,
    String? description,
    bool? isYouTubeSource,
    bool? isOffline,
  }) {
    return UserPlaylist(
      id: id ?? this.id,
      name: name ?? this.name,
      category: category ?? this.category,
      tracks: tracks ?? this.tracks,
      description: description ?? this.description,
      isYouTubeSource: isYouTubeSource ?? this.isYouTubeSource,
      isOffline: isOffline ?? this.isOffline,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'category': category,
        'description': description,
        'isYouTubeSource': isYouTubeSource,
        'isOffline': isOffline,
        'tracks': tracks.map((t) => t.toJson()).toList(),
      };

  factory UserPlaylist.fromJson(Map<String, dynamic> json) => UserPlaylist(
        id: json['id'] as String? ?? '',
        name: json['name'] as String? ?? '',
        category: json['category'] as String? ?? 'General',
        description: json['description'] as String? ?? '',
        isYouTubeSource: json['isYouTubeSource'] as bool? ?? false,
        isOffline: json['isOffline'] as bool? ?? false,
        tracks: (json['tracks'] as List<dynamic>? ?? const [])
            .map((e) => YouTubeItem.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
      );
}

class UserProfile {
  const UserProfile({
    this.displayName = 'Guest Listener',
    this.email = '',
    this.phone = '',
    this.bio = 'Streaming audio & saving mobile data.',
    this.favoriteCategory = 'Music',
    this.provider = AuthProviderType.local,
    this.uid = 'local-guest',
  });

  final String displayName;
  final String email;
  final String phone;
  final String bio;
  final String favoriteCategory;
  final AuthProviderType provider;
  final String uid;

  bool get isSignedIn => provider != AuthProviderType.local;

  String get initials {
    final parts = displayName.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return 'TP';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  UserProfile copyWith({
    String? displayName,
    String? email,
    String? phone,
    String? bio,
    String? favoriteCategory,
    AuthProviderType? provider,
    String? uid,
  }) {
    return UserProfile(
      displayName: displayName ?? this.displayName,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      bio: bio ?? this.bio,
      favoriteCategory: favoriteCategory ?? this.favoriteCategory,
      provider: provider ?? this.provider,
      uid: uid ?? this.uid,
    );
  }

  Map<String, dynamic> toJson() => {
        'displayName': displayName,
        'email': email,
        'phone': phone,
        'bio': bio,
        'favoriteCategory': favoriteCategory,
        'provider': provider.name,
        'uid': uid,
      };

  factory UserProfile.fromJson(Map<String, dynamic> json) => UserProfile(
        displayName: json['displayName'] as String? ?? 'Guest Listener',
        email: json['email'] as String? ?? '',
        phone: json['phone'] as String? ?? '',
        bio: json['bio'] as String? ?? 'Streaming audio & saving mobile data.',
        favoriteCategory: json['favoriteCategory'] as String? ?? 'Music',
        provider: AuthProviderType.values.firstWhere(
          (p) => p.name == json['provider'],
          orElse: () => AuthProviderType.local,
        ),
        uid: json['uid'] as String? ?? 'local-guest',
      );
}

class UsageSession {
  const UsageSession({
    required this.id,
    required this.startedAt,
    required this.durationSeconds,
    required this.tracksPlayed,
    required this.rxBytes,
    required this.txBytes,
    required this.isAudioOnly,
  });

  final String id;
  final DateTime startedAt;
  final int durationSeconds;
  final int tracksPlayed;
  final int rxBytes;
  final int txBytes;
  final bool isAudioOnly;

  int get totalBytes => rxBytes + txBytes;

  Map<String, dynamic> toJson() => {
        'id': id,
        'startedAt': startedAt.toIso8601String(),
        'durationSeconds': durationSeconds,
        'tracksPlayed': tracksPlayed,
        'rxBytes': rxBytes,
        'txBytes': txBytes,
        'isAudioOnly': isAudioOnly,
      };

  factory UsageSession.fromJson(Map<String, dynamic> json) => UsageSession(
        id: json['id'] as String? ?? '',
        startedAt: DateTime.tryParse(json['startedAt'] as String? ?? '') ??
            DateTime.now(),
        durationSeconds: json['durationSeconds'] as int? ?? 0,
        tracksPlayed: json['tracksPlayed'] as int? ?? 0,
        rxBytes: json['rxBytes'] as int? ?? 0,
        txBytes: json['txBytes'] as int? ?? 0,
        isAudioOnly: json['isAudioOnly'] as bool? ?? true,
      );
}

class AutoSaveProgress {
  const AutoSaveProgress({
    this.trackId,
    required this.title,
    required this.mbDownloaded,
    required this.progress,
  });

  final String? trackId;
  final String title;
  final double mbDownloaded;
  final double progress;
}

String formatBytes(int bytes) {
  if (bytes <= 0) return '0 B';
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
  if (bytes < 1024 * 1024 * 1024) {
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
  return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
}

String formatDurationMmSs(Duration d) {
  final totalSeconds = d.inSeconds < 0 ? 0 : d.inSeconds;
  final minutes = (totalSeconds ~/ 60).toString().padLeft(2, '0');
  final seconds = (totalSeconds % 60).toString().padLeft(2, '0');
  return '$minutes:$seconds';
}
