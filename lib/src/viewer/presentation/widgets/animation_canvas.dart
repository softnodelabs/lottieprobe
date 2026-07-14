import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';

import '../../domain/playback_mode.dart';

final class AnimationCanvas extends StatefulWidget {
  const AnimationCanvas({
    super.key,
    required this.composition,
    required this.playbackMode,
    required this.playbackCommand,
  });

  final LottieComposition composition;
  final PlaybackMode playbackMode;
  final int playbackCommand;

  @override
  State<AnimationCanvas> createState() => _AnimationCanvasState();
}

final class _AnimationCanvasState extends State<AnimationCanvas>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: widget.composition.duration,
    );
    _applyPlaybackCommand();
  }

  @override
  void didUpdateWidget(covariant AnimationCanvas oldWidget) {
    super.didUpdateWidget(oldWidget);
    final compositionChanged = !identical(
      oldWidget.composition,
      widget.composition,
    );
    if (compositionChanged) {
      _controller.duration = widget.composition.duration;
    }
    if (compositionChanged ||
        oldWidget.playbackCommand != widget.playbackCommand) {
      _applyPlaybackCommand();
    }
  }

  void _applyPlaybackCommand() {
    switch (widget.playbackMode) {
      case PlaybackMode.once:
        _controller
          ..stop()
          ..value = 0
          ..forward();
      case PlaybackMode.loop:
        _controller
          ..stop()
          ..value = 0
          ..repeat();
      case PlaybackMode.stopped:
        _controller
          ..stop()
          ..value = 0;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Lottie(
        composition: widget.composition,
        controller: _controller,
        animate: false,
        repeat: false,
        fit: BoxFit.contain,
      ),
    );
  }
}
