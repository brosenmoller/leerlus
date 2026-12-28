import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';

import 'package:leerlus/l10n/app_localizations.dart';
import 'package:leerlus/models/media_kind.dart';
import 'package:leerlus/utils/image_storage.dart';

/// How much of media_kit's controls fit on the picture. See
/// [_MediaPlayerWidgetState._controlsTierFor].
enum _ControlsTier { full, compact, none }

/// Plays an audio clip (a transport bar) or a video (the picture with a play
/// overlay). The player is disposed with the widget, which stops the sound.
class MediaPlayerWidget extends StatefulWidget {
  final String path;

  /// Used for audio questions. Ignored for video, so sound never starts
  /// unasked.
  final bool autoPlay;

  /// Video only.
  final double maxHeight;

  final double maxWidth;

  const MediaPlayerWidget({
    super.key,
    required this.path,
    this.autoPlay = false,
    this.maxHeight = 260,
    this.maxWidth = double.infinity,
  });

  @override
  State<MediaPlayerWidget> createState() => _MediaPlayerWidgetState();
}

class _MediaPlayerWidgetState extends State<MediaPlayerWidget> {
  late final Player _player;
  VideoController? _videoController;

  bool _playing = false;
  bool _started = false;
  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;

  /// In pixels, for the picture's real aspect ratio.
  int? _videoWidth;
  int? _videoHeight;

  /// Set during a drag, when the position stream would otherwise pull the thumb
  /// back.
  double? _dragValue;

  bool get _isVideo => mediaKindOf(widget.path).isVideo;

  /// 16:9 until the real size arrives.
  double get _aspectRatio {
    final w = _videoWidth ?? 0;
    final h = _videoHeight ?? 0;
    return (w > 0 && h > 0) ? w / h : 16 / 9;
  }

  @override
  void initState() {
    super.initState();
    _player = Player();
    if (_isVideo) _videoController = VideoController(_player);

    _player.stream.playing.listen((v) {
      if (mounted) setState(() => _playing = v);
    });
    _player.stream.position.listen((v) {
      if (mounted) setState(() => _position = v);
    });
    _player.stream.duration.listen((v) {
      if (mounted) setState(() => _duration = v);
    });
    _player.stream.width.listen((v) {
      if (mounted) setState(() => _videoWidth = v);
    });
    _player.stream.height.listen((v) {
      if (mounted) setState(() => _videoHeight = v);
    });
    // Keeps the last frame and position visible.
    _player.stream.completed.listen((done) {
      if (done && mounted) setState(() => _playing = false);
    });

    _open();
  }

  Future<void> _open() async {
    // Autoplay is applied below, so a video opens without starting.
    await _player.open(Media(mediaFileFor(widget.path).path), play: false);
    if (!mounted) return;
    if (widget.autoPlay && !_isVideo) {
      _started = true;
      await _player.play();
    }
  }

  @override
  void didUpdateWidget(MediaPlayerWidget old) {
    super.didUpdateWidget(old);
    if (widget.path != old.path) {
      _started = false;
      _position = Duration.zero;
      _duration = Duration.zero;
      _videoWidth = null;
      _videoHeight = null;
      _dragValue = null;
      _open();
    }
  }

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  Future<void> _toggle() async {
    _started = true;
    // play() is a no-op at the end, so rewind first.
    if (!_playing && _duration > Duration.zero && _position >= _duration) {
      await _player.seek(Duration.zero);
    }
    await _player.playOrPause();
  }

  Future<void> _restart() async {
    _started = true;
    await _player.seek(Duration.zero);
    await _player.play();
  }

  static String _fmt(Duration d) {
    final m = d.inMinutes;
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    return _isVideo ? _buildVideo(context) : _buildAudio(context);
  }

