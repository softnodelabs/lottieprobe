import 'dart:typed_data';

import 'package:cross_file/cross_file.dart';
import 'package:desktop_drop/desktop_drop.dart';
import 'package:file_selector/file_selector.dart' as selector;

import '../domain/animation_failure.dart';

typedef AnimationPicker = Future<XFile?> Function();
typedef SecurityScopeAccess = Future<bool> Function(Uint8List bookmark);

abstract interface class AnimationFileService {
  Future<XFile?> pickAnimation();

  Future<int> length(XFile file);

  Future<Uint8List> readBytes(XFile file);

  Future<T> withReadAccess<T>(XFile file, Future<T> Function() action);
}

final class DesktopAnimationFileService implements AnimationFileService {
  DesktopAnimationFileService({
    AnimationPicker? picker,
    SecurityScopeAccess? startAccess,
    SecurityScopeAccess? stopAccess,
  }) : _picker = picker ?? _pickAnimation,
       _startAccess = startAccess ?? _startSecurityScopedAccess,
       _stopAccess = stopAccess ?? _stopSecurityScopedAccess;

  final AnimationPicker _picker;
  final SecurityScopeAccess _startAccess;
  final SecurityScopeAccess _stopAccess;

  static Future<XFile?> _pickAnimation() => selector.openFile(
    acceptedTypeGroups: const [
      selector.XTypeGroup(
        label: 'Animações Lottie',
        extensions: ['json', 'lottie'],
      ),
    ],
  );

  static Future<bool> _startSecurityScopedAccess(Uint8List bookmark) =>
      DesktopDrop.instance.startAccessingSecurityScopedResource(
        bookmark: bookmark,
      );

  static Future<bool> _stopSecurityScopedAccess(Uint8List bookmark) =>
      DesktopDrop.instance.stopAccessingSecurityScopedResource(
        bookmark: bookmark,
      );

  @override
  Future<XFile?> pickAnimation() async {
    try {
      return await _picker();
    } on AnimationFailure {
      rethrow;
    } catch (error) {
      throw AnimationFailure(
        'Não foi possível abrir o seletor de arquivos.',
        cause: error,
      );
    }
  }

  @override
  Future<int> length(XFile file) async {
    try {
      return await file.length();
    } catch (error) {
      throw AnimationFailure(
        'Não foi possível ler as informações do arquivo.',
        cause: error,
      );
    }
  }

  @override
  Future<Uint8List> readBytes(XFile file) async {
    try {
      return await file.readAsBytes();
    } catch (error) {
      throw AnimationFailure('Não foi possível ler o arquivo.', cause: error);
    }
  }

  @override
  Future<T> withReadAccess<T>(XFile file, Future<T> Function() action) async {
    final bookmark = file is DropItem ? file.extraAppleBookmark : null;
    if (bookmark == null || bookmark.isEmpty) {
      return action();
    }

    final started = await _startAccess(bookmark);
    if (!started) {
      throw const AnimationFailure(
        'O macOS não permitiu acessar o arquivo arrastado.',
      );
    }

    try {
      return await action();
    } finally {
      await _stopAccess(bookmark);
    }
  }
}
