import 'dart:async';

import 'package:cross_file/cross_file.dart';
import 'package:desktop_drop/desktop_drop.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'viewer_controller.dart';
import 'viewer_state.dart';
import 'widgets/animation_canvas.dart';
import 'widgets/empty_state.dart';
import 'widgets/playback_controls.dart';

final class ViewerScreen extends ConsumerWidget {
  const ViewerScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(viewerControllerProvider);
    final controller = ref.read(viewerControllerProvider.notifier);

    return DropTarget(
      onDragEntered: (_) => controller.setDragActive(true),
      onDragExited: (_) => controller.setDragActive(false),
      onDragDone: (details) {
        unawaited(controller.openDroppedFiles(List<XFile>.from(details.files)));
      },
      child: Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              _Toolbar(state: state, onOpen: controller.chooseFile),
              Expanded(child: _ViewerSurface(state: state)),
              if (state.errorMessage case final message?)
                _ErrorBanner(
                  message: message,
                  onDismiss: controller.dismissError,
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
                child: PlaybackControls(
                  enabled: state.canControlPlayback,
                  mode: state.playbackMode,
                  onPlayOnce: controller.playOnce,
                  onLoop: controller.playLoop,
                  onStop: controller.stop,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

final class _Toolbar extends StatelessWidget {
  const _Toolbar({required this.state, required this.onOpen});

  final ViewerState state;
  final Future<void> Function() onOpen;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 12),
      child: Row(
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.primaryContainer,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Padding(
              padding: EdgeInsets.all(10),
              child: Icon(Icons.motion_photos_on_rounded),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'LottieProbe',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                Text(
                  state.animation?.name ?? 'Nenhum arquivo aberto',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 16),
          FilledButton.icon(
            onPressed: state.isLoading ? null : () => unawaited(onOpen()),
            icon: const Icon(Icons.folder_open_rounded),
            label: const Text('Abrir'),
          ),
        ],
      ),
    );
  }
}

final class _ViewerSurface extends StatelessWidget {
  const _ViewerSurface({required this.state});

  final ViewerState state;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
      child: AnimatedContainer(
        key: const Key('viewer-drop-surface'),
        duration: const Duration(milliseconds: 140),
        decoration: BoxDecoration(
          color: colors.surfaceContainerLow,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: state.isDragActive ? colors.primary : colors.outlineVariant,
            width: state.isDragActive ? 2.5 : 1,
          ),
          boxShadow: state.isDragActive
              ? [
                  BoxShadow(
                    color: colors.primary.withValues(alpha: 0.18),
                    blurRadius: 28,
                  ),
                ]
              : null,
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (state.animation case final animation?)
              Padding(
                padding: const EdgeInsets.all(20),
                child: AnimationCanvas(
                  composition: animation.composition,
                  playbackMode: state.playbackMode,
                  playbackCommand: state.playbackCommand,
                ),
              )
            else
              EmptyState(isDragActive: state.isDragActive),
            if (state.isDragActive && state.animation != null)
              ColoredBox(
                color: colors.surface.withValues(alpha: 0.88),
                child: const EmptyState(isDragActive: true),
              ),
            if (state.isLoading)
              ColoredBox(
                color: colors.surface.withValues(alpha: 0.72),
                child: const Center(
                  child: CircularProgressIndicator(
                    semanticsLabel: 'Carregando animação',
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

final class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message, required this.onDismiss});

  final String message;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      liveRegion: true,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
        child: Material(
          color: colors.errorContainer,
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.only(left: 16),
            child: Row(
              children: [
                Icon(
                  Icons.error_outline_rounded,
                  color: colors.onErrorContainer,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    message,
                    style: TextStyle(color: colors.onErrorContainer),
                  ),
                ),
                IconButton(
                  onPressed: onDismiss,
                  tooltip: 'Fechar erro',
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
