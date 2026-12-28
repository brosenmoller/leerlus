import 'dart:math';

import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/material.dart';
import 'package:leerlus/models/user_question_data.dart' show SrsQuality;
import 'package:leerlus/utils/typo_match.dart';

class ImageClickConfig {
  /// Polygons in normalized (0 to 1) coordinates.
  final List<List<Offset>> correctAreas;

  ImageClickConfig({required this.correctAreas});

  bool isCorrect(Offset tapPosition) {
    return correctAreas.any(
      (polygon) => polygon.length >= 3 && _containsPoint(polygon, tapPosition),
    );
  }

  /// Ray casting.
  static bool _containsPoint(List<Offset> polygon, Offset point) {
    bool inside = false;
    int j = polygon.length - 1;
    for (int i = 0; i < polygon.length; i++) {
      if ((polygon[i].dy > point.dy) != (polygon[j].dy > point.dy) &&
          point.dx <
              (polygon[j].dx - polygon[i].dx) *
                      (point.dy - polygon[i].dy) /
                      (polygon[j].dy - polygon[i].dy) +
                  polygon[i].dx) {
        inside = !inside;
      }
      j = i;
    }
    return inside;
  }

  factory ImageClickConfig.fromJson(Map<String, dynamic> json) {
    // The old format stored a single rect as 'correctArea'.
    if (json.containsKey('correctArea') && !json.containsKey('correctAreas')) {
      final area = json['correctArea'] as Map<String, dynamic>;
      final l = (area['left'] as num).toDouble();
      final t = (area['top'] as num).toDouble();
      final r = (area['right'] as num).toDouble();
      final b = (area['bottom'] as num).toDouble();
      return ImageClickConfig(correctAreas: [
        [Offset(l, t), Offset(r, t), Offset(r, b), Offset(l, b)],
      ]);
    }

    final areas = json['correctAreas'] as List<dynamic>;
    return ImageClickConfig(
      correctAreas: areas.map((polygon) {
        return (polygon as List<dynamic>)
            .map((p) => Offset(
                  (p['x'] as num).toDouble(),
                  (p['y'] as num).toDouble(),
                ))
            .toList();
      }).toList(),
    );
  }

  Map<String, dynamic> toJson() => {
        'correctAreas': correctAreas
            .map((polygon) =>
                polygon.map((p) => {'x': p.dx, 'y': p.dy}).toList())
            .toList(),
      };
}

class FlashcardConfig {
  final String? frontText;

  /// Always the first item of [frontMedia], so older builds and the Anki export
  /// still find a valid attachment.
  final String? frontImagePath;
  final String? backText;
  final String? backImagePath;
  final bool randomizeSides;

  /// All attachments, set only when there are two or more. One is picked at
  /// random per showing.
  final List<String>? frontMediaVariants;
  final List<String>? backMediaVariants;

  FlashcardConfig({
    this.frontText,
    this.frontImagePath,
    this.backText,
    this.backImagePath,
    this.randomizeSides = false,
    this.frontMediaVariants,
    this.backMediaVariants,
  });

  /// Builds a config from each side's full attachment list.
  factory FlashcardConfig.withMedia({
    String? frontText,
    List<String> frontMedia = const [],
    String? backText,
    List<String> backMedia = const [],
    bool randomizeSides = false,
  }) {
    return FlashcardConfig(
      frontText: frontText,
      frontImagePath: frontMedia.isEmpty ? null : frontMedia.first,
      backText: backText,
      backImagePath: backMedia.isEmpty ? null : backMedia.first,
      randomizeSides: randomizeSides,
      frontMediaVariants: frontMedia.length > 1 ? List.of(frontMedia) : null,
      backMediaVariants: backMedia.length > 1 ? List.of(backMedia) : null,
    );
  }

  List<String> get frontMedia => _media(frontMediaVariants, frontImagePath);

  List<String> get backMedia => _media(backMediaVariants, backImagePath);

  static List<String> _media(List<String>? variants, String? single) {
    if (variants != null && variants.length > 1) return variants;
    if (single != null && single.isNotEmpty) return [single];
    return const [];
  }

  static List<String>? _variantsFromJson(Object? raw) {
    if (raw is! List) return null;
    final list = [
      for (final v in raw)
        if (v is String && v.isNotEmpty) v,
    ];
    return list.length > 1 ? list : null;
  }

