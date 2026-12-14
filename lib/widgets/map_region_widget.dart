import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:leerlus/l10n/app_localizations.dart';
import 'package:leerlus/models/answer_state.dart';
import 'package:leerlus/models/map_data.dart';
import 'package:leerlus/models/question_data.dart';
import 'package:leerlus/services/map_cache.dart';
import 'package:leerlus/services/map_tiles.dart';
import 'package:leerlus/services/settings_service.dart';

/// Screen distances the map's tap handling and drawing work in, in logical
/// pixels at any zoom.
const double _tapTolerancePx = 12;
const double _tinyRegionPx = 6;
const double _markerRadiusPx = 7;
const double _labelFontPx = 11;

/// Find the named region on a map: pinch or scroll to zoom, tap to answer. A
/// tap just off a coastline still counts for the nearest region, and regions
/// too small to hit at the current zoom get a marker.
///
/// The map is the offline outline map with landmarks (cities, roads, rivers),
/// or online map tiles under the outlines (see [SettingsService.mapOnline]).
/// Without a connection an online map shows the offline style until the tile
/// server answers again (see [MapTiles.reachable]).
/// Region borders can be hidden, to learn where a region is without seeing
/// its shape: [showBorders] decides, or in practice (null) a toggle on the map.
/// Once answered the borders always show.
///
/// After a wrong tap the tapped region turns red (with its name shown) and the
/// correct one green, and the view moves to the correct one. With borders
/// hidden, a tap on land that hits no answer is wrong too (a red dot marks
/// it); with borders shown only the answers count, so such a tap does nothing.
/// A tap in the sea never counts.
///
/// On a map shared by several quizzes only the question's layer shows (see
/// [MapData.forLayer]). The next question
/// on the same map starts from the view this one ended with; a question on
/// another map starts zoomed out (see [MapCache.viewFor]). The editor's
/// picker ([onRegionPicked] set) always starts zoomed out and stores no view.
///
/// A mouse wheel over the map only zooms it: the widget claims the scroll
/// event, so a page it sits in (the editor) does not scroll along.
class MapRegionWidget extends StatefulWidget {
  final QuestionData question;
  final Function(bool isCorrect) onAnswered;
  final bool locked;
  final AnswerState answerState;

  /// Whether region borders show before answering. Null: the practice
  /// setting decides, with a toggle on the map.
  final bool? showBorders;

  /// Called with the tapped region instead of grading, for the editor's
  /// region picker. Overrides [onAnswered] and keeps the map unlocked.
  final void Function(MapRegion region)? onRegionPicked;

  const MapRegionWidget({
    super.key,
    required this.question,
    required this.onAnswered,
    required this.locked,
    required this.answerState,
    this.showBorders,
    this.onRegionPicked,
  });

  @override
  State<MapRegionWidget> createState() => _MapRegionWidgetState();
}

