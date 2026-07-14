import 'dart:io';

import 'command_executor.dart';
import 'package_models.dart';

final class PackageContext {
  PackageContext({
    required this.projectRoot,
    required this.commands,
    required this.log,
  });

  final Directory projectRoot;
  final CommandExecutor commands;
  final void Function(String message) log;

  String path(String first, [String? second, String? third, String? fourth]) =>
      [
        projectRoot.path,
        first,
        second,
        third,
        fourth,
      ].whereType<String>().join(Platform.pathSeparator);

  Future<void> requireTools(
    Iterable<String> tools, {
    required String installationHint,
  }) async {
    for (final tool in tools) {
      if (!await commands.isAvailable(tool)) {
        throw PackageFailure(
          'Required executable "$tool" was not found on PATH. '
          '$installationHint',
        );
      }
    }
  }

  Future<CommandResult> run(String executable, List<String> arguments) async {
    log('> ${[executable, ...arguments].map(_quote).join(' ')}');

    late final CommandResult result;
    try {
      result = await commands.run(
        executable,
        arguments,
        workingDirectory: projectRoot.path,
      );
    } on ProcessException catch (error) {
      throw PackageFailure('Could not start $executable: ${error.message}');
    }

    if (result.exitCode != 0) {
      final detail = result.stderr.trim().isNotEmpty
          ? result.stderr.trim()
          : result.stdout.trim();
      throw PackageFailure(
        '$executable failed with exit code ${result.exitCode}'
        '${detail.isEmpty ? '.' : ': $detail'}',
      );
    }
    return result;
  }

  Future<void> resetDirectory(Directory directory) async {
    _requireProjectChild(directory.path);
    if (await directory.exists()) await directory.delete(recursive: true);
    await directory.create(recursive: true);
  }

  Future<void> removeDirectory(Directory directory) async {
    _requireProjectChild(directory.path);
    if (await directory.exists()) await directory.delete(recursive: true);
  }

  Future<void> requireFile(File file) async {
    if (!await file.exists()) {
      throw PackageFailure('Expected file was not created: ${file.path}');
    }
  }

  Future<void> requireDirectory(Directory directory) async {
    if (!await directory.exists()) {
      throw PackageFailure(
        'Expected directory was not created: ${directory.path}',
      );
    }
  }

  void _requireProjectChild(String candidate) {
    final rootPath = projectRoot.absolute.path;
    final candidatePath = Directory(candidate).absolute.path;
    final prefix = '$rootPath${Platform.pathSeparator}';
    if (!candidatePath.startsWith(prefix)) {
      throw PackageFailure(
        'Refusing to modify a path outside the project: $candidatePath',
      );
    }
  }

  static String _quote(String value) {
    if (value.isNotEmpty && !RegExp(r'[\s"]').hasMatch(value)) return value;
    return '"${value.replaceAll(r'\', r'\\').replaceAll('"', r'\"')}"';
  }
}
