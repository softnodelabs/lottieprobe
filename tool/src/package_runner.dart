import 'dart:io';

import 'package_context.dart';
import 'package_models.dart';
import 'platform_packager.dart';

final class PackageRunner {
  PackageRunner({
    required this.context,
    required this.hostPlatform,
    required Map<PackageTarget, PlatformPackager> packagers,
  }) : _packagers = Map.unmodifiable(packagers);

  final PackageContext context;
  final String hostPlatform;
  final Map<PackageTarget, PlatformPackager> _packagers;

  Future<List<String>> package(List<String> arguments) async {
    if (arguments.length > 1) {
      throw const PackageFailure(
        'Usage: dart run tool/package.dart [macos|windows|linux]',
      );
    }

    final host = PackageTarget.fromHost(hostPlatform);
    final target = arguments.isEmpty
        ? host
        : PackageTarget.parse(arguments.single);
    if (target != host) {
      throw PackageFailure(
        'Cannot package ${target.cliName} on ${host.cliName}.',
      );
    }

    final packager = _packagers[target];
    if (packager == null) {
      throw PackageFailure('No packager is registered for ${target.cliName}.');
    }

    await context.requireTools(
      packager.prerequisites,
      installationHint: packager.missingToolInstallationHint,
    );
    final pubspec = File(context.path('pubspec.yaml'));
    if (!await pubspec.exists()) {
      throw PackageFailure('Missing ${pubspec.path}.');
    }
    final version = AppVersion.fromPubspec(await pubspec.readAsString());
    return packager.package(context, version);
  }
}