class _MapRegionWidgetState extends State<MapRegionWidget>
    with SingleTickerProviderStateMixin {
  MapData? _map;
  Object? _error;
  MapRegion? _tapped;
  // A tap on land that hit no answer (borders hidden), in grid units.
  Offset? _missed;

  final _transform = TransformationController();
  // The zoom the painter draws at, updated in steps so panning (which leaves
  // the scale alone) never repaints the outlines.
  final _paintZoom = ValueNotifier<double>(1);
  late final AnimationController _flyController;
  Animation<Matrix4>? _fly;
  Matrix4? _flyEnd;

  // The view the last question on this map ended with, until the first
  // layout applies it to a view of another size.
  ({Matrix4 matrix, Size size})? _savedView;
  // The size of the view at the last layout, remembered with the matrix.
  Size? _viewSize;

  late bool _practiceBorders;
  late bool _online;

  final _labels = _LabelCache();

  String get _mapName => widget.question.imagePath ?? '';
  String get _targetId => widget.question.mapRegionConfig?.regionId ?? '';
  String? get _layer => widget.question.mapRegionConfig?.layer;
  bool get _picking => widget.onRegionPicked != null;
  bool get _answered => widget.answerState != AnswerState.unanswered;

  @override
  void initState() {
    super.initState();
    final settings = SettingsService();
    _practiceBorders = settings.practiceMapBorders;
    _online = settings.mapOnline;
    _flyController = AnimationController(
      vsync: this,
      duration: settings.animationsEnabled
          ? const Duration(milliseconds: 450)
          : Duration.zero,
    )..addListener(() {
        final fly = _fly;
        if (fly != null) _transform.value = fly.value;
      });
    // The editor's picker always starts zoomed out; only sessions carry a
    // view from one question to the next.
    _savedView = _picking ? null : MapCache().viewFor(_mapName);
    if (_savedView != null) _transform.value = _savedView!.matrix;
    _paintZoom.value = _transform.value.getMaxScaleOnAxis();
    _transform.addListener(_onTransform);
    MapTiles().reachable.addListener(_onReachable);
    // Already loaded (the usual case for the next question on a map): draw it
    // in the first frame, with no loading frame in between.
    _map = _mapName.isEmpty ? null : MapCache().peek(_mapName)?.forLayer(_layer);
    if (_mapName.isEmpty) {
      _error = 'no map';
    } else if (_map == null) {
      MapCache().load(_mapName).then((map) {
        if (mounted) setState(() => _map = map.forLayer(_layer));
      }, onError: (Object e) {
        if (mounted) setState(() => _error = e);
      });
    }
  }

  // Whether this map asked MapTiles to watch for the connection coming back.
  bool _watching = false;

  /// Watches for the connection only while online tiles are wanted, so the
  /// offline choice never sends a request.
  void _watchTiles(bool want) {
    if (want == _watching) return;
    _watching = want;
    want ? MapTiles().watch() : MapTiles().unwatch();
  }

  void _onReachable() {
    if (mounted) setState(() {});
  }

  void _onTransform() {
    final scale = _transform.value.getMaxScaleOnAxis();
    if ((scale / _paintZoom.value - 1).abs() > 0.12) _paintZoom.value = scale;
    _rememberView();
  }

  /// Stores the current view for the next question on this map. On every
  /// change rather than in [dispose]: a session swaps in the next question's
  /// widget (whose initState reads the view) before it disposes this one.
  void _rememberView() {
    final size = _viewSize;
    if (_picking || _mapName.isEmpty || size == null) return;
    // Mid-flight, remember where the reveal is going.
    final end = _flyEnd;
    final view =
        _flyController.isAnimating && end != null ? end : _transform.value;
    MapCache().rememberView(_mapName, view, size);
  }

  @override
  void dispose() {
    MapTiles().reachable.removeListener(_onReachable);
    _watchTiles(false);
    _transform.removeListener(_onTransform);
    _transform.dispose();
    _paintZoom.dispose();
    _flyController.dispose();
    _labels.dispose();
    super.dispose();
  }

  /// Where the map sits inside the viewer's [size]: fitted and centred.
  ({Offset origin, double scale}) _fit(MapData map, Size size) {
    final s = math.min(size.width / map.width, size.height / map.height);
    return (
      origin: Offset((size.width - map.width * s) / 2,
          (size.height - map.height * s) / 2),
      scale: s,
    );
  }

  /// [view], made for a viewer of size [from], for one of size [to]: the same
  /// map point in the centre at the same on-screen scale.
  Matrix4 _carryView(MapData map, Matrix4 view, Size from, Size to) {
    final f0 = _fit(map, from), f1 = _fit(map, to);
    final inverse = Matrix4.tryInvert(view) ?? Matrix4.identity();
    final sceneCentre =
        MatrixUtils.transformPoint(inverse, from.center(Offset.zero));
    final grid = (sceneCentre - f0.origin) / f0.scale;
    final zoom = (view.getMaxScaleOnAxis() * f0.scale / f1.scale)
        .clamp(1.0, _maxScale)
        .toDouble();
    final scene = f1.origin + grid * f1.scale;
    final c = to.center(Offset.zero);
    return Matrix4.identity()
      ..translateByDouble(c.dx - scene.dx * zoom, c.dy - scene.dy * zoom, 0, 1)
      ..scaleByDouble(zoom, zoom, 1, 1);
  }

  List<MapRegion> _tinyRegions(MapData map, double pxPerUnit) => [
        for (final r in map.regions)
          if (r.bounds.longestSide * pxPerUnit < _tinyRegionPx) r,
      ];

  void _handleTap(TapUpDetails details, Size size) {
    final map = _map;
    if (map == null) return;
    if (widget.locked && !_picking) return;

    final fit = _fit(map, size);
    final zoom = _transform.value.getMaxScaleOnAxis();
    final pxPerUnit = fit.scale * zoom;
    final scene = _transform.toScene(details.localPosition);
    final point = (scene - fit.origin) / fit.scale;
    final hit = map.hitTest(
      point,
      tolerance: _tapTolerancePx / pxPerUnit,
      markerRegions: _tinyRegions(map, pxPerUnit),
      markerRadius: _markerRadiusPx / pxPerUnit,
    );
    if (hit == null) {
      // With borders shown every answer is in sight, so a tap beside them is
      // no answer. Hidden, a tap on land that hits none is a miss. The sea
      // never counts.
      final hidden = !(widget.showBorders ?? _practiceBorders);
      if (_picking || !hidden || !map.onLand(point)) return;
      setState(() => _missed = point);
      _revealTarget(map, size);
      widget.onAnswered(false);
      return;
    }

    if (_picking) {
      setState(() => _tapped = hit);
      widget.onRegionPicked!(hit);
      return;
    }

    final correct = hit.id == _targetId;
    setState(() => _tapped = hit);
    if (!correct) _revealTarget(map, size);
    widget.onAnswered(correct);
  }

  /// Moves the view so the correct region is on screen and big enough to see,
  /// unless it already is. It favours the overview: it zooms out rather than
  /// in, and zooms in only as far as a region too small to make out needs.
  void _revealTarget(MapData map, Size size) {
    final target = map.region(_targetId);
    if (target == null) return;
    final fit = _fit(map, size);
    final current = _transform.value;
    final zoom = current.getMaxScaleOnAxis();
    final sceneRect = Rect.fromLTRB(
      fit.origin.dx + target.bounds.left * fit.scale,
      fit.origin.dy + target.bounds.top * fit.scale,
      fit.origin.dx + target.bounds.right * fit.scale,
      fit.origin.dy + target.bounds.bottom * fit.scale,
    );
    final viewport = Offset.zero & size;
    final onScreen = MatrixUtils.transformRect(current, sceneRect);
    final visible = viewport.deflate(8).contains(onScreen.topLeft) &&
        viewport.deflate(8).contains(onScreen.bottomRight);
    if (visible && onScreen.longestSide >= _revealMinPx) return;

    final sceneSide = math.max(sceneRect.longestSide, 1e-6);
    // Just big enough to make out.
    final legible = _revealMinPx / sceneSide;
    // A wide view: the region about a tenth of it.
    final overview = size.shortestSide / 10 / sceneSide;
    // Off screen: keep the zoom unless it is closer than the overview. Only
    // ever zoom in to make a tiny region legible. Never past the whole map.
    final scale = math
        .max(visible ? zoom : math.min(zoom, overview), legible)
        .clamp(1.0, _maxScale)
        .toDouble();
    final c = sceneRect.center;
    final end = Matrix4.identity()
      ..translateByDouble(
          size.width / 2 - c.dx * scale, size.height / 2 - c.dy * scale, 0, 1)
      ..scaleByDouble(scale, scale, 1, 1);
    if (scale == zoom && visible) return;
    _flyEnd = end;
    _fly = Matrix4Tween(begin: current.clone(), end: end).animate(
        CurvedAnimation(parent: _flyController, curve: Curves.easeInOutCubic));
    _flyController.forward(from: 0);
    _rememberView();
  }

  static const double _maxScale = 60;

  /// The on-screen size a revealed region gets at least.
  static const double _revealMinPx = 24;

  void _toggleBorders() {
    setState(() => _practiceBorders = !_practiceBorders);
    unawaited(SettingsService().setPracticeMapBorders(_practiceBorders));
  }

  void _toggleOnline() {
    setState(() => _online = !_online);
    unawaited(SettingsService().setMapOnline(_online));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final map = _map;
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Text(l10n.mapRegionNoMap,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.red)),
        ),
      );
    }
    if (map == null) {
      return const Center(child: CircularProgressIndicator());
    }
    if (!_picking && map.region(_targetId) == null) {
      return Center(
        child: Text(l10n.mapRegionMissingRegion(_targetId),
            style: const TextStyle(color: Colors.red)),
      );
    }

    final correct = widget.answerState == AnswerState.correct;
    final practiceToggle = !_picking && widget.showBorders == null;
    final borders =
        _picking || _answered || (widget.showBorders ?? _practiceBorders);
    final geo = map.geo;
    // Online chosen but no connection: the offline style, flagged on the button.
    _watchTiles(_online && geo != null);
    final noConnection = _online && !MapTiles().reachable.value;
    final online = _online && geo != null && !noConnection;
    final cs = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final colors = _MapColors(
      sea: dark ? const Color(0xFF16222E) : const Color(0xFFDCEAF4),
      context: dark ? const Color(0xFF3A3F44) : const Color(0xFFD9D9D6),
      land: dark ? const Color(0xFF5B6168) : const Color(0xFFF6F1E4),
      border: dark ? const Color(0xFF1B1E22) : const Color(0xFF6E6A60),
      road: dark ? const Color(0xFF8A7F6A) : const Color(0xFFE0B989),
      river: dark ? const Color(0xFF4F7FA6) : const Color(0xFF9CC3E4),
      water: dark ? const Color(0xFF5E9BD0) : const Color(0xFF5A9BD8),
      relief: dark ? const Color(0xFF8A7556) : const Color(0xFFD2B48C),
      label: dark ? const Color(0xFFE6E6E6) : const Color(0xFF3B3B3B),
      halo: dark ? const Color(0xFF16222E) : Colors.white,
      // Saturated, so it never reads as OSM's pale forest and park greens.
      correct: const Color(0xFF00C853),
      wrong: Colors.red.shade400,
      picked: cs.primary,
    );

    // Wrong: tapped red and target green. Right: target green. Picking: the
    // picked region (before any tap, the question's current one) in the
    // primary colour.
    final pickedId = _tapped?.id ?? _targetId;
    final highlights = <String, Color>{
      if (_picking && pickedId.isNotEmpty) pickedId: colors.picked,
      if (!_picking && _answered) _targetId: colors.correct,
      if (!_picking && _answered && !correct && _tapped != null)
        _tapped!.id: colors.wrong,
    };

    final label = _picking
        ? (_tapped ?? map.region(_targetId))?.name
        :(_answered && !correct && _tapped != null)
            ? l10n.mapRegionYouTapped(_tapped!.name)
            : null;

    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: ColoredBox(
          color: colors.sea,
          child: LayoutBuilder(builder: (context, constraints) {
            final size = constraints.biggest;
            _applySavedView(map, size);
            _revealPickedOnce(map, size);
            final fit = _fit(map, size);
            final buttons = <Widget>[
              if (practiceToggle)
                _MapButton(
                  icon: _practiceBorders
                      ? Icons.border_outer
                      : Icons.border_clear,
                  tooltip: _practiceBorders
                      ? l10n.mapBordersHide
                      : l10n.mapBordersShow,
                  onPressed: _toggleBorders,
                ),
              if (geo != null)
                _MapButton(
                  icon: noConnection
                      ? Icons.cloud_off
                      : _online
                          ? Icons.layers
                          : Icons.layers_outlined,
                  tooltip: noConnection
                      ? l10n.mapOfflineNoConnection
                      : _online
                          ? l10n.mapBackgroundOffline
                          : l10n.mapBackgroundOnline,
                  onPressed: _toggleOnline,
                ),
            ];
            return Stack(
              fit: StackFit.expand,
              children: [
                // InteractiveViewer zooms on the wheel without going through
                // the pointer signal resolver, so an enclosing Scrollable
                // would scroll too. Claiming the event here (the deepest
                // registration wins) leaves the zoom to the viewer alone.
                Listener(
                  onPointerSignal: (event) {
                    if (event is PointerScrollEvent) {
                      GestureBinding.instance.pointerSignalResolver
                          .register(event, (_) {});
                    }
                  },
                  child: InteractiveViewer(
                  transformationController: _transform,
                  minScale: 1,
                  maxScale: _maxScale,
                  clipBehavior: Clip.hardEdge,
                  onInteractionStart: (_) => _flyController.stop(),
                  child: SizedBox.fromSize(
                    size: size,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (online)
                          RepaintBoundary(
                            child: CustomPaint(
                              painter: _TilePainter(
                                geo: geo,
                                origin: fit.origin,
                                fitScale: fit.scale,
                                transform: _transform,
                                viewport: size,
                              ),
                            ),
                          ),
                        RepaintBoundary(
                          child: CustomPaint(
                            painter: _MapPainter(
                              map: map,
                              origin: fit.origin,
                              fitScale: fit.scale,
                              zoom: _paintZoom,
                              colors: colors,
                              highlights: highlights,
                              borders: borders,
                              online: online,
                              labels: _labels,
                              missed: _answered ? _missed : null,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  ),
                ),
                GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onTapUp: (d) => _handleTap(d, size),
                ),
                if (label != null)
                  Positioned(
                    left: 8,
                    right: buttons.isEmpty ? 8 : 52,
                    top: 8,
                    child: IgnorePointer(
                      child: Center(
                        child: Material(
                          color: (_picking ? colors.picked : colors.wrong)
                              .withValues(alpha: 0.92),
                          borderRadius: BorderRadius.circular(8),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 6),
                            child: Text(
                              label,
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w600),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                if (buttons.isNotEmpty)
                  Positioned(
                    top: 6,
                    right: 6,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (final b in buttons)
                          Padding(
                              padding: const EdgeInsets.only(bottom: 6),
                              child: b),
                      ],
                    ),
                  ),
                if (online)
                  Positioned(
                    left: 0,
                    bottom: 0,
                    child: IgnorePointer(
                      child: ColoredBox(
                        color: Colors.white.withValues(alpha: 0.7),
                        child: const Padding(
                          padding:
                              EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                          child: Text(MapTiles.attribution,
                              style: TextStyle(
                                  fontSize: 9, color: Color(0xFF333333))),
                        ),
                      ),
                    ),
                  ),
              ],
            );
          }),
        ),
      ),
    );
  }

  bool _revealedPicked = false;

  /// In the editor, brings the question's current region into view once, in
  /// case the view this map was left with does not show it (or shows it too
  /// small to see). After the saved view is applied, so it starts from there.
  void _revealPickedOnce(MapData map, Size size) {
    if (!_picking || _revealedPicked) return;
    _revealedPicked = true;
    if (map.region(_targetId) == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _revealTarget(map, size);
    });
  }

  /// Records the layout [size], and on the first layout carries the saved
  /// view over when it was made for a view of another size. A matching size
  /// was already applied in [initState], so the map does not move at all.
  void _applySavedView(MapData map, Size size) {
    if (_viewSize == size) return;
    _viewSize = size;
    final saved = _savedView;
    _savedView = null;
    if (saved == null || saved.size == size) {
      _rememberView();
      return;
    }
    final carried = _carryView(map, saved.matrix, saved.size, size);
    // Not during build: the viewer listens to the controller. Its listener
    // then remembers the carried view.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _transform.value = carried;
    });
  }
}

