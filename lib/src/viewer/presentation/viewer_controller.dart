import 'package:cross_file/cross_file.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/animation_file_service.dart';
import '../data/animation_repository.dart';
import '../domain/animation_failure.dart';
import '../domain/playback_mode.dart';
import 'viewer_state.dart';

final animationFileServiceProvider = Provider<AnimationFileService>(
  (ref) => DesktopAnimationFileService(),
);

final animationRepositoryProvider = Provider<AnimationRepository>(
  (ref) => DefaultAnimationRepository(ref.watch(animationFileServiceProvider)),
);

final viewerControllerProvider =
    NotifierProvider<ViewerController, ViewerState>(ViewerController.new);

final class ViewerController extends Notifier<ViewerState> {
  int _requestId = 0;

  @override
  ViewerState build() => const ViewerState();

  Future<void> chooseFile() async {
    try {
      final file = await ref.read(animationFileServiceProvider).pickAnimation();
      if (file != null) {
        await openFile(file);
      }
    } on AnimationFailure catch (failure) {
      _publishSelectionFailure(failure);
    } catch (error) {
      _logUnexpected(error);
      _publishSelectionFailure(
        const AnimationFailure('Não foi possível abrir o arquivo.'),
      );
    }
  }

  Future<void> openDroppedFiles(List<XFile> files) async {
    if (files.isEmpty) {
      return;
    }
    final file = files.first;
    try {
      await ref
          .read(animationFileServiceProvider)
          .withReadAccess(file, () => openFile(file));
    } on AnimationFailure catch (failure) {
      _publishSelectionFailure(failure);
    } catch (error) {
      _logUnexpected(error);
      _publishSelectionFailure(
        const AnimationFailure('Não foi possível acessar o arquivo arrastado.'),
      );
    }
  }

  Future<void> openFile(XFile file) async {
    final requestId = ++_requestId;
    state = state.copyWith(
      isLoading: true,
      isDragActive: false,
      errorMessage: null,
    );

    try {
      final animation = await ref.read(animationRepositoryProvider).load(file);
      if (requestId != _requestId) {
        return;
      }
      state = state.copyWith(
        animation: animation,
        isLoading: false,
        playbackMode: PlaybackMode.once,
        playbackCommand: state.playbackCommand + 1,
        errorMessage: null,
      );
    } on AnimationFailure catch (failure) {
      if (requestId != _requestId) {
        return;
      }
      _logFailure(failure);
      state = state.copyWith(isLoading: false, errorMessage: failure.message);
    } catch (error) {
      if (requestId != _requestId) {
        return;
      }
      _logUnexpected(error);
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Não foi possível carregar a animação.',
      );
    }
  }

  void setDragActive(bool active) {
    if (state.isDragActive != active) {
      state = state.copyWith(isDragActive: active);
    }
  }

  void dismissError() {
    if (state.errorMessage != null) {
      state = state.copyWith(errorMessage: null);
    }
  }

  void playOnce() => _sendPlaybackCommand(PlaybackMode.once);

  void playLoop() => _sendPlaybackCommand(PlaybackMode.loop);

  void stop() => _sendPlaybackCommand(PlaybackMode.stopped);

  void _sendPlaybackCommand(PlaybackMode mode) {
    if (!state.canControlPlayback) {
      return;
    }
    state = state.copyWith(
      playbackMode: mode,
      playbackCommand: state.playbackCommand + 1,
    );
  }

  void _publishSelectionFailure(AnimationFailure failure) {
    _logFailure(failure);
    state = state.copyWith(errorMessage: failure.message);
  }

  void _logFailure(AnimationFailure failure) {
    if (failure.cause != null) {
      _logUnexpected(failure.cause!);
    }
  }

  void _logUnexpected(Object error) {
    if (kDebugMode) {
      debugPrint('LottieProbe: $error');
    }
  }
}
