import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:cross_file/cross_file.dart';
import 'package:lottie/lottie.dart';

import '../domain/animation_failure.dart';
import '../domain/loaded_animation.dart';
import 'animation_file_service.dart';

const maxAnimationFileSize = 104857600;

abstract interface class AnimationRepository {
  Future<LoadedAnimation> load(XFile file);
}

final class DefaultAnimationRepository implements AnimationRepository {
  DefaultAnimationRepository(this._files);

  final AnimationFileService _files;

  @override
  Future<LoadedAnimation> load(XFile file) async {
    final extension = _extensionOf(file.name);
    if (extension != 'json' && extension != 'lottie') {
      throw const AnimationFailure(
        'Formato não suportado. Escolha um arquivo .json ou .lottie.',
      );
    }

    final length = await _files.length(file);
    if (length == 0) {
      throw const AnimationFailure('O arquivo está vazio.');
    }
    if (length > maxAnimationFileSize) {
      throw const AnimationFailure('O arquivo excede o limite de 100 MiB.');
    }

    final bytes = await _files.readBytes(file);
    final composition = switch (extension) {
      'json' => await _decodeJson(bytes),
      'lottie' => await _decodeDotLottie(bytes),
      _ => throw StateError('Extensão validada inesperada.'),
    };

    return LoadedAnimation(name: file.name, composition: composition);
  }

  static String _extensionOf(String filename) {
    final dot = filename.lastIndexOf('.');
    return dot < 0 ? '' : filename.substring(dot + 1).toLowerCase();
  }

  static Future<LottieComposition> _decodeJson(Uint8List bytes) async {
    try {
      final text = utf8.decode(bytes, allowMalformed: false);
      final decoded = jsonDecode(text);
      if (decoded is! Map<String, dynamic> || !_looksLikeLottie(decoded)) {
        throw const FormatException('Unsupported Lottie composition.');
      }
      return await MemoryLottie(bytes).load();
    } catch (error) {
      throw AnimationFailure(
        'O JSON não contém uma animação Lottie válida.',
        cause: error,
      );
    }
  }

  static bool _looksLikeLottie(Map<String, dynamic> json) {
    final frameRate = json['fr'];
    final startFrame = json['ip'];
    final endFrame = json['op'];
    final width = json['w'];
    final height = json['h'];
    return json['v'] is String &&
        frameRate is num &&
        frameRate > 0 &&
        startFrame is num &&
        endFrame is num &&
        endFrame > startFrame &&
        width is num &&
        width > 0 &&
        height is num &&
        height > 0 &&
        json['layers'] is List;
  }

  static Future<LottieComposition> _decodeDotLottie(Uint8List bytes) async {
    if (bytes.length < 4 ||
        bytes[0] != 0x50 ||
        bytes[1] != 0x4b ||
        bytes[2] != 0x03 ||
        bytes[3] != 0x04) {
      throw const AnimationFailure(
        'O arquivo não é um pacote dotLottie válido.',
      );
    }

    try {
      final archive = ZipDecoder().decodeBytes(bytes, verify: true);
      final manifestFile = archive.find('manifest.json');
      if (manifestFile == null || !manifestFile.isFile) {
        throw const AnimationFailure(
          'O pacote dotLottie não contém um manifesto válido.',
        );
      }

      final manifest = _decodeManifest(manifestFile.content);
      final selection = _selectAnimation(manifest);
      final animationPath = '${selection.directory}/${selection.id}.json';
      final animationFile = archive.find(animationPath);
      if (animationFile == null || !animationFile.isFile) {
        throw const AnimationFailure(
          'A animação padrão não foi encontrada no pacote dotLottie.',
        );
      }

      _validateLottieJson(animationFile.content);
      final composition = await LottieComposition.decodeZip(
        bytes,
        filePicker: (files) {
          for (final file in files) {
            if (file.name == animationPath) {
              return file;
            }
          }
          return null;
        },
      );
      if (composition == null || !_compositionIsUsable(composition)) {
        throw const AnimationFailure(
          'A animação do pacote dotLottie não é compatível.',
        );
      }
      return composition;
    } on AnimationFailure {
      rethrow;
    } catch (error) {
      throw AnimationFailure('Pacote dotLottie inválido.', cause: error);
    }
  }

