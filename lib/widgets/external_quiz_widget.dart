import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:leerlus/l10n/app_localizations.dart';
import 'package:leerlus/models/answer_configs.dart';
import 'package:leerlus/models/question_data.dart';
import 'package:leerlus/utils/text_field_selection_fix.dart';
import 'package:leerlus/widgets/external_score_history.dart';
import 'package:url_launcher/url_launcher.dart';

/// Display names for [ExternalConfig.allPlatforms]. Product names, so they
/// are the same in every language.
const externalPlatformLabels = {
  'android': 'Android',
  'ios': 'iOS',
  'windows': 'Windows',
  'macos': 'macOS',
  'linux': 'Linux',
};

/// An external quiz: links to where it is practised (a website, an app, or
/// both, whichever fits this device), then takes the score of the round.
class ExternalQuizWidget extends StatefulWidget {
  final QuestionData question;
  final bool locked;

  /// The round's score, once submitted.
  final void Function(int correct, int total) onScored;

  /// Moves on without grading. Offered when the quiz cannot be practised on
  /// this platform; null hides the button.
  final VoidCallback? onSkip;

  /// Share of a round that counts as well remembered, drawn on the history.
  final double? gradeTarget;

  const ExternalQuizWidget({
    super.key,
    required this.question,
    required this.locked,
    required this.onScored,
    this.onSkip,
    this.gradeTarget,
  });

  @override
  State<ExternalQuizWidget> createState() => _ExternalQuizWidgetState();
}

class _ExternalQuizWidgetState extends State<ExternalQuizWidget> {
  final _correctController = TextEditingController();
  late final TextEditingController _totalController;
  final _correctFocus = FocusNode();
  bool _practiseAnyway = false;
  bool _invalid = false;

  ExternalConfig get _config =>
      widget.question.externalConfig ?? ExternalConfig();

  @override
  void initState() {
    super.initState();
    _totalController =
        TextEditingController(text: '${_config.itemCount}');
  }

  @override
  void dispose() {
    _correctController.dispose();
    _totalController.dispose();
    _correctFocus.dispose();
    super.dispose();
  }

  Future<void> _openWebsite() async {
    final uri = Uri.tryParse(_config.url!.trim());
    final opened = uri != null &&
        await launchUrl(uri, mode: LaunchMode.externalApplication)
            .catchError((_) => false);
    if (!opened && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(AppLocalizations.of(context).externalOpenFailed)));
    }
  }

  void _submit() {
    if (widget.locked) return;
    final correct = int.tryParse(_correctController.text.trim());
    final total = int.tryParse(_totalController.text.trim());
    if (correct == null ||
        total == null ||
        total < 1 ||
        correct < 0 ||
        correct > total) {
      setState(() => _invalid = true);
      return;
    }
    setState(() => _invalid = false);
    widget.onScored(correct, total);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final config = _config;
    final platform = ExternalConfig.currentPlatform;
    final compatible = config.compatibleWith(platform);
    final showAll = !compatible && _practiseAnyway;

    final children = <Widget>[];
    if (!compatible && !_practiseAnyway) {
      children.add(_buildIncompatible(context, l10n, config));
    } else {
      if (config.websiteAvailable) {
        children.add(Center(
          child: FilledButton.icon(
            onPressed: widget.locked ? null : _openWebsite,
            icon: const Icon(Icons.open_in_new),
            label: Text(l10n.externalOpenWebsite),
          ),
        ));
        children.add(const SizedBox(height: 16));
      }
      if (config.hasApp && (config.appAvailableOn(platform) || showAll)) {
        children.add(Card(
          elevation: 0,
          color: theme.colorScheme.surfaceContainerHigh,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  const Icon(Icons.apps, size: 20),
                  const SizedBox(width: 8),
                  Text(l10n.externalInAppTitle,
                      style: theme.textTheme.titleSmall),
                ]),
                const SizedBox(height: 8),
                SelectionArea(child: Text(config.appInstructions!.trim())),
              ],
            ),
          ),
        ));
        children.add(const SizedBox(height: 16));
      }
      children.add(_buildScoreEntry(context, l10n));
    }
    children.add(const SizedBox(height: 24));
    children.add(ExternalScoreHistory(
      questionId: widget.question.id,
      target: widget.gradeTarget,
    ));

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: children,
          ),
        ),
      ),
    );
  }

  Widget _buildIncompatible(
      BuildContext context, AppLocalizations l10n, ExternalConfig config) {
    final theme = Theme.of(context);
    final platforms = [
      for (final p in ExternalConfig.allPlatforms)
        if (config.appPlatforms.contains(p)) externalPlatformLabels[p]!,
    ].join(', ');
    return Card(
      elevation: 0,
      color: theme.colorScheme.surfaceContainerHigh,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              const Icon(Icons.devices_other, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(l10n.externalNotAvailableTitle,
                    style: theme.textTheme.titleSmall),
              ),
            ]),
            const SizedBox(height: 8),
            Text(l10n.externalNotAvailableBody(platforms)),
            const SizedBox(height: 16),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: 8,
              runSpacing: 8,
              children: [
                if (widget.onSkip != null)
                  OutlinedButton(
                    onPressed: widget.locked ? null : widget.onSkip,
                    child: Text(l10n.externalSkipForNow),
                  ),
                FilledButton(
                  onPressed: widget.locked
                      ? null
                      : () => setState(() => _practiseAnyway = true),
                  child: Text(l10n.externalPractiseAnyway),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildScoreEntry(BuildContext context, AppLocalizations l10n) {
    final theme = Theme.of(context);
    InputDecoration decoration(String label) => InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
          isDense: true,
        );
    final digitsOnly = [FilteringTextInputFormatter.digitsOnly];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l10n.externalScorePrompt, style: theme.textTheme.titleSmall),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: TextField(
                key: const ValueKey('externalCorrect'),
                controller: _correctController,
                focusNode: _correctFocus,
                onTap: collapseSelectionOnTap(_correctController),
                enabled: !widget.locked,
                keyboardType: TextInputType.number,
                inputFormatters: digitsOnly,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _submit(),
                decoration: decoration(l10n.externalCorrectLabel),
              ),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 8),
              child: Text('/'),
            ),
            Expanded(
              child: TextField(
                key: const ValueKey('externalTotal'),
                controller: _totalController,
                onTap: collapseSelectionOnTap(_totalController),
                enabled: !widget.locked,
                keyboardType: TextInputType.number,
                inputFormatters: digitsOnly,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _submit(),
                decoration: decoration(l10n.externalTotalLabel),
              ),
            ),
            const SizedBox(width: 12),
            FilledButton(
              onPressed: widget.locked ? null : _submit,
              child: Text(l10n.externalSubmit),
            ),
          ],
        ),
        if (_invalid) ...[
          const SizedBox(height: 8),
          Text(l10n.externalScoreInvalid,
              style: TextStyle(color: theme.colorScheme.error)),
        ],
      ],
    );
  }
}
