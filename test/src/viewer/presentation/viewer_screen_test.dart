import 'dart:async';
import 'dart:typed_data';

import 'package:cross_file/cross_file.dart';
import 'package:desktop_drop/desktop_drop.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lottie/lottie.dart';
import 'package:lottieprobe/src/viewer/data/animation_file_service.dart';
import 'package:lottieprobe/src/viewer/data/animation_repository.dart';
import 'package:lottieprobe/src/viewer/domain/animation_failure.dart';
import 'package:lottieprobe/src/viewer/domain/loaded_animation.dart';
import 'package:lottieprobe/src/viewer/domain/playback_mode.dart';
import 'package:lottieprobe/src/viewer/presentation/viewer_controller.dart';
import 'package:lottieprobe/src/viewer/presentation/viewer_screen.dart';
import 'package:lottieprobe/src/viewer/presentation/widgets/animation_canvas.dart';

import '../../../helpers/lottie_fixtures.dart';

void main() {
  testWidgets('shows the accessible empty viewer and disabled controls', (
    tester,
  ) async {
    final harness = _ScreenHarness();
    addTearDown(harness.dispose);

    await tester.pumpWidget(harness.widget);

    expect(find.text('LottieProbe'), findsOneWidget);
    expect(find.text('Nenhum arquivo aberto'), findsOneWidget);
    expect(find.textContaining('Arraste uma animação'), findsOneWidget);
    expect(find.textContaining('.json e .lottie'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Abrir'), findsOneWidget);
    expect(_button(tester, '1×').onPressed, isNull);
    expect(_button(tester, 'Loop').onPressed, isNull);
    expect(_button(tester, 'Parar').onPressed, isNull);
  });

  testWidgets('open action loads a file and enables playback', (tester) async {
    final file = _file('picked.json');
    final harness = _ScreenHarness(
      pickedFile: file,
      onLoad: (_) async => _loaded('picked.json'),
    );
    addTearDown(harness.dispose);
    await tester.pumpWidget(harness.widget);

    await tester.tap(find.widgetWithText(FilledButton, 'Abrir'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));

    expect(find.text('picked.json'), findsOneWidget);
    expect(find.byType(AnimationCanvas), findsOneWidget);
    expect(_button(tester, '1×').onPressed, isNotNull);

    await tester.tap(find.text('Loop'));
    await tester.pump();
    expect(harness.state.playbackMode, PlaybackMode.loop);
  });

  testWidgets('drop callbacks highlight and load only the first item', (
    tester,
  ) async {
    final harness = _ScreenHarness();
    addTearDown(harness.dispose);
    await tester.pumpWidget(harness.widget);
    final target = tester.widget<DropTarget>(find.byType(DropTarget));
    final details = DropEventDetails(
      localPosition: Offset.zero,
      globalPosition: Offset.zero,
    );

    target.onDragEntered!(details);
    await tester.pump();
    expect(harness.state.isDragActive, isTrue);
    expect(find.text('Solte para abrir'), findsOneWidget);

    target.onDragExited!(details);
    await tester.pump();
    expect(harness.state.isDragActive, isFalse);

    final first = DropItemFile.fromData(
      Uint8List.fromList(const [1]),
      path: '/tmp/first.json',
    );
    final second = DropItemFile.fromData(
      Uint8List.fromList(const [2]),
      path: '/tmp/second.json',
    );
    target.onDragDone!(
      DropDoneDetails(
        files: [first, second],
        localPosition: Offset.zero,
        globalPosition: Offset.zero,
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));

    expect(harness.repository.openedFiles, [same(first)]);
    expect(find.text('first.json'), findsOneWidget);
  });

  testWidgets('loading overlays current content and disables actions', (
    tester,
  ) async {
    final pending = Completer<LoadedAnimation>();
    final harness = _ScreenHarness(onLoad: (_) => pending.future);
    addTearDown(harness.dispose);
    await tester.pumpWidget(harness.widget);

    final request = harness.controller.openFile(_file('slow.json'));
    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(_button(tester, 'Abrir').onPressed, isNull);
    expect(_button(tester, 'Loop').onPressed, isNull);

    pending.complete(_loaded('slow.json'));
    await request;
    await tester.pump();
  });

  testWidgets('error is dismissible while the last animation remains visible', (
    tester,
  ) async {
    final harness = _ScreenHarness();
    addTearDown(harness.dispose);
    await tester.pumpWidget(harness.widget);
    await harness.controller.openFile(_file('valid.json'));
    harness.repository.onLoad = (_) async =>
        throw const AnimationFailure('Este arquivo está inválido.');
    await harness.controller.openFile(_file('broken.json'));
    await tester.pump();

    expect(find.byType(AnimationCanvas), findsOneWidget);
    expect(find.text('valid.json'), findsOneWidget);
    expect(find.text('Este arquivo está inválido.'), findsOneWidget);

    await tester.tap(find.byTooltip('Fechar erro'));
    await tester.pump();
    expect(find.text('Este arquivo está inválido.'), findsNothing);
  });
}

FilledButton _button(WidgetTester tester, String label) =>
    tester.widget<FilledButton>(find.widgetWithText(FilledButton, label));

final class _ScreenHarness {
  factory _ScreenHarness({
    XFile? pickedFile,
    Future<LoadedAnimation> Function(XFile)? onLoad,
  }) {
    final files = _FakeFileService(pickedFile);
    final repository = _FakeRepository(
      onLoad ?? ((file) async => _loaded(file.name)),
    );
    final container = ProviderContainer(
      overrides: [
        animationFileServiceProvider.overrideWithValue(files),
        animationRepositoryProvider.overrideWithValue(repository),
      ],
    );
    return _ScreenHarness._(files, repository, container);
  }

  _ScreenHarness._(this.files, this.repository, this.container);

  final _FakeFileService files;
  final _FakeRepository repository;
  final ProviderContainer container;

  ViewerController get controller =>
      container.read(viewerControllerProvider.notifier);

  dynamic get state => container.read(viewerControllerProvider);

  Widget get widget => UncontrolledProviderScope(
    container: container,
    child: const MaterialApp(home: ViewerScreen()),
  );

  void dispose() => container.dispose();
}

final class _FakeFileService implements AnimationFileService {
  _FakeFileService(this.pickedFile);

  final XFile? pickedFile;

  @override
  Future<int> length(XFile file) async => 1;

  @override
  Future<XFile?> pickAnimation() async => pickedFile;

  @override
  Future<Uint8List> readBytes(XFile file) async => Uint8List(1);

  @override
  Future<T> withReadAccess<T>(XFile file, Future<T> Function() action) =>
      action();
}

final class _FakeRepository implements AnimationRepository {
  _FakeRepository(this.onLoad);

  Future<LoadedAnimation> Function(XFile) onLoad;
  final openedFiles = <XFile>[];

  @override
  Future<LoadedAnimation> load(XFile file) {
    openedFiles.add(file);
    return onLoad(file);
  }
}

XFile _file(String name) =>
    XFile.fromData(Uint8List.fromList(const [1]), path: '/tmp/$name');

LoadedAnimation _loaded(String name) => LoadedAnimation(
  name: name,
  composition: LottieComposition.parseJsonBytes(lottieJsonBytes()),
);
