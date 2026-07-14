import 'package:flutter_test/flutter_test.dart';

import '../../tool/src/package_models.dart';

void main() {
  group('PackageTarget', () {
    test('parses every supported CLI and host value', () {
      expect(PackageTarget.parse('macos'), PackageTarget.macos);
      expect(PackageTarget.parse('windows'), PackageTarget.windows);
      expect(PackageTarget.parse('linux'), PackageTarget.linux);
      expect(PackageTarget.fromHost('macos'), PackageTarget.macos);
      expect(PackageTarget.fromHost('windows'), PackageTarget.windows);
      expect(PackageTarget.fromHost('linux'), PackageTarget.linux);
    });

    test('rejects unsupported CLI and host values', () {
      expect(
        () => PackageTarget.parse('android'),
        throwsA(
          isA<PackageFailure>().having(
            (error) => error.message,
            'message',
            'Unsupported platform "android".',
          ),
        ),
      );
      expect(
        () => PackageTarget.fromHost('freebsd'),
        throwsA(
          isA<PackageFailure>().having(
            (error) => error.message,
            'message',
            'Unsupported host platform "freebsd".',
          ),
        ),
      );
    });
  });

  group('AppVersion', () {
    test('preserves Flutter version and maps it to MSIX', () {
      final version = AppVersion.fromPubspec('version: 1.0.0+1\n');

      expect(version.artifact, '1.0.0+1');
      expect(version.msix, '1.0.0.1');
    });

    test('maps a missing build number to MSIX revision zero', () {
      final version = AppVersion.fromPubspec('version: 2.3.4\n');

      expect(version.artifact, '2.3.4');
      expect(version.msix, '2.3.4.0');
    });

    test('allows a trailing pubspec comment', () {
      final version = AppVersion.fromPubspec('version: 3.2.1+9 # release\n');

      expect(version.artifact, '3.2.1+9');
      expect(version.msix, '3.2.1.9');
    });

    test('rejects a missing version field', () {
      expect(
        () => AppVersion.fromPubspec('name: lottieprobe\n'),
        throwsA(
          isA<PackageFailure>().having(
            (error) => error.message,
            'message',
            'pubspec.yaml has no version field.',
          ),
        ),
      );
    });

    test('rejects prerelease and nonnumeric versions', () {
      for (final value in ['1.0.0-beta+1', 'one.0.0+1']) {
        expect(
          () => AppVersion.fromPubspec('version: $value\n'),
          throwsA(isA<PackageFailure>()),
        );
      }
    });

    test('rejects MSIX components over 65535', () {
      expect(
        () => AppVersion.fromPubspec('version: 1.0.0+65536\n'),
        throwsA(
          isA<PackageFailure>().having(
            (error) => error.message,
            'message',
            'MSIX version components must be between 0 and 65535.',
          ),
        ),
      );
    });
  });
}
