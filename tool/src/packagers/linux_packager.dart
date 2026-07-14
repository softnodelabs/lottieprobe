import 'dart:io';

import '../package_context.dart';
import '../package_models.dart';
import '../platform_packager.dart';

String normalizeLinuxArchitecture(String machine) =>
    switch (machine.trim().toLowerCase()) {
      'x86_64' || 'amd64' => 'x64',
      'aarch64' || 'arm64' => 'arm64',
      final value => throw PackageFailure(
        'Unsupported Linux architecture "$value".',
      ),
    };

final class LinuxPackager implements PlatformPackager {
  @override
  PackageTarget get target => PackageTarget.linux;

  @override
  Iterable<String> get prerequisites => const ['flutter', 'uname', 'cp', 'tar'];

  @override
  String get missingToolInstallationHint =>
      'Install Flutter Linux desktop prerequisites, coreutils, and tar.';

  @override
  Future<List<String>> package(
    PackageContext context,
    AppVersion version,
  ) async {
    final machine = await context.run('uname', const ['-m']);
    final architecture = normalizeLinuxArchitecture(machine.stdout);
    final bundle = Directory(
      _join(context.path('build', 'linux', architecture, 'release'), 'bundle'),
    );
    final output = Directory(context.path('dist', 'linux'));
    final stage = Directory(context.path('build', 'release_package', 'linux'));
    final stagedBundle = Directory(_join(stage.path, 'LottieProbe'));
    final archive = File(
      _join(
        output.path,
        'LottieProbe-${version.artifact}-linux-$architecture.tar.gz',
      ),
    );

    await context.run('flutter', const ['build', 'linux', '--release']);
    await context.requireDirectory(bundle);
    await context.resetDirectory(output);
    await context.resetDirectory(stage);
    await stagedBundle.create(recursive: true);

    try {
      await context.run('cp', [
        '-a',
        _join(bundle.path, '.'),
        stagedBundle.path,
      ]);
      await context.run('tar', [
        '-czf',
        archive.path,
        '-C',
        stage.path,
        'LottieProbe',
      ]);
      final listing = await context.run('tar', ['-tzf', archive.path]);
      final entries = listing.stdout
          .split(RegExp(r'\r?\n'))
          .map((entry) => entry.trim().replaceFirst(RegExp(r'^\./'), ''));
      if (!entries.contains('LottieProbe/lottieprobe')) {
        throw const PackageFailure(
          'Linux archive is missing LottieProbe/lottieprobe.',
        );
      }
      await context.requireFile(archive);
      return [archive.path];
    } finally {
      await context.removeDirectory(stage);
    }
  }
}

String _join(String first, String second) =>
    [first, second].join(Platform.pathSeparator);
