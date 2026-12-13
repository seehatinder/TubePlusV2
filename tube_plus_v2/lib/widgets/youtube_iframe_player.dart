import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tube_plus_v2/providers/tubepulse_providers.dart';
import 'package:tube_plus_v2/utils/app_logger.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart' as yt_iframe;

/// Embedded YouTube IFrame playback widget used for:
/// 1. Standard Video playback when direct muxed streams aren't available.
/// 2. Guaranteed audio/video fallback when YouTube enforces PO tokens on direct URLs.
class TubePulseYouTubeIframe extends ConsumerStatefulWidget {
  const TubePulseYouTubeIframe({
    super.key,
    required this.videoId,
    required this.visibleVideo,
  });

  final String videoId;
  final bool visibleVideo;

  @override
  ConsumerState<TubePulseYouTubeIframe> createState() =>
      _TubePulseYouTubeIframeState();
}

class _TubePulseYouTubeIframeState
    extends ConsumerState<TubePulseYouTubeIframe> {
  late final yt_iframe.YoutubePlayerController _controller;
  StreamSubscription<yt_iframe.YoutubePlayerValue>? _valueSub;
  Timer? _pollTimer;
  int _lastSeekNonce = 0;

  @override
  void initState() {
    super.initState();
    AppLogger.info(
      'YouTubeIFrame',
      'Initializing IFrame player for videoId=${widget.videoId} visible=${widget.visibleVideo}',
    );
    _controller = yt_iframe.YoutubePlayerController(
      key: widget.videoId,
      params: yt_iframe.YoutubePlayerParams(
        showControls: widget.visibleVideo,
        showFullscreenButton: widget.visibleVideo,
        mute: false,
        playsInline: true,
        strictRelatedVideos: true,
      ),
      onWebResourceError: (error) {
        AppLogger.error(
          'YouTubeIFrame',
          'WebResourceError for videoId=${widget.videoId} '
              'code=${error.errorCode} type=${error.errorType} '
              'desc=${error.description} url=${error.url}',
        );
      },
    );
    _controller.loadVideoById(videoId: widget.videoId);

    _valueSub = _controller.stream.listen(
      (value) {
        if (!mounted) return;
        if (value.hasError) {
          final msg =
              'YouTube IFrame error (${value.error.name}) for videoId=${widget.videoId}';
          AppLogger.error('YouTubeIFrame', msg);
          ref.read(playerProvider.notifier).updateIframePlayback(
                isPlaying: false,
                isBuffering: false,
                errorMessage: msg,
              );
          return;
        }

        final state = value.playerState;
        final isBuffering = state == yt_iframe.PlayerState.buffering ||
            state == yt_iframe.PlayerState.unStarted;
        final isPlaying = state == yt_iframe.PlayerState.playing;
        final completed = state == yt_iframe.PlayerState.ended;

        ref.read(playerProvider.notifier).updateIframePlayback(
              isPlaying: isPlaying || isBuffering,
              isBuffering: isBuffering,
              duration: value.metaData.duration,
              completed: completed,
            );
      },
      onError: (Object e, StackTrace s) {
        AppLogger.error(
          'YouTubeIFrame',
          'Controller stream error for videoId=${widget.videoId}',
          e,
          s,
        );
      },
    );

    _pollTimer = Timer.periodic(const Duration(seconds: 1), (_) async {
      if (!mounted) return;
      try {
        final seconds = await _controller.currentTime;
        final totalSeconds = await _controller.duration;
        if (!mounted) return;
        ref.read(playerProvider.notifier).updateIframePlayback(
              position: Duration(milliseconds: (seconds * 1000).round()),
              duration: totalSeconds > 0
                  ? Duration(milliseconds: (totalSeconds * 1000).round())
                  : null,
            );
      } catch (e, s) {
        AppLogger.error(
          'YouTubeIFrame',
          'Position poll error for videoId=${widget.videoId}',
          e,
          s,
        );
      }
    });
  }

  @override
  void didUpdateWidget(covariant TubePulseYouTubeIframe oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.videoId != widget.videoId) {
      AppLogger.info(
        'YouTubeIFrame',
        'Loading next videoId=${widget.videoId}',
      );
      _controller.loadVideoById(videoId: widget.videoId);
    }
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _valueSub?.cancel();
    _controller.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<PlayerState>(playerProvider, (prev, next) {
      if (!next.useYouTubeIframe) return;
      if (prev?.isPlaying != next.isPlaying) {
        if (next.isPlaying) {
          _controller.playVideo();
        } else {
          _controller.pauseVideo();
        }
      }
      if (next.iframeSeekNonce != _lastSeekNonce &&
          next.iframeSeekTarget != null) {
        _lastSeekNonce = next.iframeSeekNonce;
        _controller.seekTo(
          seconds: next.iframeSeekTarget!,
          allowSeekAhead: true,
        );
      }
    });

    final playerWidget = yt_iframe.YoutubePlayer(
      controller: _controller,
      aspectRatio: 16 / 9,
    );

    if (widget.visibleVideo) {
      return playerWidget;
    }

    // Minimal attached 2x2 host so WebView plays audio across all tabs with zero visual footprint.
    return IgnorePointer(
      child: Opacity(
        opacity: 0.01,
        child: SizedBox(
          width: 2,
          height: 2,
          child: playerWidget,
        ),
      ),
    );
  }
}
