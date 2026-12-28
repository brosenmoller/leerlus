import 'package:flutter/material.dart';

/// On narrower screens the path does not fit the app bar.
const double kBreadcrumbMinWidth = 840;

bool showBreadcrumbs(BuildContext context) =>
    MediaQuery.sizeOf(context).width >= kBreadcrumbMinWidth;

typedef Crumb = ({String id, String title});

/// The folders from below the root down to [id]. The visited set guards against
/// a parent cycle.
List<Crumb> ancestorPath(
  String? id, {
  required String? Function(String id) parentOf,
  required String? Function(String id) titleOf,
}) {
  final path = <Crumb>[];
  final visited = <String>{};
  var current = id;
  while (current != null && visited.add(current)) {
    final title = titleOf(current);
    if (title == null) break;
    path.insert(0, (id: current, title: title));
    current = parentOf(current);
  }
  return path;
}

/// A scrolling "Root > Folder > Subfolder" row. The last crumb is not tappable;
/// [onTap] gets null for the root.
class FolderBreadcrumbs extends StatefulWidget {
  final String rootLabel;
  final List<Crumb> path;
  final ValueChanged<String?> onTap;

  /// Default to the primary color and the regular text color.
  final Color? linkColor;
  final Color? currentColor;

  const FolderBreadcrumbs({
    super.key,
    required this.rootLabel,
    required this.path,
    required this.onTap,
    this.linkColor,
    this.currentColor,
  });

  /// For use as an app bar's `bottom`.
  static const double height = 44;

  @override
  State<FolderBreadcrumbs> createState() => _FolderBreadcrumbsState();
}

class _FolderBreadcrumbsState extends State<FolderBreadcrumbs> {
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollToEnd();
  }

  @override
  void didUpdateWidget(FolderBreadcrumbs oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.path.length != widget.path.length) _scrollToEnd();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// Keeps the last crumb in view.
  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _scroll.hasClients) {
        _scroll.jumpTo(_scroll.position.maxScrollExtent);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final linkColor = widget.linkColor ?? theme.colorScheme.primary;
    final currentColor = widget.currentColor;
    final path = widget.path;

    Widget crumb({required Widget child, VoidCallback? onTap}) => InkWell(
          borderRadius: BorderRadius.circular(6),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
            child: child,
          ),
        );
    TextStyle? style(bool isCurrent) => isCurrent
        ? theme.textTheme.bodyMedium
            ?.copyWith(fontWeight: FontWeight.w700, color: currentColor)
        : theme.textTheme.bodyMedium?.copyWith(color: linkColor);

    final children = <Widget>[
      crumb(
        onTap: path.isEmpty ? null : () => widget.onTap(null),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.home_outlined,
                size: 18, color: path.isEmpty ? currentColor : linkColor),
            const SizedBox(width: 4),
            Text(widget.rootLabel, style: style(path.isEmpty)),
          ],
        ),
      ),
    ];
    for (var i = 0; i < path.length; i++) {
      final c = path[i];
      final isCurrent = i == path.length - 1;
      children
        ..add(Icon(Icons.chevron_right,
            size: 18, color: (currentColor ?? Colors.grey).withValues(alpha: 0.6)))
        ..add(crumb(
          onTap: isCurrent ? null : () => widget.onTap(c.id),
          child: Text(c.title, style: style(isCurrent)),
        ));
    }

    return SizedBox(
      height: FolderBreadcrumbs.height,
      child: Align(
        alignment: Alignment.centerLeft,
        child: SingleChildScrollView(
          controller: _scroll,
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(10, 0, 10, 6),
          child: Row(children: children),
        ),
      ),
    );
  }
}
