import 'dart:async';
import 'dart:typed_data';

import 'package:cross_file/cross_file.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lottie/lottie.dart';
import 'package:lottieprobe/src/viewer/data/animation_file_service.dart';
import 'package:lottieprobe/src/viewer/data/animation_repository.dart';
import 'package:lottieprobe/src/viewer/domain/animation_failure.dart';
import 'package:lottieprobe/src/viewer/domain/loaded_animation.dart';
import 'package:lottieprobe/src/viewer/domain/playback_mode.dart';
import 'package:lottieprobe/src/viewer/presentation/viewer_controller.dart';
import 'package:lottieprobe/src/viewer/presentation/viewer_state.dart';

import '../../../helpers/lottie_fixtures.dart';

void main() {
  group('ViewerController', () {
    test(
      'starts empty and picker cancellation leaves state unchanged',
      () async {
        final harness = _Harness(pickedFile: null);
        addTearDown(harness.dispose);

        final initial = harness.state;
        await harness.controller.chooseFile();

        expect(harness.state.animation, isNull);
        expect(harness.state.isLoading, isFalse);
        expect(harness.state.errorMessage, isNull);
        expect(harness.state.playbackCommand, initial.playbackCommand);
        expect(harness.repository.openedFiles, isEmpty);
      },
    );

    test('picker success loads and starts the animation once', () async {
      final file = _file('picked.json');
      final loaded = _loaded('picked.json', width: 210);
      final harness = _Harness(pickedFile: file, onLoad: (_) async => loaded);
      addTearDown(harness.dispose);

      await harness.controller.chooseFile();

      expect(harness.repository.openedFiles, [same(file)]);
      expect(harness.state.animation, same(loaded));
      expect(harness.state.playbackMode, PlaybackMode.once);
      expect(harness.state.playbackCommand, 1);
      expect(harness.state.isLoading, isFalse);
    });

    test('drop processes only the first file', () async {
      final first = _file('first.json');
      final second = _file('second.json');
      final harness = _Harness(onLoad: (file) async => _loaded(file.name));
      addTearDown(harness.dispose);

      await harness.controller.openDroppedFiles([first, second]);
      await harness.controller.openDroppedFiles(const []);

      expect(harness.repository.openedFiles, [same(first)]);
      expect(harness.state.animation?.name, 'first.json');
    });

    test(
      'loading retains the current animation and disables controls',
      () async {
        final pending = Completer<LoadedAnimation>();
        final previous = _loaded('previous.json');
        final harness = _Harness(onLoad: (_) async => previous);
        addTearDown(harness.dispose);
        await harness.controller.openFile(_file('previous.json'));
        harness.repository.onLoad = (_) => pending.future;

        final request = harness.controller.openFile(_file('next.json'));

        expect(harness.state.animation, same(previous));
        expect(harness.state.isLoading, isTrue);
        expect(harness.state.canControlPlayback, isFalse);

        pending.complete(_loaded('next.json'));
        await request;
      },
    );

    test(
      'a failure retains the previous animation and can be dismissed',
      () async {
        final previous = _loaded('previous.json');
        final harness = _Harness(onLoad: (_) async => previous);
        addTearDown(harness.dispose);
        await harness.controller.openFile(_file('previous.json'));
        harness.repository.onLoad = (_) async =>
            throw const AnimationFailure('Arquivo de teste inválido.');

        await harness.controller.openFile(_file('broken.json'));

        expect(harness.state.animation, same(previous));
        expect(harness.state.errorMessage, 'Arquivo de teste inválido.');
        expect(harness.state.isLoading, isFalse);

        harness.controller.dismissError();
        expect(harness.state.errorMessage, isNull);
      },
    );

    test('unexpected failures do not expose exception text', () async {
      final harness = _Harness(
        onLoad: (_) async => throw StateError('secret implementation detail'),
      );
      addTearDown(harness.dispose);

      await harness.controller.openFile(_file('broken.json'));

      expect(harness.state.errorMessage, isNot(contains('secret')));
      expect(harness.state.errorMessage, isNotNull);
    });

    test('a stale success cannot replace a newer success', () async {
      final first = Completer<LoadedAnimation>();
      final second = Completer<LoadedAnimation>();
      final harness = _Harness(
        onLoad: (file) =>
            file.name == 'first.json' ? first.future : second.future,
      );
      addTearDown(harness.dispose);

      final firstRequest = harness.controller.openFile(_file('first.json'));
      final secondRequest = harness.controller.openFile(_file('second.json'));
      final newest = _loaded('second.json');
      second.complete(newest);
      await secondRequest;
      first.complete(_loaded('first.json'));
      await firstRequest;

      expect(harness.state.animation, same(newest));
      expect(harness.state.errorMessage, isNull);
    });

    test('a stale failure cannot add an error after a newer success', () async {
      final first = Completer<LoadedAnimation>();
      final second = Completer<LoadedAnimation>();
      final harness = _Harness(
        onLoad: (file) =>
            file.name == 'first.json' ? first.future : second.future,
      );
      addTearDown(harness.dispose);

      final firstRequest = harness.controller.openFile(_file('first.json'));
      final secondRequest = harness.controller.openFile(_file('second.json'));
      second.complete(_loaded('second.json'));
      await secondRequest;
      first.completeError(const AnimationFailure('Erro antigo.'));
      await firstRequest;

      expect(harness.state.animation?.name, 'second.json');
      expect(harness.state.errorMessage, isNull);
    });

    test('drag state and repeated playback commands remain explicit', () async {
      final harness = _Harness();
      addTearDown(harness.dispose);

      harness.controller.setDragActive(true);
      expect(harness.state.isDragActive, isTrue);
      harness.controller.setDragActive(false);
      expect(harness.state.isDragActive, isFalse);

      harness.controller.playLoop();
      expect(harness.state.playbackCommand, 0);

      await harness.controller.openFile(_file('ready.json'));
      final commandAfterLoad = harness.state.playbackCommand;
      harness.controller.playOnce();
      harness.controller.playOnce();
      expect(harness.state.playbackMode, PlaybackMode.once);
      expect(harness.state.playbackCommand, commandAfterLoad + 2);

      harness.controller.playLoop();
      expect(harness.state.playbackMode, PlaybackMode.loop);
      expect(harness.state.playbackCommand, commandAfterLoad + 3);

      harness.controller.stop();
      expect(harness.state.playbackMode, PlaybackMode.stopped);
      expect(harness.state.playbackCommand, commandAfterLoad + 4);
    });
  });
}

final class _Harness {
  factory _Harness({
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
    return _Harness._(files, repository, container);
  }

  _Harness._(this.files, this.repository, this.container);

  final _FakeFileService files;
  final _FakeRepository repository;
  final ProviderContainer container;

  ViewerController get controller =>
      container.read(viewerControllerProvider.notifier);

  ViewerState get state => container.read(viewerControllerProvider);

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
  final List<XFile> openedFiles = [];

  @override
  Future<LoadedAnimation> load(XFile file) {
    openedFiles.add(file);
    return onLoad(file);
  }
}

XFile _file(String name) =>
    XFile.fromData(Uint8List.fromList(const [1]), path: '/tmp/$name');

LoadedAnimation _loaded(String name, {int width = 100}) => LoadedAnimation(
  name: name,
  composition: LottieComposition.parseJsonBytes(lottieJsonBytes(width: width)),
);
