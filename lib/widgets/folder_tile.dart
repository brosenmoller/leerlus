import 'package:flutter/material.dart';
import 'package:leerlus/models/folder_data.dart';
import 'package:leerlus/models/question_data.dart';
import 'package:leerlus/services/question_service.dart';
import 'package:leerlus/services/srs_service.dart';
import 'package:leerlus/widgets/app_image.dart';
import 'package:leerlus/widgets/tile_style.dart';
import 'package:leerlus/l10n/app_localizations.dart';

class FolderTile extends StatefulWidget {
  final FolderData folder;
  final VoidCallback onTap;
  final VoidCallback? onPlayAll;

  const FolderTile({
    super.key,
    required this.folder,
    required this.onTap,
    this.onPlayAll,
  });

  @override
  State<FolderTile> createState() => _FolderTileState();
}

class _FolderTileState extends State<FolderTile> {
  final QuestionService _questionService = QuestionService();
  final SrsService _srsService = SrsService();

  bool _hovering = false;
  bool _initialized = false;
  bool _toggling = false;
  int _enabledCount = 0;
  int _totalQuestions = 0;

  @override
  void initState() {
    super.initState();
    _srsService.enrollmentRevision.addListener(_onEnrollmentChanged);
    _initState();
  }

  @override
  void dispose() {
    _srsService.enrollmentRevision.removeListener(_onEnrollmentChanged);
    super.dispose();
  }

  /// Recursively collect every question in this folder's subtree.
  List<QuestionData> _collectAllQuestions(String folderId) {
    final result = <QuestionData>[];
    for (final quiz in _questionService.getQuizzesInFolder(folderId)) {
      result.addAll(_srsService.getQuestionsForQuiz(quiz: quiz));
    }
    for (final sub in _questionService.getSubfolders(folderId)) {
      result.addAll(_collectAllQuestions(sub.id));
    }
    return result;
  }

  /// Recompute enrollment counts from the SRS box. Returns whether anything
  /// changed so callers can avoid needless rebuilds.
  bool _recomputeCounts() {
    final questions = _collectAllQuestions(widget.folder.id);
    final total = questions.length;
    final enabled = questions
        .where((q) => _srsService.getUserData(q).spacedRepetitionEnabled)
        .length;
    if (total == _totalQuestions && enabled == _enabledCount) return false;
    _totalQuestions = total;
    _enabledCount = enabled;
    return true;
  }

  Future<void> _initState() async {
    try {
      await _srsService.init();
      _recomputeCounts();
    } catch (_) {
      // Leave defaults on failure.
    }

    if (mounted) setState(() => _initialized = true);
  }

  /// React to enrollment changes made elsewhere (e.g. a child quiz toggled on
  /// another screen). Ignored while this tile is mid-toggle to avoid flicker;
  /// the toggle settles its own final state.
  void _onEnrollmentChanged() {
    if (!_initialized || _toggling || !mounted) return;
    if (_recomputeCounts()) setState(() {});
  }

  void _toggleSrs() async {
    if (!_initialized || _toggling) return;
    final questions = _collectAllQuestions(widget.folder.id);
    // Mixed or none → enroll all; fully enrolled → unenroll all.
    final target = !(_totalQuestions > 0 && _enabledCount == _totalQuestions);
    _toggling = true;
    setState(() => _enabledCount = target ? questions.length : 0);
    try {
      for (final question in questions) {
        await _srsService.setQuestionSrs(question, target);
      }
      if (target) await _srsService.releaseNewCards();
    } finally {
      _toggling = false;
    }
    if (mounted && _recomputeCounts()) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final hasImage = widget.folder.imagePath != null;
    final accent = tileAccentFor(widget.folder.title);

    final subCount = widget.folder.subfolderIds.length;
    final quizCount = widget.folder.quizIds.length;
    final countLabel = [
      if (subCount > 0) l10n.folderSubfolderCount(subCount),
      if (quizCount > 0) l10n.folderQuizCount(quizCount),
    ].join(' · ');

    return MouseRegion(
      onEnter: (_) => setState(() => _hovering = true),
      onExit: (_) => setState(() => _hovering = false),
      child: AnimatedScale(
        scale: _hovering ? 1.03 : 1.0,
        duration: const Duration(milliseconds: 150),
        curve: Curves.easeOut,
        child: GestureDetector(
          onTap: widget.onTap,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              boxShadow: [tileShadow(hovering: _hovering)],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (hasImage) ...[
                    AppImage(
                      path: widget.folder.imagePath,
                      fit: BoxFit.cover,
                    ),
                    // Gradient overlay: transparent top, dark bottom
                    AnimatedOpacity(
                      opacity: _hovering ? 0.85 : 1.0,
                      duration: const Duration(milliseconds: 150),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.transparent,
                              Colors.black.withValues(alpha: 0.72),
                            ],
                            stops: const [0.3, 1.0],
                          ),
                        ),
                      ),
                    ),
                  ] else ...[
                    ColoredBox(color: scheme.surfaceContainerHigh),
                    AnimatedOpacity(
                      opacity: _hovering ? 1.0 : 0.0,
                      duration: const Duration(milliseconds: 150),
                      child: ColoredBox(color: accent.withValues(alpha: 0.06)),
                    ),
                    Positioned(
                      top: 12,
                      left: 12,
                      child: Icon(Icons.folder_rounded, color: accent, size: 22),
                    ),
                  ],

                  // Top-right controls: SRS toggle + play-all
                  Positioned(
                    top: 3,
                    right: 3,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (_initialized && _totalQuestions > 0)
                          TileToggleChip(
                            icon: Icons.repeat_rounded,
                            active: _enabledCount > 0,
                            mixed: _enabledCount > 0 &&
                                _enabledCount < _totalQuestions,
                            activeColor: accent,
                            onImage: hasImage,
                            onTap: _toggleSrs,
                          ),
                        if (widget.onPlayAll != null)
                          TileToggleChip(
                            icon: Icons.play_arrow_rounded,
                            active: false,
                            activeColor: accent,
                            onImage: hasImage,
                            onTap: widget.onPlayAll,
                          ),
                      ],
                    ),
                  ),

                  // Content
                  Padding(
                    padding: const EdgeInsets.all(10),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Text(
                          widget.folder.title,
                          style: TextStyle(
                            color: hasImage ? Colors.white : scheme.onSurface,
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            shadows: hasImage
                                ? const [
                                    Shadow(
                                      blurRadius: 6,
                                      color: Colors.black54,
                                      offset: Offset(0, 1),
                                    ),
                                  ]
                                : null,
                          ),
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 6),
                        TileBadge(
                          icon: Icons.folder_outlined,
                          label: countLabel.isNotEmpty
                              ? countLabel
                              : l10n.folderEmpty,
                          onImage: hasImage,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
