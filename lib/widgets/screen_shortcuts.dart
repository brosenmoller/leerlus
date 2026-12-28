import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Desktop keyboard shortcuts of the content screens.
///
/// | Key               | Callback      |
/// |-------------------|---------------|
/// | Ctrl+S            | [onSave]      |
/// | Ctrl+F            | [onSearch]    |
/// | Ctrl+Space        | [onNew]       |
/// | Ctrl+Shift+Space  | [onNewFolder] |
/// | Escape / back     | [onEscape]    |
///
/// Pass null for an action that is currently unavailable.
class ScreenShortcuts extends StatelessWidget {
  final VoidCallback? onSave;

  final VoidCallback? onSearch;

  final VoidCallback? onNew;

  final VoidCallback? onNewFolder;

  /// When set, handles back instead of popping the screen.
  final VoidCallback? onEscape;

  final Widget child;

  const ScreenShortcuts({
    super.key,
    this.onSave,
    this.onSearch,
    this.onNew,
    this.onNewFolder,
    this.onEscape,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    // SingleActivator matches modifiers exactly, so the two create bindings
    // cannot collide. No `?x` elements: build_runner's bundled analyzer cannot
    // parse them.
    final bindings = <ShortcutActivator, VoidCallback>{};
    final save = onSave;
    if (save != null) {
      bindings[const SingleActivator(LogicalKeyboardKey.keyS, control: true)] =
          save;
    }
    final search = onSearch;
    if (search != null) {
      bindings[const SingleActivator(LogicalKeyboardKey.keyF, control: true)] =
          search;
    }
    final create = onNew;
    if (create != null) {
      bindings[const SingleActivator(LogicalKeyboardKey.space, control: true)] =
          create;
    }
    final createFolder = onNewFolder;
    if (createFolder != null) {
      bindings[const SingleActivator(LogicalKeyboardKey.space,
          control: true, shift: true)] = createFolder;
    }

    // Escape is not a binding: main.dart's HardwareKeyboard handler sees it
    // before the focus tree and calls Navigator.maybePop, which PopScope
    // intercepts.
    return PopScope<Object?>(
      canPop: onEscape == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) onEscape?.call();
      },
      child: CallbackShortcuts(
        bindings: bindings,
        // Key events only reach the bindings from a focused descendant.
        child: Focus(
          autofocus: true,
          child: child,
        ),
      ),
    );
  }
}
