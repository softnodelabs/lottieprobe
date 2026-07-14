final class AnimationFailure implements Exception {
  const AnimationFailure(this.message, {this.cause});

  final String message;
  final Object? cause;

  @override
  String toString() => message;
}
