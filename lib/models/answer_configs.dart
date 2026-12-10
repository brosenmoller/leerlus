import 'dart:math';

import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/material.dart';
import 'package:leerlus/models/user_question_data.dart' show SrsQuality;
import 'package:leerlus/utils/typo_match.dart';

class ImageClickConfig {
  /// List of polygons. Each polygon is a list of normalized (0.0–1.0) points.
  final List<List<Offset>> correctAreas;

  ImageClickConfig({required this.correctAreas});

  bool isCorrect(Offset tapPosition) {
    return correctAreas.any(
      (polygon) => polygon.length >= 3 && _containsPoint(polygon, tapPosition),
    );
  }

  /// Ray-casting point-in-polygon test (normalized coordinates).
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
    // Backward compatibility: old format stored a single rect as 'correctArea'.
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

  /// The side's attachment, or the first of several. Always kept equal to the
  /// first item of [frontMedia], so a reader that knows nothing of variants
  /// (an older build, the Anki export) still shows a valid attachment.
  final String? frontImagePath;
  final String? backText;
  final String? backImagePath;
  final bool randomizeSides;

  /// Every attachment of a side when it has two or more (all of one media
  /// kind); one is picked at random each time the card is shown. Null for zero
  /// or one attachment, which then serializes exactly as before variants.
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

  /// Builds a config from each side's full attachment list, storing the first
  /// as `*ImagePath` and the list only when it holds more than one.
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

  /// All attachments of the front side, first one first.
  List<String> get frontMedia => _media(frontMediaVariants, frontImagePath);

  /// All attachments of the back side, first one first.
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

  /// Backward-compat accessor for code that still reads a single index.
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
  /// Items in the correct order (top → bottom).
  final List<String> items;

  /// Extra accepted forms, parallel to [items]. `alternatives[i]` widens the
  /// matching for `items[i]` in typed mode without surfacing to the student.
  final List<List<String>> alternatives;

  /// When true, the quiz shows items scrambled as draggable chips.
  /// When false, the quiz shows text fields the user must fill in.
  final bool showPreFilled;

  /// Typed mode only: when true the student is not shown a fixed number of
  /// blank fields (which would leak the item count) and instead adds each
  /// entry manually before ordering them.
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

  /// All accepted spellings for slot [i] (canonical item first).
  List<String> formsAt(int i) => [items[i], ...alternatives[i]];

  /// Whether [input] matches the item at position [i] (normalized, so
  /// case- and punctuation-insensitive), taking alternatives into account.
  bool matchesAt(int i, String input) {
    final norm = normalizeAnswer(input);
    return formsAt(i).any((f) => normalizeAnswer(f) == norm);
  }

  /// The typo that makes [input] match position [i], or null when it matches
  /// exactly or not at all. An input at least as close to another position's
  /// item is an ordering mistake rather than a slip, so it never counts.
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

/// One required Set slot: a canonical answer plus alternative accepted forms.
class SetAnswerGroup {
  final String canonical;
  final List<String> alternatives;

  SetAnswerGroup({required this.canonical, this.alternatives = const []});

  /// All accepted spellings for this slot (canonical first).
  List<String> get forms => [canonical, ...alternatives];
}

/// The result of [SetConfig.grade]: per entry the slot it claimed (if any)
/// and, when it only matched thanks to the typo tolerance, that typo.
class SetGrade {
  final List<SetAnswerGroup> _groups;
  final List<int?> slots;
  final List<TypoMatch?> typos;

  SetGrade._(this._groups, this.slots, this.typos);

  /// The canonical answer entry [i] claimed, or null when it is wrong.
  String? matchAt(int i) =>
      slots[i] == null ? null : _groups[slots[i]!].canonical;

  /// Canonical answers no entry claimed, in slot order.
  List<String> get missed => [
        for (var g = 0; g < _groups.length; g++)
          if (!slots.contains(g)) _groups[g].canonical,
      ];

  List<TypoMatch> get typoMatches => typos.whereType<TypoMatch>().toList();

  bool get allCorrect => missed.isEmpty && slots.every((s) => s != null);

  /// This grade with every typo match turned down.
  SetGrade withoutTypos() => SetGrade._(
        _groups,
        [for (var i = 0; i < slots.length; i++) typos[i] == null ? slots[i] : null],
        List.filled(typos.length, null),
      );
}

class SetConfig {
  /// Canonical answers (one per required slot), shown as the "correct" answer.
  final List<String> answers;

  /// Extra accepted forms, parallel to [answers]. `alternatives[i]` widens the
  /// matching for `answers[i]` without surfacing to the student.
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

  /// Grouped view (canonical + alternatives) for grading.
  List<SetAnswerGroup> get groups => [
        for (var i = 0; i < answers.length; i++)
          SetAnswerGroup(canonical: answers[i], alternatives: alternatives[i]),
      ];

  /// Grades [entries] against the slots, each slot claimable once. Exact
  /// matches claim first; an entry left over may then claim a free slot it is
  /// a forgivable typo of, but only when no slot at all (claimed ones
  /// included) is closer, so a typo of an answer already given never steals
  /// a different slot.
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

  /// The typo that makes [input] an accepted answer, or null when it is
  /// exactly right or too far off.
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

/// Tap the named region on an offline vector map. The map is the question's
/// `imagePath`, an `.lmap` file (see `MapData`), and is shared by every
/// question of a quiz; the config only names the region to find.
///
/// A map shared by several quizzes (one map per country, with states, phone
/// codes and cities on it) splits its regions into layers: [layer] names the
/// one this question shows (see `MapData.forLayer`). Null: every region.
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

  // `layer` only when set, like lus_builder writes it.
  Map<String, dynamic> toJson() =>
      {'regionId': regionId, if (layer != null) 'layer': layer};
}

/// A quiz practised outside Leerlus (a website, an app, or both). Studying it
/// means doing the quiz there and entering the score, which grades the card.
class ExternalConfig {
  /// Every platform an app can be marked as available on, in display order.
  static const allPlatforms = ['android', 'ios', 'windows', 'macos', 'linux'];
  static const defaultAppPlatforms = {'android', 'ios'};

  /// This device's platform as an [allPlatforms] name.
  static String get currentPlatform =>
      defaultTargetPlatform.name.toLowerCase();

  /// Website to open. Works on every platform, mobile included.
  final String? url;

  /// Free text telling the user what to practise in which app.
  final String? appInstructions;

  /// Platforms (names from [allPlatforms]) the app exists on.
  final Set<String> appPlatforms;

  /// Usual number of items in one round; prefills the score's total.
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

  /// Grades a score of [correct] out of [total] against [target], the share
  /// a well-remembered round should reach: at or above it is easy, each 10
  /// points below drops one grade, and more than 20 below is again.
  static SrsQuality gradeFor(int correct, int total, double target) {
    final pct = total <= 0 ? 0.0 : correct / total;
    // Rounded so 0.9 - 0.1 compares as 0.8 instead of 0.7999...
    double cut(double minus) => ((target - minus) * 1000).round() / 1000;
    if (pct >= cut(0)) return SrsQuality.easy;
    if (pct >= cut(0.1)) return SrsQuality.good;
    if (pct >= cut(0.2)) return SrsQuality.hard;
    return SrsQuality.again;
  }

  /// Target used outside FSRS, and for pass/fail outside SRS mode.
  static const double defaultTarget = 0.95;

  /// Whether a score counts as correct in a plain (non-SRS) quiz.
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
