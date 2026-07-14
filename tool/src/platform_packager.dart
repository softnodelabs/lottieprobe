import 'package_context.dart';
import 'package_models.dart';

abstract interface class PlatformPackager {
  PackageTarget get target;
  Iterable<String> get prerequisites;
  String get missingToolInstallationHint;

  Future<List<String>> package(PackageContext context, AppVersion version);
}