class _MapButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  const _MapButton(
      {required this.icon, required this.tooltip, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Material(
      color: cs.surface.withValues(alpha: 0.9),
      shape: const CircleBorder(),
      elevation: 2,
      child: IconButton(
        icon: Icon(icon, size: 20),
        tooltip: tooltip,
        visualDensity: VisualDensity.compact,
        constraints: const BoxConstraints.tightFor(width: 38, height: 38),
        padding: EdgeInsets.zero,
        onPressed: onPressed,
      ),
    );
  }
}

class _MapColors {
  final Color sea, context, land, border, road, river, water, relief, label, halo;
  final Color correct, wrong, picked;

  const _MapColors({
    required this.sea,
    required this.context,
    required this.land,
    required this.border,
    required this.road,
    required this.river,
    required this.water,
    required this.relief,
    required this.label,
    required this.halo,
    required this.correct,
    required this.wrong,
    required this.picked,
  });
}

/// Laid-out place labels, kept across repaints (one per place and colour).
class _LabelCache {
  final _painters = <MapPlace, TextPainter>{};
  Color? _color;

  TextPainter get(MapPlace place, Color color, Color halo) {
    if (_color != color) {
      dispose();
      _color = color;
    }
    return _painters.putIfAbsent(place, () {
      return TextPainter(
        text: TextSpan(
          text: place.name,
          style: TextStyle(
            fontSize: _labelFontPx,
            color: color,
            fontWeight: place.rank <= 3 ? FontWeight.w600 : FontWeight.w400,
            shadows: [
              Shadow(color: halo, blurRadius: 2),
              Shadow(color: halo, blurRadius: 3),
            ],
          ),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout();
    });
  }

  void dispose() {
    for (final p in _painters.values) {
      p.dispose();
    }
    _painters.clear();
  }
}

class _MapPainter extends CustomPainter {
  final MapData map;
  final Offset origin;
  final double fitScale;
  final ValueNotifier<double> zoom;
  final _MapColors colors;
  final Map<String, Color> highlights;
  final bool borders;
  final bool online;
  final _LabelCache labels;
  final Offset? missed;

  _MapPainter({
    required this.map,
    required this.origin,
    required this.fitScale,
    required this.zoom,
    required this.colors,
    required this.highlights,
    required this.borders,
    required this.online,
    required this.labels,
    this.missed,
  }) : super(repaint: zoom);

  @override
  void paint(Canvas canvas, Size size) {
    final pxPerUnit = fitScale * zoom.value;
    // One logical pixel, in grid units, at the current zoom.
    final px = 1 / pxPerUnit;

    canvas.save();
    canvas.translate(origin.dx, origin.dy);
    canvas.scale(fitScale);

    // Places (cities) sit on the country's land, which is then the context:
    // drawn as land, and the places themselves only with borders on.
    final points = map.points;
    // Styled layers (rivers, lakes, mountain ranges of a continent) lie on
    // the land too, and always show: the question is which one is which.
    final style = map.style;
    final styled = style == null
        ? null
        : (style == MapLayerOptions.water ? colors.water : colors.relief);
    if (online) {
      // The tiles are the map: dim the land outside the quiz a little, and
      // tint the answer regions so the tiles still show through.
      if (!points && styled == null) {
        canvas.drawPath(
            map.context, Paint()..color = Colors.black.withValues(alpha: 0.12));
      }
      if (styled != null) _paintStyled(canvas, styled.withValues(alpha: 0.6), px);
      for (final e in highlights.entries) {
        final r = map.region(e.key);
        if (r != null) {
          canvas.drawPath(r.path, Paint()..color = e.value.withValues(alpha: 0.6));
        }
      }
    } else {
      canvas.drawPath(map.context,
          Paint()..color = points || styled != null ? colors.land : colors.context);
      if (styled != null) {
        _paintStyled(canvas, styled, px);
      } else if (!points || borders) {
        final land = Paint()
          ..color = points ? colors.border.withValues(alpha: 0.18) : colors.land;
        for (final r in map.regions) {
          canvas.drawPath(r.path, land);
        }
      }
      for (final e in highlights.entries) {
        final r = map.region(e.key);
        if (r != null) canvas.drawPath(r.path, Paint()..color = e.value);
      }
      final line = Paint()
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round;
      canvas.drawPath(
          map.rivers,
          line
            ..color = colors.river
            ..strokeWidth = 1.1 * px);
      canvas.drawPath(
          map.roads,
          line
            ..color = colors.road
            ..strokeWidth = 1.1 * px);
    }

    if (borders) {
      final border = Paint()
        ..color = online ? const Color(0xFF3C3C3C) : colors.border
        ..style = PaintingStyle.stroke
        ..strokeWidth = (online ? 1.2 : 0.8) * px
        ..strokeJoin = StrokeJoin.round;
      for (final r in map.regions) {
        canvas.drawPath(r.path, border);
      }

      // Markers for regions too small to tap at this zoom.
      final markerFill = Paint();
      final markerStroke = Paint()
        ..color = colors.border
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2 * px;
      for (final r in map.regions) {
        if (r.bounds.longestSide * pxPerUnit >= _tinyRegionPx) continue;
        markerFill.color =
            (highlights[r.id] ?? colors.land).withValues(alpha: 0.85);
        final c = r.bounds.center;
        canvas.drawCircle(c, (_markerRadiusPx - 2) * px, markerFill);
        canvas.drawCircle(c, (_markerRadiusPx - 2) * px, markerStroke);
      }
    }

    // Outline the highlighted regions on top of everything, with a white halo,
    // so they stand out from whatever lies beneath (forest tiles, water, the
    // tint itself). Highlights only exist after answering or while picking,
    // so this gives nothing away when borders are hidden.
    if (highlights.isNotEmpty) {
      final halo = Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5 * px
        ..strokeJoin = StrokeJoin.round;
      final edge = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3 * px
        ..strokeJoin = StrokeJoin.round;
      for (final e in highlights.entries) {
        final r = map.region(e.key);
        if (r == null) continue;
        canvas.drawPath(r.path, halo);
        canvas.drawPath(r.path, edge..color = e.value);
      }
    }

    if (!online) _paintPlaces(canvas, pxPerUnit);

    final miss = missed;
    if (miss != null) {
      canvas.drawCircle(miss, 6 * px, Paint()..color = Colors.white);
      canvas.drawCircle(miss, 4.5 * px, Paint()..color = colors.wrong);
    }
    canvas.restore();
  }

  /// City dots and names at a constant screen size, most important first,
  /// leaving out any label that would overlap one already placed.
  /// The regions of a styled layer in [color], each also outlined 2 px wide
  /// so a thin river or a small lake stays visible when zoomed out.
  void _paintStyled(Canvas canvas, Color color, double px) {
    final fill = Paint()..color = color;
    final edge = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2 * px
      ..strokeJoin = StrokeJoin.round;
    for (final r in map.regions) {
      canvas.drawPath(r.path, fill);
      canvas.drawPath(r.path, edge);
    }
  }

  void _paintPlaces(Canvas canvas, double pxPerUnit) {
    if (map.places.isEmpty) return;
    final px = 1 / pxPerUnit;
    final placed = <Rect>[];
    final dot = Paint()..color = colors.label;
    final dotHalo = Paint()..color = colors.halo;
    for (final place in map.places) {
      final tp = labels.get(place, colors.label, colors.halo);
      final p = place.position;
      // The label's box in grid units, right of the dot, plus a margin.
      final box = Rect.fromLTWH(
        p.dx - 3 * px,
        p.dy - tp.height / 2 * px,
        (tp.width + 8) * px,
        tp.height * px,
      ).inflate(2 * px);
      if (placed.any(box.overlaps)) continue;
      placed.add(box);
      canvas.drawCircle(p, 2.6 * px, dotHalo);
      canvas.drawCircle(p, 1.8 * px, dot);
      canvas.save();
      canvas.translate(p.dx, p.dy);
      canvas.scale(px);
      tp.paint(canvas, Offset(5, -tp.height / 2));
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_MapPainter old) =>
      old.map != map ||
      old.origin != origin ||
      old.fitScale != fitScale ||
      old.colors.land != colors.land ||
      old.borders != borders ||
      old.online != online ||
      old.missed != missed ||
      !_sameHighlights(old.highlights, highlights);

  static bool _sameHighlights(Map<String, Color> a, Map<String, Color> b) {
    if (a.length != b.length) return false;
    for (final e in a.entries) {
      if (b[e.key] != e.value) return false;
    }
    return true;
  }
}

/// Online map tiles under the outlines. Repaints on every pan and zoom (it
/// only draws images) and when a tile arrives, and asks [MapTiles] for the
/// tiles in view, nearest the centre first.
class _TilePainter extends CustomPainter {
  final MapGeo geo;
  final Offset origin;
  final double fitScale;
  final TransformationController transform;
  final Size viewport;

  _TilePainter({
    required this.geo,
    required this.origin,
    required this.fitScale,
    required this.transform,
    required this.viewport,
  }) : super(repaint: Listenable.merge([transform, MapTiles()]));

  /// Most tiles drawn at once; past it a coarser zoom is used.
  static const _maxTiles = 48;
  /// Ancestor levels tried for a stand-in while a tile loads.
  static const _maxFallback = 5;

  Offset _toScene(double mx, double my) =>
      origin + geo.toGrid(mx, my) * fitScale;

  (double, double) _toMercator(Offset scene) =>
      geo.toMercator((scene - origin) / fitScale);

  @override
  void paint(Canvas canvas, Size size) {
    final m = transform.value;
    final zoom = m.getMaxScaleOnAxis();
    final inverse = Matrix4.tryInvert(m) ?? Matrix4.identity();
    final visible =
        MatrixUtils.transformRect(inverse, Offset.zero & viewport);
    final (mx0, my0) = _toMercator(visible.topLeft);
    final (mx1, my1) = _toMercator(visible.bottomRight);
    final (cx, cy) = _toMercator(visible.center);

    var z = TileMath.zoomFor(geo.scale * fitScale * zoom);
    late TileKey a, b;
    while (true) {
      a = TileMath.tileAt(z, mx0, my0);
      b = TileMath.tileAt(z, mx1, my1);
      if ((b.x - a.x + 1) * (b.y - a.y + 1) <= _maxTiles || z == 0) break;
      z--;
    }

    final tiles = MapTiles();
    final paint = Paint()..filterQuality = FilterQuality.medium;
    final wanted = <TileKey>[];
    final span = TileMath.tileSpan(z);
    // A hair of overlap hides seams between neighbouring tiles.
    final seam = 0.5 / zoom;
    for (var y = a.y; y <= b.y; y++) {
      for (var x = a.x; x <= b.x; x++) {
        final key = TileKey(z, x, y);
        final (ox, oy) = TileMath.origin(key);
        final dst = Rect.fromPoints(
                _toScene(ox, oy), _toScene(ox + span, oy + span))
            .inflate(seam);
        final img = tiles.peek(key);
        if (img != null) {
          canvas.drawImageRect(
              img,
              Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
              dst,
              paint);
          continue;
        }
        wanted.add(key);
        // Meanwhile, the nearest loaded ancestor's part of it, scaled up.
        for (var up = 1; up <= _maxFallback && up <= z; up++) {
          final anc = TileKey(z - up, x >> up, y >> up);
          final aimg = tiles.peek(anc);
          if (aimg == null) continue;
          final part = aimg.width / (1 << up);
          final src = Rect.fromLTWH(
            (x - (anc.x << up)) * part,
            (y - (anc.y << up)) * part,
            part,
            part,
          );
          canvas.drawImageRect(aimg, src, dst, paint);
          break;
        }
      }
    }
    final centre = TileMath.tileAt(z, cx, cy);
    int distance(TileKey k) =>
        (k.x - centre.x).abs() + (k.y - centre.y).abs();
    wanted.sort((p, q) => distance(p).compareTo(distance(q)));
    // Requests start outside paint. Always sent, also when nothing is
    // missing, so tiles queued for an earlier view are dropped.
    scheduleMicrotask(() => tiles.want(wanted));
  }

  @override
  bool shouldRepaint(_TilePainter old) =>
      old.geo != geo ||
      old.origin != origin ||
      old.fitScale != fitScale ||
      old.viewport != viewport;
}
