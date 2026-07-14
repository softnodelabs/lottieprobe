import '../domain/loaded_animation.dart';
import '../domain/playback_mode.dart';

final class ViewerState {
  const ViewerState({
    this.animation,
    this.isLoading = false,
    this.isDragActive = false,
    this.playbackMode = PlaybackMode.stopped,
    this.playbackCommand = 0,
    this.errorMessage,
  });

  static const _unset = Object();

  final LoadedAnimation? animation;
  final bool isLoading;
  final bool isDragActive;
  final PlaybackMode playbackMode;
  final int playbackCommand;
  final String? errorMessage;

  bool get canControlPlayback => animation != null && !isLoading;

  ViewerState copyWith({
    Object? animation = _unset,
    bool? isLoading,
    bool? isDragActive,
    PlaybackMode? playbackMode,
    int? playbackCommand,
    Object? errorMessage = _unset,
  }) {
    return ViewerState(
      animation: identical(animation, _unset)
          ? this.animation
          : animation as LoadedAnimation?,
      isLoading: isLoading ?? this.isLoading,
      isDragActive: isDragActive ?? this.isDragActive,
      playbackMode: playbackMode ?? this.playbackMode,
      playbackCommand: playbackCommand ?? this.playbackCommand,
      errorMessage: identical(errorMessage, _unset)
          ? this.errorMessage
          : errorMessage as String?,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is ViewerState &&
            other.animation == animation &&
            other.isLoading == isLoading &&
            other.isDragActive == isDragActive &&
            other.playbackMode == playbackMode &&
            other.playbackCommand == playbackCommand &&
            other.errorMessage == errorMessage;
  }

  @override
  int get hashCode => Object.hash(
    animation,
    isLoading,
    isDragActive,
    playbackMode,
    playbackCommand,
    errorMessage,
  );
}
