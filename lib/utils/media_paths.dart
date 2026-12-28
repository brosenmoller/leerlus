import 'dart:convert';

import 'package:path/path.dart' as p;

/// Reduces every media reference of a question to a bare filename. Shared by
/// sync and the content-folder migration. [collect] gathers the filenames,
/// which sync uses as its transfer list.

/// Flashcard config keys holding one path.
const flashcardMediaKeys = ['frontImagePath', 'backImagePath'];

/// Flashcard config keys holding a list of paths. The first is also under the
/// single key.
const flashcardMediaListKeys = ['frontMediaVariants', 'backMediaVariants'];

/// Without duplicates. Empty when [config] is not a map.
Set<String> flashcardConfigMediaPaths(Object? config) {
  final paths = <String>{};
  if (config is! Map) return paths;
  for (final key in flashcardMediaKeys) {
    final value = config[key];
    if (value is String && value.isNotEmpty) paths.add(value);
  }
  for (final key in flashcardMediaListKeys) {
    final list = config[key];
    if (list is! List) continue;
    for (final value in list) {
      if (value is String && value.isNotEmpty) paths.add(value);
    }
  }
  return paths;
}

/// Applies [transform] to every media path of a flashcard config.
Map<String, dynamic> mapFlashcardMediaPaths(
  Map<String, dynamic> config,
  String? Function(String path) transform,
) {
  final result = Map<String, dynamic>.from(config);
  for (final key in flashcardMediaKeys) {
    final value = result[key];
    if (value is String && value.isNotEmpty) result[key] = transform(value);
  }
  for (final key in flashcardMediaListKeys) {
    final list = result[key];
    if (list is! List) continue;
    result[key] = [
      for (final value in list)
        if (value is String && value.isNotEmpty) transform(value) ?? value,
    ];
  }
  return result;
}

/// Flashcard media live in `answerConfig`, not in a column.
Map<String, dynamic> basenameConfigImagePaths(
  Map<String, dynamic> config,
  String answerType, {
  Set<String>? collect,
}) {
  if (answerType != 'flashcard') return config;
  return mapFlashcardMediaPaths(config, (value) {
    final name = p.basename(value);
    collect?.add(name);
    return name;
  });
}

/// `perImage` is keyed by image path, so its keys need rewriting too. Flashcard
/// keys ('front', 'back') stay as they are.
Map<String, dynamic>? basenameOcclusionConfig(
  Object? occlusionConfigRaw,
  String answerType, {
  Set<String>? collect,
}) {
  if (occlusionConfigRaw == null) return null;
  final Map<String, dynamic> config;
  try {
    config = occlusionConfigRaw is String
        ? Map<String, dynamic>.from(jsonDecode(occlusionConfigRaw) as Map)
        : Map<String, dynamic>.from(occlusionConfigRaw as Map);
  } catch (_) {
    return null;
  }
  if (config['v'] != 2) return config;
  if (answerType == 'flashcard') return config;
  final perImage = Map<String, dynamic>.from(config['perImage'] as Map);
  final normalized = <String, dynamic>{};
  for (final entry in perImage.entries) {
    final name = p.basename(entry.key);
    collect?.add(name);
    normalized[name] = entry.value;
  }
  return {'v': 2, 'perImage': normalized};
}

/// Takes the `imagePathVariants` JSON.
List<String>? basenameVariants(String? variantsJson, {Set<String>? collect}) {
  if (variantsJson == null) return null;
  try {
    final decoded = jsonDecode(variantsJson) as List;
    final names = <String>[];
    for (final v in decoded) {
      if (v is! String || v.isEmpty) continue;
      final name = p.basename(v);
      collect?.add(name);
      names.add(name);
    }
    return names;
  } catch (_) {
    return null;
  }
}
