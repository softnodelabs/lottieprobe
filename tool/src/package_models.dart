enum PackageTarget {
  macos('macos'),
  windows('windows'),
  linux('linux');

  const PackageTarget(this.cliName);

  final String cliName;

  static PackageTarget parse(String value) => switch (value) {
    'macos' => macos,
    'windows' => windows,
    'linux' => linux,
    _ => throw PackageFailure('Unsupported platform "$value".'),
  };

  static PackageTarget fromHost(String host) => switch (host) {
    'macos' => macos,
    'windows' => windows,
    'linux' => linux,
    _ => throw PackageFailure('Unsupported host platform "$host".'),
  };
}

final class AppVersion {
  const AppVersion({required this.artifact, required this.msix});

  final String artifact;
  final String msix;

  static final RegExp _pubspecVersion = RegExp(
    r'^\s*version:\s*([^\s#]+)\s*(?:#.*)?$',
    multiLine: true,
  );
  static final RegExp _flutterVersion = RegExp(
    r'^(\d+)\.(\d+)\.(\d+)(?:\+(\d+))?$',
  );

  factory AppVersion.fromPubspec(String source) {
    final versionLine = _pubspecVersion.firstMatch(source);
    if (versionLine == null) {
      throw const PackageFailure('pubspec.yaml has no version field.');
    }

    final artifact = versionLine.group(1)!;
    final parts = _flutterVersion.firstMatch(artifact);
    if (parts == null) {
      throw PackageFailure(
        'Version "$artifact" must use major.minor.patch[+build].',
      );
    }

    final numbers = <int>[
      for (var index = 1; index <= 4; index++)
        int.parse(parts.group(index) ?? '0'),
    ];
    if (numbers.any((component) => component > 65535)) {
      throw const PackageFailure(
        'MSIX version components must be between 0 and 65535.',
      );
    }

    return AppVersion(artifact: artifact, msix: numbers.join('.'));
  }
}

final class PackageFailure implements Exception {
  const PackageFailure(this.message);

  final String message;

  @override
  String toString() => message;
}
