import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:leerlus/l10n/app_localizations.dart';
import 'package:leerlus/models/answer_configs.dart';
import 'package:leerlus/models/answer_state.dart';
import 'package:leerlus/models/question_data.dart';
import 'package:leerlus/services/question_service.dart';
import 'package:leerlus/utils/text_field_selection_fix.dart';
import 'package:leerlus/widgets/question_media.dart';
import 'package:leerlus/widgets/typo_dialog.dart';

class SetWidget extends StatefulWidget {
  final QuestionData question;
  final Function(bool isCorrect) onAnswered;
  final bool locked;
  final AnswerState answerState;

  const SetWidget({
    super.key,
    required this.question,
    required this.onAnswered,
    required this.locked,
    required this.answerState,
  });

  @override
  State<SetWidget> createState() => _SetWidgetState();
}

class _SetWidgetState extends State<SetWidget> {
  final _inputController = TextEditingController();
  final _inputFocus = FocusNode();
  final _widgetFocus = FocusNode();

  final List<String> _entered = [];

  // null before submit
  SetGrade? _grade;
  bool _submitting = false;

  // The attachment shown this time, picked once from the variants.
  late final String? _mediaPath = widget.question.pickMediaVariant();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _inputFocus.requestFocus();
    });
  }

  @override
  void dispose() {
    _inputController.dispose();
    _inputFocus.dispose();
    _widgetFocus.dispose();
    super.dispose();
  }

  void _addItem() {
    final text = _inputController.text.trim();
    if (text.isEmpty) return;

    final alreadyEntered = _entered.any(
      (e) => e.toLowerCase() == text.toLowerCase(),
    );
    if (alreadyEntered) {
      _inputController.clear();
      return;
    }

    setState(() => _entered.add(text));
    _inputController.clear();
    _inputFocus.requestFocus();
  }

  void _removeItem(int index) {
    setState(() => _entered.removeAt(index));
  }

  Future<void> _submit() async {
    if (_submitting) return;
    final config = widget.question.setConfig!;
    final tolerance = QuestionService().typoToleranceFor(widget.question.id);

    final inputText = _inputController.text.trim();
    if (inputText.isNotEmpty) {
      final isMatch = config.grade([inputText], tolerance).slots.first != null;
      final alreadyEntered = _entered.any(
        (e) => e.toLowerCase() == inputText.toLowerCase(),
      );
      if (isMatch && !alreadyEntered) {
        _entered.add(inputText);
        _inputController.clear();
      }
    }

    if (_entered.isEmpty) return;
    _submitting = true;

    var grade = config.grade(_entered, tolerance);
    final typos = grade.typoMatches;
    if (typos.isNotEmpty) {
      // Only ask when the typos are all that stands between the answer and
      // correct; otherwise it is wrong either way.
      if (grade.allCorrect) {
        _inputFocus.unfocus();
        final accepted = await confirmTypos(context, typos);
        if (!mounted) return;
        if (!accepted) grade = grade.withoutTypos();
      } else {
        grade = grade.withoutTypos();
      }
    }

    setState(() => _grade = grade);
    widget.onAnswered(grade.allCorrect);
  }

  bool get _isMobile =>
      defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS;

  // Key handler for the TextField: Shift+Enter adds, Enter submits (desktop only).
  KeyEventResult _handleInputKey(FocusNode _, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    if (event.logicalKey != LogicalKeyboardKey.enter) return KeyEventResult.ignored;
    if (widget.locked || _grade != null) return KeyEventResult.ignored;

    if (HardwareKeyboard.instance.isShiftPressed) {
      _addItem();
    } else if (!_isMobile) {
      if (_entered.isNotEmpty) _submit();
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final dark = scheme.brightness == Brightness.dark;
    final grade = _grade;
    final isSubmitted = grade != null;
    final showSubmitButton = widget.answerState == AnswerState.unanswered;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_mediaPath != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: QuestionMedia(
              path: _mediaPath,
              maxHeight: 180,
              occlusionData: widget.question.occlusionDataByImage[_mediaPath],
              occlusionRevealed: widget.answerState != AnswerState.unanswered,
            ),
          ),

        Expanded(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 800),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                children: [
                  if (!isSubmitted) ...[
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Focus(
                            onKeyEvent: _handleInputKey,
                            child: TextField(
                              controller: _inputController,
                              focusNode: _inputFocus,
                              readOnly: widget.locked,
                              onTap: collapseSelectionOnTap(_inputController),
                              // Mobile: Enter key adds the item.
                              // Desktop: suppress default Enter so our onKeyEvent
                              // handler owns both Shift+Enter (add) and Enter (submit).
                              textInputAction: _isMobile
                                  ? TextInputAction.done
                                  : TextInputAction.none,
                              onSubmitted: _isMobile && !widget.locked
                                  ? (_) => _addItem()
                                  : null,
                              decoration: InputDecoration(
                                hintText: l10n.setHint,
                                border: const OutlineInputBorder(),
                                isDense: true,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        FilledButton.tonal(
                          onPressed: widget.locked ? null : _addItem,
                          child: Text(l10n.setAdd),
                        ),
                      ],
                    ),
                    if (_entered.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: _entered.asMap().entries.map((e) {
                          return Chip(
                            label: Text(e.value),
                            deleteIcon: const Icon(Icons.close, size: 16),
                            onDeleted:
                                widget.locked ? null : () => _removeItem(e.key),
                          );
                        }).toList(),
                      ),
                    ],
                  ] else ...[
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _entered.asMap().entries.map((e) {
                        final correct = grade.matchAt(e.key) != null;
                        final typo = grade.typos[e.key];
                        final hue = correct ? Colors.green : Colors.red;
                        return Chip(
                          avatar: Icon(
                            correct ? Icons.check : Icons.close,
                            size: 16,
                            color: dark ? hue.shade300 : hue.shade700,
                          ),
                          // A typo accepted as correct still shows the
                          // right spelling.
                          label: Text(typo == null
                              ? e.value
                              : '${e.value} → ${grade.matchAt(e.key)}'),
                          backgroundColor: dark
                              ? hue.withValues(alpha: 0.15)
                              : hue.shade50,
                          side: BorderSide(
                            color: dark ? hue.shade700 : hue.shade300,
                          ),
                        );
                      }).toList(),
                    ),

                    if (grade.missed.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      Text(
                        l10n.setMissed,
                        style: Theme.of(context).textTheme.labelMedium?.copyWith(
                              color: Theme.of(context).colorScheme.onSurfaceVariant,
                            ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: grade.missed
                            .map(
                              (answer) => Chip(
                                label: Text(answer),
                                backgroundColor: dark
                                    ? scheme.surfaceContainerHighest
                                    : Colors.grey.shade100,
                                side: BorderSide(
                                    color: dark
                                        ? scheme.outline
                                        : Colors.grey.shade400),
                              ),
                            )
                            .toList(),
                      ),
                    ],
                  ],
                ],
              ),
            ),
          ),
        ),

        if (showSubmitButton && !isSubmitted)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            child: Center(
              child: FilledButton(
                onPressed: _entered.isEmpty ? null : _submit,
                child: Text(l10n.confirm),
              ),
            ),
          ),
      ],
    );
  }
}
