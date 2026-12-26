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

  /// An external quiz's round score. The session schedules it (and records
  /// the score); this screen only counts the answer in the statistics.
  final void Function(int correct, int total)? onExternalScored;

  /// Leaves the question ungraded and moves on (an external quiz that cannot
  /// be practised on this platform). Null hides the option.
  final VoidCallback? onSkip;

  /// 1-based position of this question within the session, and the session
  /// length. Null when the caller has no session context; the progress
  /// indicator is then hidden regardless of the setting.
  final int? questionNumber;
  final int? totalQuestions;

  /// Takes back the session's previous answer (or suspend). Shows an undo
  /// button in the app bar and binds Ctrl+Z. Null hides both.
  final VoidCallback? onUndo;

  /// Suspends this card and moves on, offered in the app bar's menu. Null
  /// hides the menu.
  final VoidCallback? onSuspend;

  /// Opens this question in the editor, offered in the app bar's menu. The
  /// session rebuilds the screen with the updated question after a save.
  /// Null leaves the item out.
  final VoidCallback? onEdit;

  /// The session's combo before this question, for the combo meter.
  final int combo;

  /// Called once, the moment the answer is known (before the continue button
  /// or the SRS grade), with how long it took. The session works out what it
  /// earns, plays its effects and returns it, so the combo meter can update at
  /// once. The answer is only recorded later, through [onContinue].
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

  // The SRS rating panel lives in this screen's own Stack rather than a modal
  // route, so the explanation overlay can slide in above it.
  bool _showSrsPanel = false;

  // Flashcards advance as soon as they are graded, so their explanation is
  // offered once the back has been shown instead of after answering.
  bool _flashcardFlipped = false;

  // Multiple choice and typed questions lay their image out here rather than
  // in the answer widget, so it can sit beside the whole question on wide
  // screens and keep a minimum size against long text and options.
  late final bool _usesQuestionLayout;
  late final bool? _mapShowBorders;
  String? _mediaPath;

  /// Time from showing the question to its answer.
  final Stopwatch _stopwatch = Stopwatch()..start();

  /// What the answer earned, once it is known.
  AnswerFeedback? _feedback;

  /// Reports the answer to the session once.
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
    // A map card in SRS follows the border mode setting; in mixed mode it is
    // learned with borders until it graduates, then without (see
    // SrsService.applyMapStage). Read once: answering moves the stage, but
    // the map then shows the borders anyway. Outside SRS the map's own toggle
    // decides (null).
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

  /// Ctrl+Z (Cmd+Z on macOS) runs [QuestionDisplayScreen.onUndo]. A global
  /// handler rather than a [Shortcuts] ancestor: an ancestor only sees keys
  /// from a focused descendant, and autofocusing one would steal focus from
  /// the typed-answer field. Left alone while a text field has focus, so
  /// Ctrl+Z still undoes typing there.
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

    // Only focus the continue button when it will actually be shown.
    // In SRS mode after a correct answer the sheet appears instead — focusing
    // the continue button here would let Enter skip the quality selection.
    final srsSheetWillAppear = widget.spacedRepetitionMode &&
        isCorrect &&
        widget.question.answerType != AnswerType.flashcard;

    // Flashcards grade themselves with explicit Correct/Incorrect buttons, so
    // there is nothing left to read once one is pressed — advance immediately
    // like the SRS quality buttons do, rather than showing the continue button.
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
      // No confetti on flashcards: they advance straight away, and pausing for
      // the burst breaks the review flow.
      _confettiController.play();
    }

    if (srsSheetWillAppear) {
      Future.delayed(const Duration(milliseconds: 300), () {
        if (mounted) setState(() => _showSrsPanel = true);
      });
    }

    if (autoContinue) _handleContinue();
  }

  // Flashcards in SRS mode never route through _handleAnswer — the card's
  // quality buttons answer directly — so record the daily/answer-type stats
  // here. "again" counts as an incorrect answer; hard/good/easy as correct.
  // Either way the question counts as answered.
  void _handleFlashcardSrsAnswered(SrsQuality quality) {
    final wasCorrect = quality != SrsQuality.again;
    StatisticsService().recordAnswer(
        widget.question.answerType.name, wasCorrect, widget.spacedRepetitionMode);
    _reveal(wasCorrect);
    widget.onContinue(wasCorrect, quality);
  }

  /// External quizzes advance as soon as the score is in: the score is the
  /// grade, so there is no rating panel and no continue button. In SRS mode
  /// it counts as correct unless it grades Again.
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

  /// The SRS quality buttons after a correct answer: a dimmed barrier over the
  /// whole screen (app bar included) with the buttons sliding up from below,
  /// matching the modal bottom sheet this used to be.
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

  /// The session progress readout shown in the AppBar, or null when there is
  /// no progress to show or the user turned the indicator off.
  Widget? _buildProgress(BuildContext context, EffectsLevel level) {
    final progress = _buildProgressIndicator(context, level);
    // The combo meter sits above the progress, in a fixed height so nothing
    // moves when it appears. Only in a session (onRevealed set).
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
    // During a combo the fill warms toward the meter's colour.
    final combo = _combo;
    final fill = level.atLeast(EffectsLevel.lively) && combo >= 5
        ? Color.lerp(cs.primary, comboColor(combo),
            ((combo - 4) / 10).clamp(0.0, 0.8))!
        : cs.primary;
    // Phones keep the compact width the bar already fits well at; wider
    // desktop windows let it grow to ~3/5 of the app bar, still centred and
    // well clear of the back button.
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

    // A fresh QuestionDisplayScreen is built per question (the session screens
    // key it on the index), so tweening from the previous question's fraction
    // slides the fill forward on every advance.
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: (number - 1) / total, end: fraction),
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOut,
      builder: (context, value, _) => bar(value),
    );
  }

  /// The map stays light in dark mode, so what is drawn over it does too.
  Widget _onLightMap(Widget child) =>
      widget.question.answerType == AnswerType.mapRegion
          ? Theme(data: mapLightTheme, child: child)
          : child;

  @override
  Widget build(BuildContext context) {
    // Flashcards never show the continue button: in SRS mode the quality
    // buttons advance, otherwise Correct/Incorrect auto-continue. External
    // quizzes advance on submitting the score.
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

          /// MAIN CONTENT
          SafeArea(
            top: false,
            child: LayoutBuilder(
              builder: (context, constraints) {
                // Question text is large by default but capped to ~40% of the
                // available height; AutoScaleText shrinks the font when the
                // text (e.g. a long question above a big image) needs the room.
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
                      // One line of fixed height, so every question on a map
                      // leaves the map exactly the same room and its view
                      // carries over without moving.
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
                          // Same width cap as the options below, so long
                          // text doesn't stretch across a desktop window.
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

          /// CONTINUE BUTTON — overlaid, never affects layout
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

          /// CONFETTI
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
                // Full makes the burst grow with the combo.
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
      // Back stays blocked while the rating panel asks for a quality.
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