import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:confetti/confetti.dart';
import 'package:leerlus/l10n/app_localizations.dart';
import 'package:leerlus/models/answer_configs.dart' show ExternalConfig;
import 'package:leerlus/models/answer_state.dart';
import 'package:leerlus/models/answer_type.dart';
import 'package:leerlus/models/effects_level.dart';
import 'package:leerlus/models/question_data.dart';
import 'package:leerlus/models/session_progress_style.dart';
import 'package:leerlus/models/session_tracker.dart' show AnswerFeedback;
import 'package:leerlus/models/user_question_data.dart';
import 'package:leerlus/screens/question_display/answer_area.dart';
import 'package:leerlus/screens/question_display/combo_meter.dart';
import 'package:leerlus/screens/question_display/continue_button.dart';
import 'package:leerlus/screens/question_display/explanation_overlay.dart';
import 'package:leerlus/screens/question_display/question_layout.dart';
import 'package:leerlus/screens/question_display/srs_buttons.dart';
import 'package:leerlus/services/settings_service.dart';
import 'package:leerlus/services/srs_service.dart';
import 'package:leerlus/services/statistics_service.dart';
import 'package:leerlus/utils/app_theme.dart';
import 'package:leerlus/widgets/auto_scale_text.dart';
import 'package:leerlus/widgets/effects/effects.dart';

class QuestionDisplayScreen extends StatefulWidget {
  final QuestionData question;
  final bool spacedRepetitionMode;
  final Function(bool wasCorrect, SrsQuality? quality) onContinue;

  /// The session schedules and records the score; this screen only counts the
  /// answer in the statistics.
  final void Function(int correct, int total)? onExternalScored;

  /// Moves on without a grade (external quizzes). Null hides the option.
  final VoidCallback? onSkip;

  /// 1-based. Null hides the progress indicator.
  final int? questionNumber;
  final int? totalQuestions;

  /// Takes back the previous answer or suspend. Also bound to Ctrl+Z.
  final VoidCallback? onUndo;

  /// Null hides the menu item.
  final VoidCallback? onSuspend;

  /// Null hides the menu item.
  final VoidCallback? onEdit;

  /// The combo before this question.
  final int combo;

  /// Called once the answer is known, before it is recorded through
  /// [onContinue].
  final AnswerFeedback Function(bool correct, Duration elapsed)? onRevealed;

  const QuestionDisplayScreen({
    super.key,
    required this.question,
    required this.onContinue,
    this.onExternalScored,
    this.onSkip,
    this.onUndo,
    this.onSuspend,
    this.onEdit,
    this.combo = 0,
    this.onRevealed,
    this.spacedRepetitionMode = false,
    this.questionNumber,
    this.totalQuestions,
  });

  @override
  State<QuestionDisplayScreen> createState() => _QuestionDisplayScreenState();
}