  Widget _buildVideo(BuildContext context) {
    final controller = _videoController;
    if (controller == null) return const SizedBox.shrink();

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: widget.maxHeight,
        maxWidth: widget.maxWidth,
      ),
      // Sized to the clip's own ratio. media_kit's Video fills any other box
      // with black bars.
      child: AspectRatio(
        aspectRatio: _aspectRatio,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(8),
          // Inside the AspectRatio, so this measures the picture itself.
          child: LayoutBuilder(
            builder: (context, constraints) {
              final tier = _controlsTierFor(constraints.biggest);
              return _withControlsTheme(
                tier,
                Stack(
                  fit: StackFit.expand,
                  children: [
                    Video(
                      controller: controller,
                      // VideoState keeps the first `controls` it gets, so a
                      // builder chosen from state would never update. The
                      // themes below are read live.
                      controls: AdaptiveVideoControls,
                    ),
                    // Shows that a tap starts playback. At [_ControlsTier.none]
                    // it stays as the only control.
                    if (!_started || tier == _ControlsTier.none)
                      Positioned.fill(
                        child: Material(
                          color: _playing ? Colors.transparent : Colors.black26,
                          child: InkWell(
                            onTap: _toggle,
                            // While playing only a tap target, since a badge
                            // would hide a small picture.
                            child: _playing
                                ? const SizedBox.expand()
                                : Center(
                                    child: Icon(
                                      Icons.play_circle_fill,
                                      size: tier == _ControlsTier.none ? 36 : 56,
                                      color: Colors.white,
                                    ),
                                  ),
                          ),
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  /// media_kit's controls have fixed sizes and overflow a small picture (the
  /// desktop bar stacks rows of 56, 36 and 56dp), so they are reduced to what
  /// fits.
  _ControlsTier _controlsTierFor(Size size) {
    if (size.width >= 360 && size.height >= 200) return _ControlsTier.full;
    if (size.width >= 180 && size.height >= 110) return _ControlsTier.compact;
    return _ControlsTier.none;
  }

  /// Declares both platforms' themes, which avoids repeating the platform
  /// switch of `AdaptiveVideoControls`. Fullscreen keeps the package defaults.
  Widget _withControlsTheme(_ControlsTier tier, Widget child) {
    final (desktop, mobile) = switch (tier) {
      _ControlsTier.full => (
          const MaterialDesktopVideoControlsThemeData(),
          const MaterialVideoControlsThemeData(),
        ),
      _ControlsTier.compact => (
          const MaterialDesktopVideoControlsThemeData(
            buttonBarHeight: 36,
            buttonBarButtonSize: 20,
            seekBarContainerHeight: 20,
            seekBarMargin: EdgeInsets.symmetric(horizontal: 6),
            bottomButtonBarMargin: EdgeInsets.symmetric(horizontal: 4),
            primaryButtonBar: [],
            // No volume button: it widens on hover and overflows the picture.
            bottomButtonBar: [
              MaterialDesktopPlayOrPauseButton(),
              Spacer(),
              MaterialDesktopPositionIndicator(),
              SizedBox(width: 4),
              MaterialDesktopFullscreenButton(),
            ],
          ),
          const MaterialVideoControlsThemeData(
            buttonBarHeight: 36,
            buttonBarButtonSize: 20,
            seekBarContainerHeight: 20,
            bottomButtonBarMargin: EdgeInsets.symmetric(horizontal: 8),
            primaryButtonBar: [MaterialPlayOrPauseButton(iconSize: 32)],
            bottomButtonBar: [
              MaterialPositionIndicator(),
              Spacer(),
              MaterialFullscreenButton(),
            ],
          ),
        ),
      // Everything is removed; the overlay above handles play and pause.
      _ControlsTier.none => (
          const MaterialDesktopVideoControlsThemeData(
            buttonBarHeight: 0,
            displaySeekBar: false,
            primaryButtonBar: [],
            bottomButtonBar: [],
          ),
          const MaterialVideoControlsThemeData(
            buttonBarHeight: 0,
            displaySeekBar: false,
            primaryButtonBar: [],
            bottomButtonBar: [],
          ),
        ),
    };

    return MaterialDesktopVideoControlsTheme(
      normal: desktop,
      fullscreen: const MaterialDesktopVideoControlsThemeData(),
      child: MaterialVideoControlsTheme(
        normal: mobile,
        fullscreen: const MaterialVideoControlsThemeData(),
        child: child,
      ),
    );
  }

  /// Below this width the scrubber gets a row of its own.
  static const _stackedMaxWidth = 380.0;

  Widget _buildAudio(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final total = _duration.inMilliseconds;
    final pos =
        _position.inMilliseconds.clamp(0, total == 0 ? 1 : total).toDouble();

    final seekBar = SliderTheme(
      // The default inactive track has the same colour as the card.
      data: SliderTheme.of(context).copyWith(
        trackHeight: 4,
        activeTrackColor: theme.colorScheme.primary,
        inactiveTrackColor:
            theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.35),
        thumbColor: theme.colorScheme.primary,
        overlayShape: const RoundSliderOverlayShape(overlayRadius: 16),
      ),
      child: Slider(
        value: total == 0 ? 0 : (_dragValue ?? pos),
        max: total == 0 ? 1 : total.toDouble(),
        onChanged: total == 0 ? null : (v) => setState(() => _dragValue = v),
        onChangeEnd: total == 0
            ? null
            : (v) {
                setState(() => _dragValue = null);
                _player.seek(Duration(milliseconds: v.round()));
              },
      ),
    );

    final timeLabel = Text(
      '${_fmt(_position)} / ${_fmt(_duration)}',
      style: theme.textTheme.bodySmall,
    );

    final playButton = IconButton(
      onPressed: _toggle,
      tooltip: _playing ? l10n.mediaPause : l10n.mediaPlay,
      icon:
          Icon(_playing ? Icons.pause_circle_filled : Icons.play_circle_fill),
      iconSize: 36,
    );

    final replayButton = IconButton(
      onPressed: _restart,
      tooltip: l10n.mediaReplay,
      icon: const Icon(Icons.replay),
    );

    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: math.min(520.0, widget.maxWidth)),
      child: Card(
        margin: EdgeInsets.zero,
        elevation: 0,
        color: theme.colorScheme.surfaceContainerHighest,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        child: LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth >= _stackedMaxWidth) {
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                // A Slider fills a bounded height, and a Row passes its own
                // down. The min-height Column leaves it unbounded.
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        playButton,
                        replayButton,
                        Expanded(child: seekBar),
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: timeLabel,
                        ),
                      ],
                    ),
                  ],
                ),
              );
            }
            return Padding(
              padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      playButton,
                      replayButton,
                      const Spacer(),
                      Padding(
                        padding: const EdgeInsets.only(left: 8),
                        child: timeLabel,
                      ),
                    ],
                  ),
                  seekBar,
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
