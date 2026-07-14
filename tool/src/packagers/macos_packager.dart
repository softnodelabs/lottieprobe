import 'dart:io';

import '../package_context.dart';
import '../package_models.dart';
import '../platform_packager.dart';

final class MacosPackager implements PlatformPackager {
  @override
  PackageTarget get target => PackageTarget.macos;

  @override
  Iterable<String> get prerequisites => const [
    'flutter',
    'ditto',
    'ln',
    'hdiutil',
  ];

  @override
  String get missingToolInstallationHint =>
      'Install Flutter with macOS desktop support; native tools are supplied '
      'by macOS.';

  @override
  Future<List<String>> package(
    PackageContext context,
    AppVersion version,
  ) async {
    final sourceApp = Directory(
      _join(
        context.path('build', 'macos', 'Build', 'Products'),
        'Release',
        'LottieProbe.app',
      ),
    );
    final output = Directory(context.path('dist', 'macos'));
    final stage = Directory(context.path('build', 'release_package', 'macos'));
    final outputApp = Directory(_join(output.path, 'LottieProbe.app'));
    final stagedApp = Directory(_join(stage.path, 'LottieProbe.app'));
    final dmg = File(
      _join(output.path, 'LottieProbe-${version.artifact}-macos.dmg'),
    );

    await context.run('flutter', const ['build', 'macos', '--release']);
    await context.requireDirectory(sourceApp);
    await context.resetDirectory(output);
    await context.resetDirectory(stage);

    try {
      await context.run('ditto', [sourceApp.path, outputApp.path]);
      await context.run('ditto', [sourceApp.path, stagedApp.path]);
      await context.run('ln', [
        '-s',
        '/Applications',
        _join(stage.path, 'Applications'),
      ]);
      await context.run('hdiutil', [
        'create',
        '-volname',
        'LottieProbe',
        '-srcfolder',
        stage.path,
        '-ov',
        '-format',
        'UDZO',
        dmg.path,
      ]);
      await context.run('hdiutil', ['verify', dmg.path]);
      await context.requireDirectory(outputApp);
      await context.requireFile(dmg);
      return [outputApp.path, dmg.path];
    } finally {
      await context.removeDirectory(stage);
    }
  }
}

String _join(String first, String second, [String? third]) =>
    [first, second, third].whereType<String>().join(Platform.pathSeparator);
