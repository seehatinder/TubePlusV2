import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tube_plus_v2/models/tubepulse_models.dart';

/// Local-first persistence backed by [SharedPreferences].
class LocalStorageService {
  static const _kThemeMode = 'tp_theme_mode';
  static const _kDataSaver = 'tp_data_saver';
  static const _kSkipThumbnails = 'tp_skip_thumbnails';
  static const _kPlaylists = 'tp_playlists';
  static const _kOfflineTracks = 'tp_offline_tracks';
  static const _kOfflinePlaylists = 'tp_offline_playlists';
  static const _kProfile = 'tp_profile';
  static const _kWebhookUrl = 'tp_webhook_url';
  static const _kAutoForward = 'tp_auto_forward';
  static const _kUsageSessions = 'tp_usage_sessions';
  static const _kLastSync = 'tp_last_sync';
  static const _kRecentQueries = 'tp_recent_queries';

  Future<ThemeMode> loadThemeMode() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_kThemeMode);
    return switch (raw) {
      'light' => ThemeMode.light,
      'system' => ThemeMode.system,
      _ => ThemeMode.dark,
    };
  }

  Future<void> saveThemeMode(ThemeMode mode) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kThemeMode, mode.name);
  }

  Future<DataSaverPreset> loadDataSaverPreset() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_kDataSaver);
    return DataSaverPreset.values.firstWhere(
      (e) => e.name == raw,
      orElse: () => DataSaverPreset.audioOnly,
    );
  }

  Future<void> saveDataSaverPreset(DataSaverPreset preset) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kDataSaver, preset.name);
  }

  Future<bool> loadSkipThumbnails() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_kSkipThumbnails) ?? false;
  }

  Future<void> saveSkipThumbnails(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kSkipThumbnails, value);
  }

  Future<List<UserPlaylist>?> loadPlaylists({bool offline = false}) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(offline ? _kOfflinePlaylists : _kPlaylists);
    if (raw == null || raw.isEmpty) return null;
    final decoded = jsonDecode(raw) as List<dynamic>;
    return decoded
        .map((e) => UserPlaylist.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<void> savePlaylists(
    List<UserPlaylist> playlists, {
    bool offline = false,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = jsonEncode(playlists.map((p) => p.toJson()).toList());
    await prefs.setString(
      offline ? _kOfflinePlaylists : _kPlaylists,
      encoded,
    );
  }

  Future<List<YouTubeItem>?> loadOfflineTracks() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_kOfflineTracks);
    if (raw == null || raw.isEmpty) return null;
    final decoded = jsonDecode(raw) as List<dynamic>;
    return decoded
        .map((e) => YouTubeItem.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<void> saveOfflineTracks(List<YouTubeItem> tracks) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _kOfflineTracks,
      jsonEncode(tracks.map((t) => t.toJson()).toList()),
    );
  }

  Future<UserProfile?> loadProfile() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_kProfile);
    if (raw == null || raw.isEmpty) return null;
    return UserProfile.fromJson(
      Map<String, dynamic>.from(jsonDecode(raw) as Map),
    );
  }

  Future<void> saveProfile(UserProfile profile) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kProfile, jsonEncode(profile.toJson()));
  }

  Future<String> loadWebhookUrl() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_kWebhookUrl) ?? '';
  }

  Future<void> saveWebhookUrl(String url) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kWebhookUrl, url);
  }

  Future<bool> loadAutoForward() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_kAutoForward) ?? false;
  }

  Future<void> saveAutoForward(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kAutoForward, value);
  }

  Future<List<UsageSession>?> loadUsageSessions() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_kUsageSessions);
    if (raw == null || raw.isEmpty) return null;
    final decoded = jsonDecode(raw) as List<dynamic>;
    return decoded
        .map((e) => UsageSession.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<void> saveUsageSessions(List<UsageSession> sessions) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _kUsageSessions,
      jsonEncode(sessions.map((s) => s.toJson()).toList()),
    );
  }

  Future<DateTime?> loadLastSync() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_kLastSync);
    return raw == null ? null : DateTime.tryParse(raw);
  }

  Future<void> saveLastSync(DateTime timestamp) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kLastSync, timestamp.toIso8601String());
  }

  Future<List<String>?> loadRecentQueries() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getStringList(_kRecentQueries);
  }

  Future<void> saveRecentQueries(List<String> queries) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_kRecentQueries, queries);
  }
}
