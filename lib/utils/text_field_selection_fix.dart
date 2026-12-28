import 'package:flutter/material.dart';

/// Use as a field's `onTap`. On Android (mostly Samsung) a tap can extend a
/// selection instead of moving the cursor (flutter/flutter#184744,
/// flutter/flutter#98720); this collapses it to the tapped position.
///
/// A no-op elsewhere. Double-tap and long-press selection do not fire `onTap`.
VoidCallback collapseSelectionOnTap(TextEditingController controller) {
  return () {
    final selection = controller.selection;
    if (selection.isValid && !selection.isCollapsed) {
      controller.selection =
          TextSelection.collapsed(offset: selection.extentOffset);
    }
  };
}