  static Map<String, dynamic> _decodeManifest(List<int> bytes) {
    final text = utf8.decode(bytes, allowMalformed: false);
    final decoded = jsonDecode(text);
    if (decoded is! Map<String, dynamic>) {
      throw const AnimationFailure(
        'O pacote dotLottie não contém um manifesto válido.',
      );
    }
    return decoded;
  }

  static _AnimationSelection _selectAnimation(Map<String, dynamic> manifest) {
    final version = _majorVersion(manifest['version']);
    if (version != 1 && version != 2) {
      throw const AnimationFailure(
        'Esta versão do pacote dotLottie não é compatível.',
      );
    }

    final rawAnimations = manifest['animations'];
    if (rawAnimations is! List || rawAnimations.isEmpty) {
      throw const AnimationFailure(
        'O manifesto dotLottie não declara animações.',
      );
    }

    final ids = <String>[];
    for (final animation in rawAnimations) {
      if (animation is! Map ||
          animation['id'] is! String ||
          (animation['id'] as String).trim().isEmpty) {
        throw const AnimationFailure(
          'O manifesto dotLottie contém uma animação sem identificador.',
        );
      }
      ids.add(animation['id'] as String);
    }

    final declaredDefault = switch (version) {
      1 => _optionalId(manifest, 'activeAnimationId'),
      2 => _v2InitialAnimation(manifest),
      _ => null,
    };
    final selectedId = declaredDefault ?? ids.first;
    if (!ids.contains(selectedId)) {
      throw const AnimationFailure(
        'A animação padrão não existe no manifesto dotLottie.',
      );
    }

    return _AnimationSelection(
      id: selectedId,
      directory: version == 1 ? 'animations' : 'a',
    );
  }

  static int? _majorVersion(Object? rawVersion) {
    if (rawVersion is num && rawVersion.isFinite) {
      return rawVersion.toInt();
    }
    if (rawVersion is String) {
      return int.tryParse(rawVersion.split('.').first);
    }
    return null;
  }

  static String? _optionalId(Map<String, dynamic> source, String key) {
    if (!source.containsKey(key)) {
      return null;
    }
    final value = source[key];
    if (value is! String || value.trim().isEmpty) {
      throw const AnimationFailure(
        'O manifesto dotLottie declara uma animação padrão inválida.',
      );
    }
    return value;
  }

  static String? _v2InitialAnimation(Map<String, dynamic> manifest) {
    if (!manifest.containsKey('initial')) {
      return null;
    }
    final initial = manifest['initial'];
    if (initial is! Map) {
      throw const AnimationFailure(
        'O manifesto dotLottie declara uma animação inicial inválida.',
      );
    }
    if (!initial.containsKey('animation')) {
      return null;
    }
    final value = initial['animation'];
    if (value is! String || value.trim().isEmpty) {
      throw const AnimationFailure(
        'O manifesto dotLottie declara uma animação inicial inválida.',
      );
    }
    return value;
  }

  static void _validateLottieJson(List<int> bytes) {
    final text = utf8.decode(bytes, allowMalformed: false);
    final decoded = jsonDecode(text);
    if (decoded is! Map<String, dynamic> || !_looksLikeLottie(decoded)) {
      throw const AnimationFailure(
        'A animação do pacote dotLottie não é compatível.',
      );
    }
  }

  static bool _compositionIsUsable(LottieComposition composition) {
    return composition.bounds.width > 0 &&
        composition.bounds.height > 0 &&
        composition.frameRate > 0 &&
        composition.endFrame > composition.startFrame;
  }
}

final class _AnimationSelection {
  const _AnimationSelection({required this.id, required this.directory});

  final String id;
  final String directory;
}
