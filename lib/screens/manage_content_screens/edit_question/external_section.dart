import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:leerlus/l10n/app_localizations.dart';
import 'package:leerlus/models/answer_configs.dart';
import 'package:leerlus/services/srs_service.dart';
import 'package:leerlus/utils/text_field_selection_fix.dart';
import 'package:leerlus/widgets/external_quiz_widget.dart';
import 'package:leerlus/widgets/external_score_history.dart';

class ExternalSection extends StatelessWidget {
  final TextEditingController urlController;
  final TextEditingController appController;
  final TextEditingController itemCountController;
  final Set<String> appPlatforms;
  final ValueChanged<Set<String>> onAppPlatformsChanged;

  /// The question being edited, for its score history. Null in add mode.
  final String? questionId;

  const ExternalSection({
    super.key,
    required this.urlController,
    required this.appController,
    required this.itemCountController,
    required this.appPlatforms,
    required this.onAppPlatformsChanged,
    this.questionId,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final target = SrsService().externalGradeTarget;
    int pct(double minus) => ((target - minus) * 100).round();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.externalSectionHelp,
          style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: urlController,
          onTap: collapseSelectionOnTap(urlController),
          keyboardType: TextInputType.url,
          decoration: InputDecoration(
            labelText: l10n.externalUrlLabel,
            hintText: 'https://',
            prefixIcon: const Icon(Icons.public),
            border: const OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: appController,
          onTap: collapseSelectionOnTap(appController),
          minLines: 1,
          maxLines: 4,
          decoration: InputDecoration(
            labelText: l10n.externalAppLabel,
            hintText: l10n.externalAppHint,
            prefixIcon: const Icon(Icons.apps),
            border: const OutlineInputBorder(),
          ),
        ),
        ValueListenableBuilder<TextEditingValue>(
          valueListenable: appController,
          builder: (context, value, _) {
            if (value.text.trim().isEmpty) return const SizedBox.shrink();
            return Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l10n.externalAppPlatformsLabel,
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final p in ExternalConfig.allPlatforms)
                        FilterChip(
                          label: Text(externalPlatformLabels[p]!),
                          selected: appPlatforms.contains(p),
                          onSelected: (on) => onAppPlatformsChanged(
                            on
                                ? {...appPlatforms, p}
                                : ({...appPlatforms}..remove(p)),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            );
          },
        ),
        const SizedBox(height: 12),
        SizedBox(
          width: 200,
          child: TextFormField(
            controller: itemCountController,
            onTap: collapseSelectionOnTap(itemCountController),
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: InputDecoration(
              labelText: l10n.externalItemCountLabel,
              border: const OutlineInputBorder(),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          l10n.externalGradingInfo(pct(0), pct(0.1), pct(0.2)),
          style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
        if (questionId != null) ...[
          const SizedBox(height: 16),
          ExternalScoreHistory(questionId: questionId!, target: target),
        ],
      ],
    );
  }
}
