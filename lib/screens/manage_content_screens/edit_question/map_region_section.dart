import 'package:flutter/material.dart';
import 'package:leerlus/l10n/app_localizations.dart';
import 'package:leerlus/models/answer_configs.dart' show MapRegionConfig;
import 'package:leerlus/models/answer_state.dart';
import 'package:leerlus/models/answer_type.dart';
import 'package:leerlus/models/map_data.dart';
import 'package:leerlus/models/question_data.dart';
import 'package:leerlus/services/map_cache.dart';
import 'package:leerlus/widgets/map_region_widget.dart';

/// Notice that only the question and the region are editable, not the map.
class MapEditNotice extends StatelessWidget {
  const MapEditNotice({super.key});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Card(
      color: cs.secondaryContainer,
      elevation: 0,
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.info_outline, color: cs.onSecondaryContainer),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                AppLocalizations.of(context).mapEditNotice,
                style: TextStyle(color: cs.onSecondaryContainer),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Tapping a region makes it the answer. The map itself comes from an imported
/// pack.
class MapRegionSection extends StatefulWidget {
  final String? mapPath;
  final String regionId;

  /// See `MapData.forLayer`.
  final String? layer;
  final ValueChanged<String> onRegionChanged;

  const MapRegionSection({
    super.key,
    required this.mapPath,
    required this.regionId,
    this.layer,
    required this.onRegionChanged,
  });

  @override
  State<MapRegionSection> createState() => _MapRegionSectionState();
}

class _MapRegionSectionState extends State<MapRegionSection> {
  String? _regionName;

  @override
  void initState() {
    super.initState();
    final path = widget.mapPath;
    if (path != null && path.isNotEmpty) {
      MapCache().load(path).then((map) {
        if (mounted) {
          setState(() => _regionName =
              map.forLayer(widget.layer).region(widget.regionId)?.name);
        }
      }, onError: (Object _) {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final question = QuestionData(
      id: 'editor',
      questionVariants: const [''],
      answerType: AnswerType.mapRegion,
      imagePath: widget.mapPath,
      mapRegionConfig:
          MapRegionConfig(regionId: widget.regionId, layer: widget.layer),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l10n.mapRegionPickHint,
            style: Theme.of(context).textTheme.bodyMedium),
        const SizedBox(height: 4),
        Text(
          l10n.mapRegionSelected(_regionName ?? widget.regionId),
          style: Theme.of(context).textTheme.titleSmall,
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 360,
          child: MapRegionWidget(
            question: question,
            locked: false,
            answerState: AnswerState.unanswered,
            onAnswered: (_) {},
            onRegionPicked: (MapRegion region) {
              setState(() => _regionName = region.name);
              widget.onRegionChanged(region.id);
            },
          ),
        ),
        const SizedBox(height: 16),
      ],
    );
  }
}