class _QuestionDisplayScreenState extends State<QuestionDisplayScreen>
    with SingleTickerProviderStateMixin {
  AnswerState answerState = AnswerState.unanswered;

  late final AnimationController _shakeController;
  late final Animation<double> _shakeAnimation;
  late final ConfettiController _confettiController;
  late final FocusNode _continueFocusNode;

  // In this screen's Stack rather than a modal route, so the explanation
  // overlay can slide in above it.
  bool _showSrsPanel = false;

  // Flashcards advance once graded, so their explanation is offered after the
  // first flip.
  bool _flashcardFlipped = false;

  // Whether [QuestionLayout] places the image, instead of the answer widget.
  late final bool _usesQuestionLayout;
  late final bool? _mapShowBorders;
  String? _mediaPath;

  final Stopwatch _stopwatch = Stopwatch()..start();

  AnswerFeedback? _feedback;

  void _reveal(bool correct) {
    final onRevealed = widget.onRevealed;
    if (onRevealed == null || _feedback != null) return;
    _stopwatch.stop();
    final feedback = onRevealed(correct, _stopwatch.elapsed);
    if (mounted) setState(() => _feedback = feedback);
  }

  int get _combo => _feedback?.combo ?? widget.combo;

  @override
  void initState() {
    super.initState();
    final type = widget.question.answerType;
    // Read once, since answering can change the stage. Null outside SRS, where
    // the map's own toggle decides.
    _mapShowBorders = type == AnswerType.mapRegion && widget.spacedRepetitionMode
        ? SrsService.showsMapBorders(
            SrsService().getStoredUserData(widget.question.id),
            SettingsService().mapBorderMode)
        : null;
    _usesQuestionLayout =
        type == AnswerType.multipleChoice || type == AnswerType.typed;
    final variants = widget.question.imagePathVariants;
    if (_usesQuestionLayout && variants.isNotEmpty) {
      _mediaPath = variants[Random().nextInt(variants.length)];
    }
    _shakeController = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 800));
    _shakeAnimation = Tween<double>(begin: 0, end: 8)
        .chain(CurveTween(curve: Curves.elasticIn))
        .animate(_shakeController);
    _confettiController =
        ConfettiController(duration: const Duration(seconds: 1));
    _continueFocusNode = FocusNode();
    HardwareKeyboard.instance.addHandler(_handleUndoKey);
  }

  /// A global handler, since a [Shortcuts] ancestor needs a focused descendant
  /// and autofocus would take it from the answer field. Ignored while a text
  /// field has focus, so Ctrl+Z undoes typing there.
  bool _handleUndoKey(KeyEvent event) {
    final onUndo = widget.onUndo;
    if (onUndo == null || event is! KeyDownEvent) return false;
    if (event.logicalKey != LogicalKeyboardKey.keyZ) return false;
    final keyboard = HardwareKeyboard.instance;
    if (!(keyboard.isControlPressed || keyboard.isMetaPressed) ||
        keyboard.isShiftPressed ||
        keyboard.isAltPressed) {
      return false;
    }
    if (!mounted || !(ModalRoute.of(context)?.isCurrent ?? false)) return false;
    final focused = FocusManager.instance.primaryFocus?.context;
    if (focused != null &&
        (focused.widget is EditableText ||
            focused.findAncestorWidgetOfExactType<EditableText>() != null)) {
      return false;
    }
    onUndo();
    return true;
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_handleUndoKey);
    _shakeController.dispose();
    _confettiController.dispose();
    _continueFocusNode.dispose();
    super.dispose();
  }

  void _handleAnswer(bool isCorrect) {
    StatisticsService().recordAnswer(
      widget.question.answerType.name, isCorrect, widget.spacedRepetitionMode);
    _reveal(isCorrect);
    setState(() {
      answerState = isCorrect ? AnswerState.correct : AnswerState.incorrect;
    });

    // Focusing the continue button while the SRS panel shows would let Enter
    // skip the rating.
    final srsSheetWillAppear = widget.spacedRepetitionMode &&
        isCorrect &&
        widget.question.answerType != AnswerType.flashcard;

    // Flashcards are graded by their own buttons, so they advance at once.
    final autoContinue = widget.question.answerType == AnswerType.flashcard &&
        !widget.spacedRepetitionMode;

    if (!srsSheetWillAppear && !autoContinue) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _continueFocusNode.requestFocus();
      });
    }

    if (!isCorrect) {
      _shakeController.forward(from: 0);
    } else if (effectsLevelOf(context).atLeast(EffectsLevel.subtle) &&
        !autoContinue) {
      // Flashcards advance at once, with no time for confetti.
      _confettiController.play();
    }

    if (srsSheetWillAppear) {
      Future.delayed(const Duration(milliseconds: 300), () {
        if (mounted) setState(() => _showSrsPanel = true);
      });
    }

    if (autoContinue) _handleContinue();
  }

  // SRS flashcards bypass _handleAnswer, so their statistics are recorded here.
  void _handleFlashcardSrsAnswered(SrsQuality quality) {
    final wasCorrect = quality != SrsQuality.again;
    StatisticsService().recordAnswer(
        widget.question.answerType.name, wasCorrect, widget.spacedRepetitionMode);
    _reveal(wasCorrect);
    widget.onContinue(wasCorrect, quality);
  }

  /// The score is the grade, so there is no rating panel or continue button. In
  /// SRS mode anything but Again counts as correct.
  void _handleExternalScored(int correct, int total) {
    final wasCorrect = widget.spacedRepetitionMode
        ? ExternalConfig.gradeFor(
                correct, total, SrsService().externalGradeTarget) !=
            SrsQuality.again
        : ExternalConfig.passed(correct, total);
    StatisticsService().recordAnswer(
        widget.question.answerType.name, wasCorrect, widget.spacedRepetitionMode);
    _reveal(wasCorrect);
    setState(() => answerState =
        wasCorrect ? AnswerState.correct : AnswerState.incorrect);
    final onScored = widget.onExternalScored;
    if (onScored != null) {
      onScored(correct, total);
    } else {
      widget.onContinue(wasCorrect, null);
    }
  }

  /// The barrier covers the whole screen, app bar included.
  Widget _buildSrsPanel(BuildContext context) {
    return Stack(
      children: [
        const Positioned.fill(
          child: ModalBarrier(dismissible: false, color: Colors.black54),
        ),
        Align(
          alignment: Alignment.bottomCenter,
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 1, end: 0),
            duration: SettingsService().animationsEnabled
                ? const Duration(milliseconds: 250)
                : Duration.zero,
            curve: Curves.easeOutCubic,
            builder: (context, v, child) => FractionalTranslation(
              translation: Offset(0, v),
              child: child,
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Material(
                elevation: 1,
                color: Theme.of(context).colorScheme.surfaceContainerLow,
                shape: const RoundedRectangleBorder(
                  borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
                ),
                child: SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 20, 16, 12),
                    child: SrsButtons(
                      question: widget.question,
                      onAnswered: (quality) => widget.onContinue(true, quality),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  void _handleContinue() {
    final wasCorrect = answerState == AnswerState.correct;
    setState(() {
      answerState = AnswerState.unanswered;
    });
    widget.onContinue(wasCorrect, null);
  }

  /// Null when there is no progress to show or the indicator is off.
  Widget? _buildProgress(BuildContext context, EffectsLevel level) {
    final progress = _buildProgressIndicator(context, level);
    // Fixed height, so nothing moves when the meter appears.
    if (!level.atLeast(EffectsLevel.lively) || widget.onRevealed == null) {
      return progress;
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ComboMeter(combo: _combo),
        if (progress != null) ...[const SizedBox(height: 4), progress],
      ],
    );
  }

  Widget? _buildProgressIndicator(BuildContext context, EffectsLevel level) {
    final style = SettingsService().sessionProgressStyle;
    final number = widget.questionNumber;
    final total = widget.totalQuestions;
    if (style == SessionProgressStyle.none ||
        number == null ||
        total == null ||
        total <= 0) {
      return null;
    }

    if (style == SessionProgressStyle.number) {
      return Text(
        '$number/$total',
        style: Theme.of(context).textTheme.titleMedium,
      );
    }

    final cs = Theme.of(context).colorScheme;
    // The fill warms toward the meter's colour during a combo.
    final combo = _combo;
    final fill = level.atLeast(EffectsLevel.lively) && combo >= 5
        ? Color.lerp(cs.primary, comboColor(combo),
            ((combo - 4) / 10).clamp(0.0, 0.8))!
        : cs.primary;
    // About 3/5 of the app bar on wide windows, clear of the back button.
    final screenWidth = MediaQuery.sizeOf(context).width;
    final maxBarWidth = screenWidth < 600 ? 220.0 : screenWidth * 0.6;
    Widget bar(double value) => ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxBarWidth),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: value,
              minHeight: 10,
              backgroundColor: cs.primary.withValues(alpha: 0.15),
              valueColor: AlwaysStoppedAnimation<Color>(fill),
            ),
          ),
        );

    final fraction = number / total;
    if (level == EffectsLevel.off) return bar(fraction);

    // Each question builds a new screen, so the bar animates from the previous
    // question's fraction.
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: (number - 1) / total, end: fraction),
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOut,
      builder: (context, value, _) => bar(value),
    );
  }

  /// The map is light in dark mode too, and so is what is drawn over it.
  Widget _onLightMap(Widget child) =>
      widget.question.answerType == AnswerType.mapRegion
          ? Theme(data: mapLightTheme, child: child)
          : child;

  @override
  Widget build(BuildContext context) {
    // Flashcards and external quizzes advance by themselves.
    final showContinue = answerState != AnswerState.unanswered &&
        !(widget.spacedRepetitionMode && answerState == AnswerState.correct) &&
        widget.question.answerType != AnswerType.flashcard &&
        widget.question.answerType != AnswerType.external;
    final level = effectsLevelOf(context);

    final explanation = widget.question.explanation?.trim() ?? '';
    final explanationAvailable = explanation.isNotEmpty &&
        (answerState != AnswerState.unanswered ||
            (widget.question.answerType == AnswerType.flashcard &&
                _flashcardFlipped));

    final scaffold = Scaffold(
      appBar: AppBar(
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context),
        ),
        title: _buildProgress(context, level),
        actions: [
          if (widget.onUndo != null ||
              widget.onSuspend != null ||
              widget.onEdit != null)
            PopupMenuButton<void>(
              itemBuilder: (context) => [
                if (widget.onUndo != null)
                  PopupMenuItem(
                    onTap: widget.onUndo,
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.undo),
                      title: Text(AppLocalizations.of(context).srsUndo),
                    ),
                  ),
                if (widget.onEdit != null)
                  PopupMenuItem(
                    onTap: widget.onEdit,
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.edit),
                      title: Text(AppLocalizations.of(context).edit),
                    ),
                  ),
                if (widget.onSuspend != null)
                  PopupMenuItem(
                    onTap: widget.onSuspend,
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.pause_circle_outline),
                      title: Text(AppLocalizations.of(context).srsSuspendCard),
                    ),
                  ),
              ],
            ),
        ],
      ),
      body: Stack(
        children: [

          SafeArea(
            top: false,
            child: LayoutBuilder(
              builder: (context, constraints) {
                // Capped at 40% of the height; AutoScaleText shrinks the text
                // to fit.
                final maxQuestionHeight = constraints.maxHeight * 0.4;
                final header = AnimatedBuilder(
                  animation: _shakeController,
                  builder: (context, child) {
                    final offset = _shakeAnimation.value *
                        (_shakeController.status == AnimationStatus.forward
                            ? 1
                            : 0);
                    return Transform.translate(
                      offset: Offset(offset, 0),
                      child: child,
                    );
                  },
                  child: widget.question.answerType == AnswerType.flashcard
                      ? const SizedBox.shrink()
                      : widget.question.answerType == AnswerType.mapRegion
                      // Fixed height, so every question leaves the map the same
                      // room and its view carries over unchanged.
                      ? Padding(
                          padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                          child: SizedBox(
                            height: 34,
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                widget.question.questionVariants.first,
                                maxLines: 1,
                                style:
                                    Theme.of(context).textTheme.headlineSmall,
                              ),
                            ),
                          ),
                        )
                      : Padding(
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                          // Same width cap as the options.
                          child: Center(
                            heightFactor: 1,
                            child: ConstrainedBox(
                              constraints: BoxConstraints(
                                  maxHeight: maxQuestionHeight, maxWidth: 800),
                              child: SelectionArea(
                                child: AutoScaleText(
                                  text: widget.question.questionVariants.first,
                                  style: Theme.of(context)
                                      .textTheme
                                      .headlineSmall,
                                  expand: false,
                                ),
                              ),
                            ),
                          ),
                        ),
                );
                final answerArea = AnswerArea(
                  question: widget.question,
                  locked: answerState != AnswerState.unanswered,
                  answerState: answerState,
                  onAnswered: _handleAnswer,
                  spacedRepetitionMode: widget.spacedRepetitionMode,
                  mapShowBorders: _mapShowBorders,
                  onFlashcardSrsAnswered: widget.spacedRepetitionMode
                      ? _handleFlashcardSrsAnswered
                      : null,
                  onFlashcardFlipped: () =>
                      setState(() => _flashcardFlipped = true),
                  onExternalScored: _handleExternalScored,
                  onSkip: widget.onSkip,
                  externalGradeTarget: widget.spacedRepetitionMode
                      ? SrsService().externalGradeTarget
                      : ExternalConfig.defaultTarget,
                );

                if (_usesQuestionLayout) {
                  return QuestionLayout(
                    header: header,
                    body: answerArea,
                    mediaPath: _mediaPath,
                    occlusionData:
                        widget.question.occlusionDataByImage[_mediaPath],
                    occlusionRevealed: answerState != AnswerState.unanswered,
                  );
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    header,
                    Expanded(child: answerArea),
                  ],
                );
              },
            ),
          ),

          Positioned(
            right: 0,
            bottom: MediaQuery.of(context).padding.bottom,
            child: AnimatedSlide(
              offset: showContinue ? Offset.zero : const Offset(0, 0.3),
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeOut,
              child: AnimatedOpacity(
                opacity: showContinue ? 1.0 : 0.0,
                duration: const Duration(milliseconds: 300),
                child: IgnorePointer(
                  ignoring: !showContinue,
                  child: _onLightMap(ContinueButton(
                      onContinue: _handleContinue,
                      focusNode: _continueFocusNode)),
                ),
              ),
            ),
          ),

          Align(
            alignment: Alignment.bottomCenter,
            child: IgnorePointer(
              child: ConfettiWidget(
                confettiController: _confettiController,
                blastDirectionality: BlastDirectionality.explosive,
                shouldLoop: false,
                colors: const [
                  Colors.green,
                  Colors.blue,
                  Colors.pink,
                  Colors.orange,
                ],
                // On full, the burst grows with the combo.
                numberOfParticles:
                    level == EffectsLevel.full ? 10 + min(_combo, 30) : 10,
                maxBlastForce: 20,
                minBlastForce: 10,
              ),
            ),
          ),

        ],
      ),
    );

    return PopScope(
      // Back is blocked until the answer is rated.
      canPop: !_showSrsPanel,
      child: ExplanationOverlay(
        explanation: explanation,
        enabled: explanationAvailable,
        child: Stack(
          children: [
            scaffold,
            if (_showSrsPanel) _buildSrsPanel(context),
          ],
        ),
      ),
    );
  }
}