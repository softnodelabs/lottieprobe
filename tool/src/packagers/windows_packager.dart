import 'dart:io';

import '../package_context.dart';
import '../package_models.dart';
import '../platform_packager.dart';

final class WindowsPackager implements PlatformPackager {
  @override
  PackageTarget get target => PackageTarget.windows;

  @override
  Iterable<String> get prerequisites => const ['flutter', 'dart'];

  @override
  String get missingToolInstallationHint =>
      'Install Flutter with Windows desktop support and add its bin directory '
      'to PATH.';

  @override
  Future<List<String>> package(
    PackageContext context,
    AppVersion version,
  ) async {
    final output = Directory(context.path('dist', 'windows'));
    final outputName = 'LottieProbe-${version.artifact}-windows';
    final msix = File(
      [output.path, '$outputName.msix'].join(Platform.pathSeparator),
    );

    await context.run('flutter', const ['build', 'windows', '--release']);
    await context.resetDirectory(output);
    await context.run('dart', [
      'run',
      'msix:create',
      '--build-windows',
      'false',
      '--install-certificate',
      'false',
      '--version',
      version.msix,
      '--output-path',
      output.path,
      '--output-name',
      outputName,
    ]);
    await context.requireFile(msix);
    return [msix.path];
  }
}
