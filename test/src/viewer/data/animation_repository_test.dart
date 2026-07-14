import 'dart:convert';
import 'dart:typed_data';

import 'package:cross_file/cross_file.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lottieprobe/src/viewer/data/animation_file_service.dart';
import 'package:lottieprobe/src/viewer/data/animation_repository.dart';
import 'package:lottieprobe/src/viewer/domain/animation_failure.dart';

import '../../../helpers/lottie_fixtures.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('JSON and file validation', () {
    test('loads valid JSON and preserves its filename', () async {
      final bytes = lottieJsonBytes(width: 240, height: 160);
      final repository = _repository(bytes);

      final loaded = await repository.load(_file('sample.json', bytes));

      expect(loaded.name, 'sample.json');
      expect(loaded.composition.bounds.width, 240);
      expect(loaded.composition.bounds.height, 160);
    });

    test('loads an embedded data URI image in JSON', () async {
      final bytes = lottieJsonBytes(
        assets: [
          {
            'id': 'image_0',
            'w': 1,
            'h': 1,
            'u': '',
            'p': 'data:image/png;base64,${base64Encode(transparentPixelPng)}',
            'e': 1,
          },
        ],
      );

      final loaded = await _repository(
        bytes,
      ).load(_file('embedded-image.json', bytes));

      expect(loaded.composition.hasImages, isTrue);
      expect(loaded.composition.images['image_0']?.loadedImage, isNotNull);
    });

    test('accepts a case-insensitive JSON extension', () async {
      final bytes = lottieJsonBytes();

      final loaded = await _repository(bytes).load(_file('sample.JSON', bytes));

      expect(loaded.name, 'sample.JSON');
    });

    test('rejects an unsupported extension before reading bytes', () async {
      final files = _FakeAnimationFileService(lottieJsonBytes());
      final repository = DefaultAnimationRepository(files);

      await expectLater(
        repository.load(_file('sample.txt', files.bytes)),
        throwsA(isA<AnimationFailure>()),
      );
      expect(files.readCount, 0);
    });

    test('rejects an empty file before reading bytes', () async {
      final files = _FakeAnimationFileService(Uint8List(0));

      await expectLater(
        DefaultAnimationRepository(
          files,
        ).load(_file('empty.json', files.bytes)),
        throwsA(isA<AnimationFailure>()),
      );
      expect(files.readCount, 0);
    });

    test('allows the exact size limit', () async {
      final bytes = lottieJsonBytes();
      final files = _FakeAnimationFileService(
        bytes,
        reportedLength: maxAnimationFileSize,
      );

      final loaded = await DefaultAnimationRepository(
        files,
      ).load(_file('limit.json', bytes));

      expect(loaded.composition.bounds.width, 100);
      expect(files.readCount, 1);
    });

    test('rejects a byte over the size limit before reading bytes', () async {
      final files = _FakeAnimationFileService(
        lottieJsonBytes(),
        reportedLength: maxAnimationFileSize + 1,
      );

      await expectLater(
        DefaultAnimationRepository(
          files,
        ).load(_file('large.json', files.bytes)),
        throwsA(isA<AnimationFailure>()),
      );
      expect(files.readCount, 0);
    });

    test('rejects malformed UTF-8', () async {
      final bytes = Uint8List.fromList(const [0xc3, 0x28]);

      await expectLater(
        _repository(bytes).load(_file('broken.json', bytes)),
        throwsA(isA<AnimationFailure>()),
      );
    });

    test('rejects malformed JSON', () async {
      final bytes = Uint8List.fromList(utf8.encode('{not json}'));

      await expectLater(
        _repository(bytes).load(_file('broken.json', bytes)),
        throwsA(isA<AnimationFailure>()),
      );
    });

    test('rejects JSON that is not an object', () async {
      final bytes = Uint8List.fromList(utf8.encode('[]'));

      await expectLater(
        _repository(bytes).load(_file('array.json', bytes)),
        throwsA(isA<AnimationFailure>()),
      );
    });

    test('rejects an unsupported Lottie composition', () async {
      final bytes = Uint8List.fromList(utf8.encode('{}'));

      await expectLater(
        _repository(bytes).load(_file('empty-object.json', bytes)),
        throwsA(isA<AnimationFailure>()),
      );
    });
  });

  group('dotLottie decoding', () {
    test('selects the active animation in a v1 package', () async {
      final bytes = dotLottieBytes(
        version: 1,
        animations: {
          'first': lottieJsonBytes(width: 100),
          'chosen': lottieJsonBytes(width: 220),
        },
        defaultAnimationId: 'chosen',
      );

      final loaded = await _repository(
        bytes,
      ).load(_file('package.LOTTIE', bytes));

      expect(loaded.composition.bounds.width, 220);
    });

    test('selects the initial animation in a v2 package', () async {
      final bytes = dotLottieBytes(
        version: 2,
        animations: {
          'first': lottieJsonBytes(width: 100),
          'chosen': lottieJsonBytes(width: 230),
        },
        defaultAnimationId: 'chosen',
      );

      final loaded = await _repository(
        bytes,
      ).load(_file('package.lottie', bytes));

      expect(loaded.composition.bounds.width, 230);
    });

    for (final version in [1, 2]) {
      test('v$version falls back to the first manifest animation', () async {
        final bytes = dotLottieBytes(
          version: version,
          animations: {
            'first': lottieJsonBytes(width: 140),
            'second': lottieJsonBytes(width: 260),
          },
        );

        final loaded = await _repository(
          bytes,
        ).load(_file('package.lottie', bytes));

        expect(loaded.composition.bounds.width, 140);
      });
    }

    test('rejects a declared default absent from the manifest', () async {
      final bytes = dotLottieBytes(
        version: 2,
        animations: {'first': lottieJsonBytes()},
        defaultAnimationId: 'missing',
      );

      await expectLater(
        _repository(bytes).load(_file('package.lottie', bytes)),
        throwsA(isA<AnimationFailure>()),
      );
    });

    test('rejects a selected animation missing from the archive', () async {
      final manifest = {
        'version': '2.0',
        'animations': [
          {'id': 'missing'},
        ],
        'initial': {'animation': 'missing'},
      };
      final bytes = zipBytes({
        'manifest.json': utf8.encode(jsonEncode(manifest)),
      });

      await expectLater(
        _repository(bytes).load(_file('package.lottie', bytes)),
        throwsA(isA<AnimationFailure>()),
      );
    });

    test('loads a packaged image asset', () async {
      final bytes = dotLottieBytes(
        version: 2,
        animations: {
          'image': lottieJsonBytes(
            assets: const [
              {
                'id': 'image_0',
                'w': 1,
                'h': 1,
                'u': 'i/',
                'p': 'pixel.png',
                'e': 0,
              },
            ],
          ),
        },
        defaultAnimationId: 'image',
        extraEntries: {'i/pixel.png': transparentPixelPng},
      );

      final loaded = await _repository(
        bytes,
      ).load(_file('image.lottie', bytes));

      expect(loaded.composition.hasImages, isTrue);
      expect(loaded.composition.images['image_0']?.loadedImage, isNotNull);
    });

    test('rejects non-ZIP and truncated ZIP input', () async {
      final nonZip = lottieJsonBytes();
      final truncated = Uint8List.fromList(const [0x50, 0x4b, 0x03, 0x04]);

      await expectLater(
        _repository(nonZip).load(_file('not-zip.lottie', nonZip)),
        throwsA(isA<AnimationFailure>()),
      );
      await expectLater(
        _repository(truncated).load(_file('truncated.lottie', truncated)),
        throwsA(isA<AnimationFailure>()),
      );
    });

    test('rejects a missing or invalid manifest', () async {
      final missing = zipBytes({'a/main.json': lottieJsonBytes()});
      final invalid = zipBytes({
        'manifest.json': utf8.encode('[]'),
        'a/main.json': lottieJsonBytes(),
      });

      await expectLater(
        _repository(missing).load(_file('missing.lottie', missing)),
        throwsA(isA<AnimationFailure>()),
      );
      await expectLater(
        _repository(invalid).load(_file('invalid.lottie', invalid)),
        throwsA(isA<AnimationFailure>()),
      );
    });

    test('rejects empty animations and entries without IDs', () async {
      final empty = dotLottieBytes(version: 2, animations: const {});
      final missingId = dotLottieBytes(
        version: 2,
        animations: const {},
        manifestOverride: {
          'version': '2.0',
          'animations': [<String, Object?>{}],
        },
      );

      await expectLater(
        _repository(empty).load(_file('empty.lottie', empty)),
        throwsA(isA<AnimationFailure>()),
      );
      await expectLater(
        _repository(missingId).load(_file('missing-id.lottie', missingId)),
        throwsA(isA<AnimationFailure>()),
      );
    });

    test('rejects unsupported manifest versions', () async {
      final bytes = dotLottieBytes(
        version: 2,
        animations: {'main': lottieJsonBytes()},
        manifestOverride: {
          'version': '3.0',
          'animations': [
            {'id': 'main'},
          ],
        },
      );

      await expectLater(
        _repository(bytes).load(_file('future.lottie', bytes)),
        throwsA(isA<AnimationFailure>()),
      );
    });

    test('rejects malformed selected animation JSON', () async {
      final bytes = dotLottieBytes(
        version: 1,
        animations: {'broken': Uint8List.fromList(utf8.encode('{broken}'))},
      );

      await expectLater(
        _repository(bytes).load(_file('broken.lottie', bytes)),
        throwsA(isA<AnimationFailure>()),
      );
    });
  });
}

DefaultAnimationRepository _repository(Uint8List bytes) =>
    DefaultAnimationRepository(_FakeAnimationFileService(bytes));

XFile _file(String name, Uint8List bytes) =>
    XFile.fromData(bytes, path: '/tmp/$name');

final class _FakeAnimationFileService implements AnimationFileService {
  _FakeAnimationFileService(this.bytes, {this.reportedLength});

  final Uint8List bytes;
  final int? reportedLength;
  int readCount = 0;

  @override
  Future<int> length(XFile file) async => reportedLength ?? bytes.length;

  @override
  Future<XFile?> pickAnimation() async => null;

  @override
  Future<Uint8List> readBytes(XFile file) async {
    readCount += 1;
    return bytes;
  }

  @override
  Future<T> withReadAccess<T>(XFile file, Future<T> Function() action) =>
      action();
}
