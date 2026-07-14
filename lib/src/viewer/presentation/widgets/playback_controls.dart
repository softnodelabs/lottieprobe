import 'package:flutter/material.dart';

import '../../domain/playback_mode.dart';

final class PlaybackControls extends StatelessWidget {
  const PlaybackControls({
    super.key,
    required this.enabled,
    required this.mode,
    required this.onPlayOnce,
    required this.onLoop,
    required this.onStop,
  });

  final bool enabled;
  final PlaybackMode mode;
  final VoidCallback onPlayOnce;
  final VoidCallback onLoop;
  final VoidCallback onStop;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: 'Controles de reprodução',
      child: Wrap(
        alignment: WrapAlignment.center,
        spacing: 12,
        runSpacing: 8,
        children: [
          _PlaybackButton(
            icon: Icons.play_arrow_rounded,
            label: '1×',
            selected: mode == PlaybackMode.once,
            onPressed: enabled ? onPlayOnce : null,
          ),
          _PlaybackButton(
            icon: Icons.repeat_rounded,
            label: 'Loop',
            selected: mode == PlaybackMode.loop,
            onPressed: enabled ? onLoop : null,
          ),
          _PlaybackButton(
            icon: Icons.stop_rounded,
            label: 'Parar',
            selected: mode == PlaybackMode.stopped,
            onPressed: enabled ? onStop : null,
          ),
        ],
      ),
    );
  }
}

final class _PlaybackButton extends StatelessWidget {
  const _PlaybackButton({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final style = selected
        ? FilledButton.styleFrom()
        : FilledButton.styleFrom(
            backgroundColor: Theme.of(context).colorScheme.surfaceContainerHigh,
            foregroundColor: Theme.of(context).colorScheme.onSurface,
          );
    return FilledButton.icon(
      onPressed: onPressed,
      style: style,
      icon: Icon(icon),
      label: Text(label),
    );
  }
}