  factory FlashcardConfig.fromJson(Map<String, dynamic> json) {
    return FlashcardConfig(
      frontText: json['frontText'] as String?,
      frontImagePath: json['frontImagePath'] as String?,
      backText: json['backText'] as String?,
      backImagePath: json['backImagePath'] as String?,
      randomizeSides: json['randomizeSides'] as bool? ?? false,
      frontMediaVariants: _variantsFromJson(json['frontMediaVariants']),
      backMediaVariants: _variantsFromJson(json['backMediaVariants']),
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    if (frontText != null) map['frontText'] = frontText;
    if (frontImagePath != null) map['frontImagePath'] = frontImagePath;
    if (backText != null) map['backText'] = backText;
    if (backImagePath != null) map['backImagePath'] = backImagePath;
    if (randomizeSides) map['randomizeSides'] = true;
    final front = frontMediaVariants;
    if (front != null && front.length > 1) map['frontMediaVariants'] = front;
    final back = backMediaVariants;
    if (back != null && back.length > 1) map['backMediaVariants'] = back;
    return map;
  }
}

class MultipleChoiceConfig {
  final List<String> options;
  final List<int> correctIndices;
  final bool scrambleOptions;
  final bool multipleCorrect;
  final bool showCorrectCount;

  MultipleChoiceConfig({
    required this.options,
    required this.correctIndices,
    this.scrambleOptions = true,
    this.multipleCorrect = false,
    this.showCorrectCount = false,
  });

  /// For code that reads a single index.
  int get correctIndex => correctIndices.isNotEmpty ? correctIndices.first : 0;

