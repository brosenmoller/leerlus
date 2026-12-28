import 'package:flutter/material.dart';
import 'package:leerlus/widgets/folder_breadcrumbs.dart';

/// Names the route `<kind>:<folderId>` (root: `<kind>:`), so a breadcrumb tap
/// can find it on the navigator stack.
MaterialPageRoute<T> folderRoute<T>(
        String kind, String? folderId, WidgetBuilder builder) =>
    MaterialPageRoute<T>(
      settings: RouteSettings(name: '$kind:${folderId ?? ''}'),
      builder: builder,
    );

/// Appears without a transition, for ancestors pushed beneath a target.
class _InstantFolderRoute<T> extends MaterialPageRoute<T> {
  _InstantFolderRoute({required super.builder, required super.settings});

  @override
  Duration get transitionDuration => Duration.zero;
}

/// Folder ids from below the root down to [targetId]. Empty for the root.
List<String> crumbIdsTo(List<Crumb> path, String? targetId) => targetId == null
    ? const []
    : [...path.takeWhile((c) => c.id != targetId).map((c) => c.id), targetId];

/// Opens the last folder of [path] (ids below the root; empty = root) with
/// exactly its ancestors beneath it, so back always goes one level up.
///
/// Pops folder routes down to one on the path, never past a non-folder route,
/// then pushes what is missing.
void openFolderPath(
  BuildContext context, {
  required String kind,
  required List<String> path,
  required Widget Function(String? id) build,
}) {
  final prefix = '$kind:';
  final ids = <String?>[null, ...path];
  final names = [for (final id in ids) '$prefix${id ?? ''}'];
  // [context] belongs to a route that may be popped.
  final navigator = Navigator.of(context);
  String? reached;
  navigator.popUntil((route) {
    final name = route.settings.name;
    final stop =
        name == null || !name.startsWith(prefix) || names.contains(name);
    if (stop) reached = name;
    return stop;
  });
  final from = names.indexOf(reached ?? '') + 1;
  for (var i = from; i < ids.length; i++) {
    final id = ids[i];
    final settings = RouteSettings(name: names[i]);
    navigator.push(i == ids.length - 1
        ? MaterialPageRoute<void>(settings: settings, builder: (_) => build(id))
        : _InstantFolderRoute<void>(
            settings: settings, builder: (_) => build(id)));
  }
}
