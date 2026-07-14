import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lottie/lottie.dart';
import 'package:lottieprobe/src/viewer/domain/playback_mode.dart';
import 'package:lottieprobe/src/viewer/presentation/widgets/animation_canvas.dart';

import '../../../../helpers/lottie_fixtures.dart';

void main() {
  testWidgets('once plays forward and retains the final frame', (tester) async {
    await tester.pumpWidget(_host(mode: PlaybackMode.once, command: 1));
    final controller = _controller(tester);

    expect(controller.value, 0);
    expect(controller.isAnimating, isTrue);

    await tester.pump(const Duration(milliseconds: 500));
    expect(controller.value, closeTo(0.5, 0.05));

    await tester.pump(const Duration(milliseconds: 500));
    expect(controller.value, 1);
    await tester.pump(const Duration(milliseconds: 1));
    expect(controller.isAnimating, isFalse);
  });

  testWidgets('a repeated once command restarts playback', (tester) async {
    await tester.pumpWidget(_host(mode: PlaybackMode.once, command: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(_controller(tester).value, 1);

    await tester.pumpWidget(_host(mode: PlaybackMode.once, command: 2));

    expect(_controller(tester).value, 0);
    expect(_controller(tester).isAnimating, isTrue);
  });

  testWidgets('loop resets and repeats continuously', (tester) async {
    await tester.pumpWidget(_host(mode: PlaybackMode.loop, command: 1));
    final controller = _controller(tester);

    await tester.pump(const Duration(milliseconds: 1250));

    expect(controller.isAnimating, isTrue);
    expect(controller.value, closeTo(0.25, 0.05));
  });

  testWidgets('stop halts playback and resets to frame zero', (tester) async {
    await tester.pumpWidget(_host(mode: PlaybackMode.loop, command: 1));
    await tester.pump(const Duration(milliseconds: 400));
    expect(_controller(tester).value, greaterThan(0));

    await tester.pumpWidget(_host(mode: PlaybackMode.stopped, command: 2));

    expect(_controller(tester).value, 0);
    expect(_controller(tester).isAnimating, isFalse);
  });

  testWidgets(
    'composition replacement updates duration and reapplies command',
    (tester) async {
      final first = LottieComposition.parseJsonBytes(
        lottieJsonBytes(endFrame: 30),
      );
      final second = LottieComposition.parseJsonBytes(
        lottieJsonBytes(endFrame: 60),
      );
      await tester.pumpWidget(
        _host(composition: first, mode: PlaybackMode.once, command: 1),
      );
      await tester.pump(const Duration(milliseconds: 400));

      await tester.pumpWidget(
        _host(composition: second, mode: PlaybackMode.once, command: 1),
      );

      expect(_controller(tester).duration, const Duration(seconds: 2));
      expect(_controller(tester).value, 0);
      expect(_controller(tester).isAnimating, isTrue);
    },
  );

  testWidgets('an unchanged command does not restart playback', (tester) async {
    final composition = LottieComposition.parseJsonBytes(lottieJsonBytes());
    await tester.pumpWidget(
      _host(composition: composition, mode: PlaybackMode.once, command: 1),
    );
    await tester.pump(const Duration(milliseconds: 400));
    final before = _controller(tester).value;

    await tester.pumpWidget(
      _host(
        composition: composition,
        mode: PlaybackMode.once,
        command: 1,
        padding: 12,
      ),
    );

    expect(_controller(tester).value, closeTo(before, 0.01));
  });

  testWidgets('disposes its ticker when removed', (tester) async {
    await tester.pumpWidget(_host(mode: PlaybackMode.loop, command: 1));
    await tester.pump(const Duration(milliseconds: 100));

    await tester.pumpWidget(const MaterialApp(home: SizedBox.shrink()));

    expect(tester.takeException(), isNull);
  });
}

Widget _host({
  LottieComposition? composition,
  required PlaybackMode mode,
  required int command,
  double padding = 0,
}) {
  final resolvedComposition =
      composition ?? LottieComposition.parseJsonBytes(lottieJsonBytes());
  return MaterialApp(
    home: Padding(
      padding: EdgeInsets.all(padding),
      child: SizedBox(
        width: 400,
        height: 300,
        child: AnimationCanvas(
          composition: resolvedComposition,
          playbackMode: mode,
          playbackCommand: command,
        ),
      ),
    ),
  );
}

AnimationController _controller(WidgetTester tester) {
  final lottie = tester.widget<Lottie>(find.byType(Lottie));
  return lottie.controller! as AnimationController;
}