  factory MultipleChoiceConfig.fromJson(Map<String, dynamic> json) {
    List<int> indices;
    if (json.containsKey('correctIndices')) {
      indices = List<int>.from(json['correctIndices'] as List);
    } else if (json.containsKey('correctIndex')) {
      indices = [json['correctIndex'] as int];
    } else {
      indices = [0];
    }
    return MultipleChoiceConfig(
      options: List<String>.from(json['options'] ?? []),
      correctIndices: indices,
      scrambleOptions: json['scrambleOptions'] as bool? ?? true,
      multipleCorrect: json['multipleCorrect'] as bool? ?? false,
      showCorrectCount: json['showCorrectCount'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toJson() => {
    'options': options,
    'correctIndices': correctIndices,
    'scrambleOptions': scrambleOptions,
    if (multipleCorrect) 'multipleCorrect': true,
    if (showCorrectCount) 'showCorrectCount': true,
  };
}

class SortingConfig {
  /// In the correct order.
  final List<String> items;

  /// Extra accepted forms, parallel to [items]. Never shown to the user.
  final List<List<String>> alternatives;

  /// True shows draggable chips, false shows blank text fields.
  final bool showPreFilled;

  /// Typed mode only: the user adds entries one by one, since a fixed number of
  /// fields would give the item count away.
  final bool manualAddItems;

  SortingConfig({
    required this.items,
    List<List<String>>? alternatives,
    this.showPreFilled = true,
    this.manualAddItems = false,
  }) : alternatives = _sizeAlternatives(items, alternatives);

  static List<List<String>> _sizeAlternatives(
      List<String> items, List<List<String>>? alternatives) {
    return [
      for (var i = 0; i < items.length; i++)
        (alternatives != null && i < alternatives.length)
            ? List<String>.from(alternatives[i])
            : <String>[],
    ];
  }

  /// Canonical item first.
  List<String> formsAt(int i) => [items[i], ...alternatives[i]];

  /// Case- and punctuation-insensitive.
  bool matchesAt(int i, String input) {
    final norm = normalizeAnswer(input);
    return formsAt(i).any((f) => normalizeAnswer(f) == norm);
  }

  /// Null when [input] matches exactly or not at all. An input at least as
  /// close to another position's item is an ordering mistake, so it never
  /// counts as a typo.
  TypoMatch? typoAt(int i, String input, int tolerance) {
    if (tolerance <= 0 || matchesAt(i, input)) return null;
    final typo = closestTypo(input, formsAt(i), tolerance);
    if (typo == null) return null;
    for (var k = 0; k < items.length; k++) {
      if (k == i) continue;
      if (formsAt(k).any((f) => answerDistance(input, f) < typo.distance)) {
        return null;
      }
    }
    return typo;
  }

  factory SortingConfig.fromJson(Map<String, dynamic> json) {
    List<List<String>>? alternatives;
    if (json['alternatives'] is List) {
      alternatives = [
        for (final e in json['alternatives'] as List) List<String>.from(e ?? []),
      ];
    }
    return SortingConfig(
      items: List<String>.from(json['items'] ?? []),
      alternatives: alternatives,
      showPreFilled: json['showPreFilled'] as bool? ?? true,
      manualAddItems: json['manualAddItems'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toJson() => {
        'items': items,
        if (alternatives.any((a) => a.isNotEmpty)) 'alternatives': alternatives,
        'showPreFilled': showPreFilled,
        if (manualAddItems) 'manualAddItems': manualAddItems,
      };
}

/// A required slot of a set question.
class SetAnswerGroup {
  final String canonical;
  final List<String> alternatives;

  SetAnswerGroup({required this.canonical, this.alternatives = const []});

  /// Canonical first.
  List<String> get forms => [canonical, ...alternatives];
}

/// Per entry the slot it claimed and the typo it needed, if any.
class SetGrade {
  final List<SetAnswerGroup> _groups;
  final List<int?> slots;
  final List<TypoMatch?> typos;

  SetGrade._(this._groups, this.slots, this.typos);

  /// Null when entry [i] is wrong.
  String? matchAt(int i) =>
      slots[i] == null ? null : _groups[slots[i]!].canonical;

  /// Answers no entry claimed, in slot order.
  List<String> get missed => [
        for (var g = 0; g < _groups.length; g++)
          if (!slots.contains(g)) _groups[g].canonical,
      ];

  List<TypoMatch> get typoMatches => typos.whereType<TypoMatch>().toList();

  bool get allCorrect => missed.isEmpty && slots.every((s) => s != null);

  /// This grade with every typo counted as wrong.
  SetGrade withoutTypos() => SetGrade._(
        _groups,
        [for (var i = 0; i < slots.length; i++) typos[i] == null ? slots[i] : null],
        List.filled(typos.length, null),
      );
}

class SetConfig {
  /// One per required slot.
  final List<String> answers;

  /// Extra accepted forms, parallel to [answers]. Never shown to the user.
  final List<List<String>> alternatives;

  SetConfig({required this.answers, List<List<String>>? alternatives})
      : alternatives = _sizeAlternatives(answers, alternatives);

  static List<List<String>> _sizeAlternatives(
      List<String> answers, List<List<String>>? alternatives) {
    return [
      for (var i = 0; i < answers.length; i++)
        (alternatives != null && i < alternatives.length)
            ? List<String>.from(alternatives[i])
            : <String>[],
    ];
  }

  List<SetAnswerGroup> get groups => [
        for (var i = 0; i < answers.length; i++)
          SetAnswerGroup(canonical: answers[i], alternatives: alternatives[i]),
      ];

  /// Grades [entries], each slot claimable once. Exact matches claim first. A
  /// leftover entry may claim a free slot as a typo, unless a claimed slot is
  /// nearer.
  SetGrade grade(List<String> entries, int tolerance) {
    final groups = this.groups;
    final slots = List<int?>.filled(entries.length, null);
    final typos = List<TypoMatch?>.filled(entries.length, null);
    final claimed = List.filled(groups.length, false);

    for (var e = 0; e < entries.length; e++) {
      final norm = normalizeAnswer(entries[e]);
      for (var g = 0; g < groups.length; g++) {
        if (!claimed[g] &&
            groups[g].forms.any((f) => normalizeAnswer(f) == norm)) {
          claimed[g] = true;
          slots[e] = g;
          break;
        }
      }
    }

    if (tolerance > 0) {
      for (var e = 0; e < entries.length; e++) {
        if (slots[e] != null) continue;
        final distances = [
          for (final g in groups)
            g.forms.map((f) => answerDistance(entries[e], f)).reduce(min),
        ];
        if (distances.isEmpty) continue;
        final nearest = distances.reduce(min);
        for (var g = 0; g < groups.length; g++) {
          if (claimed[g] || distances[g] != nearest) continue;
          final typo = closestTypo(entries[e], groups[g].forms, tolerance);
          if (typo == null) continue;
          claimed[g] = true;
          slots[e] = g;
          typos[e] = typo;
          break;
        }
      }
    }

    return SetGrade._(groups, slots, typos);
  }

  factory SetConfig.fromJson(Map<String, dynamic> json) {
    final answers = List<String>.from(json['answers'] ?? []);
    List<List<String>>? alternatives;
    if (json['alternatives'] is List) {
      alternatives = [
        for (final e in json['alternatives'] as List) List<String>.from(e ?? []),
      ];
    }
    return SetConfig(answers: answers, alternatives: alternatives);
  }

  Map<String, dynamic> toJson() => {
        'answers': answers,
        if (alternatives.any((a) => a.isNotEmpty)) 'alternatives': alternatives,
      };
}

class TypedAnswerConfig {
  final List<String> acceptedAnswers;

  TypedAnswerConfig({
    required this.acceptedAnswers,
  });

  bool isCorrect(String input) {
    final normalizedInput = normalizeAnswer(input);
    return acceptedAnswers.any((a) => normalizeAnswer(a) == normalizedInput);
  }

  /// Null when [input] is exactly right or too far off.
  TypoMatch? typoMatch(String input, int tolerance) =>
      tolerance <= 0 ? null : closestTypo(input, acceptedAnswers, tolerance);

  factory TypedAnswerConfig.fromJson(Map<String, dynamic> json) {
    return TypedAnswerConfig(
      acceptedAnswers: List<String>.from(json['acceptedAnswers'] ?? []),
    );
  }

  Map<String, dynamic> toJson() => {
    'acceptedAnswers': acceptedAnswers,
  };
}

/// Tap the named region on a map. The map is the question's `imagePath`, an
/// `.lmap` file (see `MapData`) shared by a whole quiz.
///
/// On a map shared by several quizzes, [layer] names the regions this question
/// shows (see `MapData.forLayer`). Null = every region.
class MapRegionConfig {
  final String regionId;
  final String? layer;

  const MapRegionConfig({required this.regionId, this.layer});

  factory MapRegionConfig.fromJson(Map<String, dynamic> json) {
    final layer = json['layer']?.toString();
    return MapRegionConfig(
      regionId: (json['regionId'] ?? '').toString(),
      layer: layer == null || layer.isEmpty ? null : layer,
    );
  }

  // Written only when set, like lus_builder does.
  Map<String, dynamic> toJson() =>
      {'regionId': regionId, if (layer != null) 'layer': layer};
}

/// A quiz practised outside Leerlus. The user enters its score, which grades
/// the card.
class ExternalConfig {
  /// In display order.
  static const allPlatforms = ['android', 'ios', 'windows', 'macos', 'linux'];
  static const defaultAppPlatforms = {'android', 'ios'};

  /// As an [allPlatforms] name.
  static String get currentPlatform =>
      defaultTargetPlatform.name.toLowerCase();

  final String? url;

  /// What to practise in which app.
  final String? appInstructions;

  /// Names from [allPlatforms].
  final Set<String> appPlatforms;

  /// Usual number of items in a round; prefills the score's total.
  final int itemCount;

  ExternalConfig({
    this.url,
    this.appInstructions,
    this.appPlatforms = defaultAppPlatforms,
    this.itemCount = 10,
  });

  bool get websiteAvailable => url != null && url!.trim().isNotEmpty;

  bool get hasApp =>
      appInstructions != null && appInstructions!.trim().isNotEmpty;

  bool appAvailableOn(String platform) =>
      hasApp && appPlatforms.contains(platform);

  bool compatibleWith(String platform) =>
      websiteAvailable || appAvailableOn(platform);

  /// Easy at or above [target]; each 10 points below drops a grade, and more
  /// than 20 below is Again.
  static SrsQuality gradeFor(int correct, int total, double target) {
    final pct = total <= 0 ? 0.0 : correct / total;
    // Rounded so 0.9 - 0.1 compares as 0.8, not 0.7999.
    double cut(double minus) => ((target - minus) * 1000).round() / 1000;
    if (pct >= cut(0)) return SrsQuality.easy;
    if (pct >= cut(0.1)) return SrsQuality.good;
    if (pct >= cut(0.2)) return SrsQuality.hard;
    return SrsQuality.again;
  }

  /// Used under SM-2 and outside SRS.
  static const double defaultTarget = 0.95;

  /// Whether a score counts as correct outside SRS.
  static bool passed(int correct, int total) =>
      gradeFor(correct, total, defaultTarget) != SrsQuality.again;

  factory ExternalConfig.fromJson(Map<String, dynamic> json) {
    final platforms = json['appPlatforms'] as List?;
    return ExternalConfig(
      url: json['url'] as String?,
      appInstructions: json['appInstructions'] as String?,
      appPlatforms: platforms == null
          ? defaultAppPlatforms
          : platforms.cast<String>().toSet(),
      itemCount: (json['itemCount'] as num?)?.toInt() ?? 10,
    );
  }

  Map<String, dynamic> toJson() => {
        if (url != null) 'url': url,
        if (appInstructions != null) 'appInstructions': appInstructions,
        'appPlatforms': [
          for (final p in allPlatforms)
            if (appPlatforms.contains(p)) p,
        ],
        'itemCount': itemCount,
      };
}
