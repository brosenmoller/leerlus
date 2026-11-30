import 'package:flutter/material.dart';

/// Folder screens push one route per folder. Naming those routes
/// `<kind>:<folderId>` (root: `<kind>:`) lets a breadcrumb tap find the
/// target, or its nearest ancestor, on the navigator stack.
MaterialPageRoute<T> folderRoute<T>(
        String kind, String? folderId, WidgetBuilder builder) =>
    MaterialPageRoute<T>(
      settings: RouteSettings(name: '$kind:${folderId ?? ''}'),
      builder: builder,
    );

/// Navigates to the folder [targetId] (null = root) from a breadcrumb.
///
/// Pops folder routes until it reaches the target, one of its ancestors
/// ([ancestorIds], the root is always included) or any non-folder route
/// (home, a search page). If that isn't the target itself, which happens when
/// the current folder was opened straight from search, it pushes the target.
/// Back from there still walks up whatever real ancestors are on the stack,
/// and nothing below a non-folder screen is ever popped.
void openFolderCrumb(
  BuildContext context, {
  required String kind,
  required String? targetId,
  required Iterable<String> ancestorIds,
  required WidgetBuilder buildTarget,
}) {
  final prefix = '$kind:';
  final target = '$prefix${targetId ?? ''}';
  final stopAt = {target, prefix, for (final id in ancestorIds) '$prefix$id'};
  // Grab the navigator first: [context] belongs to a route that is popped.
  final navigator = Navigator.of(context);
  String? reached;
  navigator.popUntil((route) {
    final name = route.settings.name;
    final stop = name == null || !name.startsWith(prefix) || stopAt.contains(name);
    if (stop) reached = name;
    return stop;
  });
  if (reached != target) {
    navigator.push(folderRoute(kind, targetId, buildTarget));
  }
}
