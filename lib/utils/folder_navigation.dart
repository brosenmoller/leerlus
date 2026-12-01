import 'package:flutter/material.dart';
import 'package:leerlus/widgets/folder_breadcrumbs.dart';

/// Folder screens push one route per folder. Naming those routes
/// `<kind>:<folderId>` (root: `<kind>:`) lets a breadcrumb tap find the
/// target, or its nearest ancestor, on the navigator stack.
MaterialPageRoute<T> folderRoute<T>(
        String kind, String? folderId, WidgetBuilder builder) =>
    MaterialPageRoute<T>(
      settings: RouteSettings(name: '$kind:${folderId ?? ''}'),
      builder: builder,
    );

/// A folder route that appears without an entry transition. Used for the
/// ancestors [openFolderPath] slides in beneath the target, so only the target
/// animates. Popping it later still animates normally.
class _InstantFolderRoute<T> extends MaterialPageRoute<T> {
  _InstantFolderRoute({required super.builder, required super.settings});

  @override
  Duration get transitionDuration => Duration.zero;
}

/// The folder ids from the root down to [targetId] (root excluded, target
/// last), cut from a breadcrumb [path]. Empty for the root.
List<String> crumbIdsTo(List<Crumb> path, String? targetId) => targetId == null
    ? const []
    : [...path.takeWhile((c) => c.id != targetId).map((c) => c.id), targetId];

/// Opens the folder at the end of [path] (folder ids from the root down, root
/// excluded; empty = the root itself) so that the stack beneath it is exactly
/// its ancestors. Back then always goes one level up, no matter how the user
/// got there (a breadcrumb jump, a search hit).
///
/// Pops folder routes until it reaches one on the path or any non-folder
/// route (home, a search page), which is never popped. Everything on the path
/// above that is pushed: the ancestors instantly, the target with its normal
/// transition.
void openFolderPath(
  BuildContext context, {
  required String kind,
  required List<String> path,
  required Widget Function(String? id) build,
}) {
  final prefix = '$kind:';
  final ids = <String?>[null, ...path];
  final names = [for (final id in ids) '$prefix${id ?? ''}'];
  // Grab the navigator first: [context] belongs to a route that may be popped.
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
