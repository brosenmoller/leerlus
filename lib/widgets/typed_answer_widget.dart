import 'package:flutter/material.dart';
import 'package:leerlus/models/answer_state.dart';
import 'package:leerlus/models/question_data.dart';
import 'package:leerlus/services/question_service.dart';
import 'package:leerlus/utils/text_field_selection_fix.dart';
import 'package:leerlus/l10n/app_localizations.dart';
import 'package:leerlus/widgets/typo_dialog.dart';

class TypedAnswerWidget extends StatefulWidget {
  final QuestionData question;
  final Function(bool isCorrect) onAnswered;
  final bool locked;
  final AnswerState answerState;

  const TypedAnswerWidget({
    super.key,
    required this.question,
    required this.onAnswered,
    required this.locked,
    required this.answerState,
  });

  @override
  State<TypedAnswerWidget> createState() => _TypedAnswerWidgetState();
}

class _TypedAnswerWidgetState extends State<TypedAnswerWidget> {
  final TextEditingController _controller = TextEditingController();
  late final FocusNode _focusNode;
  bool _submitted = false;

  // Accepted with a typo: the correct answer is still shown underneath.
  bool _hadTypo = false;

  @override
  void initState() {
    super.initState();
    _focusNode = FocusNode();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focusNode.requestFocus();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (widget.locked || _submitted) return;
    final config = widget.question.typedAnswerConfig!;
    setState(() => _submitted = true);
    var isCorrect = config.isCorrect(_controller.text);
    if (!isCorrect) {
      final typo =
          config.typoMatch(
              _controller.text, QuestionService().typoToleranceFor(widget.question.id));
      if (typo != null) {
        _focusNode.unfocus();
        isCorrect = await confirmTypos(context, [typo]);
        if (!mounted) return;
        _hadTypo = isCorrect;
      }
    }
    widget.onAnswered(isCorrect);
  }

  @override
  Widget build(BuildContext context) {
    final answered = widget.answerState != AnswerState.unanswered;
    final isCorrect = widget.answerState == AnswerState.correct;
    final feedbackColor = isCorrect
        ? Colors.green.shade600
        : Colors.red.shade600;

    return LayoutBuilder(
      builder: (context, constraints) {
        final contentWidth = constraints.maxWidth > 800
            ? constraints.maxWidth * 0.5
            : constraints.maxWidth;

        // Only the answer field: the question screen places the text and
        // image (QuestionLayout), so this must not grow taller than its
        // content.
        return Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: contentWidth),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: _controller,
                    focusNode: _focusNode,
                    enabled: !widget.locked,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _submit(),
                    onTap: collapseSelectionOnTap(_controller),
                    decoration: InputDecoration(
                      labelText: AppLocalizations.of(context).typedAnswerLabel,
                      border: const OutlineInputBorder(),
                      enabledBorder: answered
                          ? OutlineInputBorder(
                              borderSide: BorderSide(
                                color: feedbackColor,
                                width: 2,
                              ),
                            )
                          : null,
                      disabledBorder: answered
                          ? OutlineInputBorder(
                              borderSide: BorderSide(
                                color: feedbackColor,
                                width: 2,
                              ),
                            )
                          : null,
                      labelStyle: answered
                          ? TextStyle(color: feedbackColor)
                          : null,
                      suffixIcon: answered
                          ? Icon(
                              isCorrect ? Icons.check_circle : Icons.cancel,
                              color: feedbackColor,
                            )
                          : null,
                    ),
                  ),
                  if (answered && (!isCorrect || _hadTypo)) ...[
                    const SizedBox(height: 8),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.lightbulb_outline,
                          size: 16,
                          color: Colors.green.shade600,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            AppLocalizations.of(context).typedCorrectAnswer(
                              widget.question.typedAnswerConfig!.acceptedAnswers
                                  .join(' / '),
                            ),
                            style: TextStyle(
                              color: Colors.green.shade700,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 12),
                  ElevatedButton(
                    onPressed: widget.locked ? null : _submit,
                    child: Text(AppLocalizations.of(context).checkAnswer),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
