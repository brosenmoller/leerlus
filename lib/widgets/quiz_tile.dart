import 'package:flutter/material.dart';
import 'package:leerlus/models/quiz_data.dart';
import 'package:leerlus/services/favorites_service.dart';
import 'package:leerlus/services/srs_service.dart';
import 'package:leerlus/widgets/app_image.dart';
import 'package:leerlus/widgets/tile_style.dart';
import 'package:leerlus/l10n/app_localizations.dart';

class QuizTile extends StatefulWidget {
  final QuizData quiz;
  final VoidCallback onTap;
  final bool horizontal;

  const QuizTile({
    super.key,
    required this.quiz,
    required this.onTap,
    this.horizontal = false,
  });

  @override
  State<QuizTile> createState() => _QuizTileState();
}

class _QuizTileState extends State<QuizTile> {
  final FavoritesService _favoritesService = FavoritesService();
  final SrsService _srsService = SrsService();

  bool _hovering = false;
  bool _isFavorite = false;
  bool _isSrsEnabled = false;
  bool _initialized = false;

  @override
  void initState() {
    super.initState();
    _initState();
  }

  Future<void> _initState() async {
    try {
      await _favoritesService.init();
      await _srsService.init();

      _isFavorite = _favoritesService.isFavorite(widget.quiz.id);

      final questions = _srsService.getQuestionsForQuiz(quiz: widget.quiz);
      _isSrsEnabled = questions.isNotEmpty
          ? _srsService.getUserData(questions.first).spacedRepetitionEnabled
          : false;
    } catch (_) {
      // Leave defaults (false) on failure
    }

    if (mounted) setState(() => _initialized = true);
  }

  void _toggleFavorite() async {
    if (!_initialized) return;
    setState(() => _isFavorite = !_isFavorite);
    if (_isFavorite) {
      await _favoritesService.addFavorite(widget.quiz.id);
    } else {
      await _favoritesService.removeFavorite(widget.quiz.id);
    }
  }

  void _toggleSrs() async {
    if (!_initialized) return;
    setState(() => _isSrsEnabled = !_isSrsEnabled);
    final questions = _srsService.getQuestionsForQuiz(quiz: widget.quiz);
    for (final question in questions) {
      await _srsService.setQuestionSrs(question, _isSrsEnabled);
    }
    if (_isSrsEnabled) await _srsService.releaseNewCards();
  }

  @override
  Widget build(BuildContext context) {
    return widget.horizontal ? _buildHorizontal() : _buildGrid();
  }

  Color get _accent => tileAccentFor(widget.quiz.title, offset: 3);

  List<Widget> _buildToggles({required bool onImage}) => [
        TileToggleChip(
          icon: Icons.repeat_rounded,
          active: _isSrsEnabled,
          activeColor: _accent,
          onImage: onImage,
          onTap: _toggleSrs,
        ),
        TileToggleChip(
          icon: _isFavorite ? Icons.star_rounded : Icons.star_border_rounded,
          active: _isFavorite,
          activeColor: Colors.amber.shade700,
          onImage: onImage,
          onTap: _toggleFavorite,
        ),
      ];

  Widget _buildGrid() {
    final scheme = Theme.of(context).colorScheme;
    final hasImage = widget.quiz.imagePath != null;
    final accent = _accent;
    final questionCount = widget.quiz.questionIds.length;
    final lang = widget.quiz.languageCode;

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
                      path: widget.quiz.imagePath,
                      fit: BoxFit.cover,
                    ),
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
                            stops: const [0.25, 1.0],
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
                  ],
                  Padding(
                    padding: const EdgeInsets.fromLTRB(10, 7, 7, 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            if (!hasImage) ...[
                              Icon(Icons.quiz_rounded, color: accent, size: 22),
                              const SizedBox(width: 6),
                            ],
                            if (lang != null)
                              Flexible(
                                child: TileBadge(
                                  label: lang.toUpperCase(),
                                  onImage: hasImage,
                                ),
                              ),
                            const Spacer(),
                            ..._buildToggles(onImage: hasImage),
                          ],
                        ),
                        const Spacer(),
                        Text(
                          widget.quiz.title,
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
                        Center(
                          child: TileBadge(
                            icon: Icons.quiz_outlined,
                            label: AppLocalizations.of(context).quizQuestionCount(questionCount),
                            onImage: hasImage,
                          ),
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

  Widget _buildHorizontal() {
    final scheme = Theme.of(context).colorScheme;
    final hasImage = widget.quiz.imagePath != null;
    final accent = _accent;
    final questionCount = widget.quiz.questionIds.length;
    final lang = widget.quiz.languageCode;
    final surface = Color.alphaBlend(
      accent.withValues(alpha: _hovering ? 0.06 : 0.0),
      scheme.surfaceContainerHigh,
    );

    return MouseRegion(
      onEnter: (_) => setState(() => _hovering = true),
      onExit: (_) => setState(() => _hovering = false),
      child: AnimatedScale(
        scale: _hovering ? 1.02 : 1.0,
        duration: const Duration(milliseconds: 150),
        curve: Curves.easeOut,
        child: GestureDetector(
          onTap: widget.onTap,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              boxShadow: [tileShadow(hovering: _hovering)],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: ColoredBox(
                color: surface,
                child: SizedBox(
                  height: 80,
                  child: Row(
                    children: [
                      // Left image strip, only shown when there is a cover image
                      if (hasImage)
                        SizedBox(
                          width: 76,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              AppImage(path: widget.quiz.imagePath, fit: BoxFit.cover),
                              // Right-edge fade into the content area
                              DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.centerLeft,
                                    end: Alignment.centerRight,
                                    colors: [
                                      surface.withValues(alpha: 0),
                                      surface,
                                    ],
                                    stops: const [0.6, 1.0],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      // Content area
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(12, 6, 4, 6),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                widget.quiz.title,
                                style: TextStyle(
                                  color: scheme.onSurface,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 5),
                              Row(
                                children: [
                                  TileBadge(
                                    icon: Icons.quiz_outlined,
                                    label: AppLocalizations.of(context).quizQuestionCount(questionCount),
                                    onImage: false,
                                  ),
                                  if (lang != null) ...[
                                    const SizedBox(width: 6),
                                    TileBadge(
                                      label: lang.toUpperCase(),
                                      onImage: false,
                                    ),
                                  ],
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                      // Icon toggles
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 2),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: _buildToggles(onImage: false),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
