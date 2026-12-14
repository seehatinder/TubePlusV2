import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tube_plus_v2/providers/tubepulse_providers.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart' as yt;

/// Official YouTube IFrame Player used exclusively when Online Only mode is
/// active. Never falls back to custom/external streaming servers.
class OfficialYouTubePlayerPanel extends ConsumerStatefulWidget {
  const OfficialYouTubePlayerPanel({
    super.key,
    required this.videoId,
    this.autoPlay = true,
  });

  final String videoId;
  final bool autoPlay;

  @override
  ConsumerState<OfficialYouTubePlayerPanel> createState() =>
      _OfficialYouTubePlayerPanelState();
}

class _OfficialYouTubePlayerPanelState
    extends ConsumerState<OfficialYouTubePlayerPanel> {
  late final yt.YoutubePlayerController _controller;
  late final OfficialYouTubePlayerBridge _bridge;
  late final PlayerNotifier _playerNotifier;
  StreamSubscription<yt.YoutubePlayerValue>? _valueSub;
  Timer? _positionTimer;
  String? _playerError;
  bool _reportedEndForCurrent = false;

  @override
  void initState() {
    super.initState();
    _controller = yt.YoutubePlayerController.fromVideoId(
      videoId: widget.videoId,
      autoPlay: widget.autoPlay,
      params: const yt.YoutubePlayerParams(
        showControls: true,
        showFullscreenButton: true,
      ),
    );

    _bridge = OfficialYouTubePlayerBridge(
      loadVideo: (id) async {
        _reportedEndForCurrent = false;
        if (mounted && _playerError != null) {
          setState(() => _playerError = null);
        }
        await _controller.loadVideoById(videoId: id);
      },
      play: () => _controller.playVideo(),
      pause: () => _controller.pauseVideo(),
      seekToSeconds: (seconds) =>
          _controller.seekTo(seconds: seconds, allowSeekAhead: true),
    );
    _playerNotifier = ref.read(playerProvider.notifier);
    _playerNotifier.registerOfficialPlayerBridge(_bridge);

    _valueSub = _controller.stream.listen((value) {
      if (!mounted) return;
      final notifier = _playerNotifier;

      if (value.hasError) {
        final msg = 'YouTube Player error: ${value.error.name}';
        setState(() => _playerError = msg);
        notifier.reportOfficialPlayerError(msg);
        return;
      }

      if (_playerError != null) {
        setState(() => _playerError = null);
      }

      final isPlaying = value.playerState == yt.PlayerState.playing;
      final isBuffering = value.playerState == yt.PlayerState.buffering;
      if (value.playerState == yt.PlayerState.ended &&
          !_reportedEndForCurrent) {
        _reportedEndForCurrent = true;
        notifier.handleOfficialPlayerEnded();
        return;
      }
      if (isPlaying) {
        _reportedEndForCurrent = false;
      }

      notifier.syncOfficialPlayerState(
        isPlaying: isPlaying,
        isBuffering: isBuffering,
        duration: value.metaData.duration,
      );
    });

    _positionTimer = Timer.periodic(
      const Duration(milliseconds: 500),
      (_) => _syncPosition(),
    );
  }

  Future<void> _syncPosition() async {
    if (!mounted) return;
    try {
      final seconds = await _controller.currentTime;
      final totalSeconds = await _controller.duration;
      if (!mounted) return;
      ref.read(playerProvider.notifier).syncOfficialPlayerState(
            position: Duration(milliseconds: (seconds * 1000).round()),
            duration: totalSeconds > 0
                ? Duration(milliseconds: (totalSeconds * 1000).round())
                : null,
          );
    } catch (_) {
      // Ignore transient bridge errors while controller is initializing.
    }
  }

  @override
  void didUpdateWidget(covariant OfficialYouTubePlayerPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.videoId != widget.videoId && widget.videoId.isNotEmpty) {
      _reportedEndForCurrent = false;
      setState(() => _playerError = null);
      unawaited(_controller.loadVideoById(videoId: widget.videoId));
    }
  }

  @override
  void dispose() {
    _positionTimer?.cancel();
    _valueSub?.cancel();
    _playerNotifier.unregisterOfficialPlayerBridge(_bridge);
    unawaited(
      _controller.close().catchError((_) {}),
    );
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Container(
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AspectRatio(
            aspectRatio: 16 / 9,
            child: _playerError != null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.error_outline_rounded,
                            size: 36,
                            color: colorScheme.error,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            _playerError!,
                            textAlign: TextAlign.center,
                            style: textTheme.bodyMedium?.copyWith(
                              color: colorScheme.error,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                : yt.YoutubePlayer(controller: _controller),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Row(
              children: [
                Icon(
                  Icons.cloud_done_rounded,
                  size: 16,
                  color: colorScheme.secondary,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'ONLINE ONLY · OFFICIAL YOUTUBE PLAYER',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.labelSmall?.copyWith(
                      color: colorScheme.secondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
