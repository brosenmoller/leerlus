import 'dart:async';

import 'package:flutter/material.dart';

/// Delay before showing the progress dialog. Quick work finishes first and
/// never shows a dialog (avoids a flash); anything slower shows it promptly.
const _progressDelay = Duration(milliseconds: 500);

/// One progress dialog shared by a run of consecutive steps (several files in
/// one import, say), so it stays open from one step to the next instead of
/// closing and reopening in between. Each [track] call updates the label.
///
/// The dialog is debounced: it only appears once the session has been busy for
/// [_progressDelay]. With [onCancel] it gets a Cancel button labelled
/// [cancelLabel] (which should hard-cancel the work); without it the dialog
/// cannot be dismissed. Always call [close] when the run ends.
///
/// The navigator is captured up front, so the dialog still opens and closes
/// when the context unmounts mid-work (a deleted tile's context, for one).
class ProgressDialogSession {
  ProgressDialogSession(
    BuildContext context, {
    this.onCancel,
    this.cancelLabel,
  })  : assert(onCancel == null || cancelLabel != null),
        _navigator = Navigator.of(context, rootNavigator: true);

  final VoidCallback? onCancel;
  final String? cancelLabel;
  final NavigatorState _navigator;
  final ValueNotifier<String> _label = ValueNotifier('');
  Timer? _timer;
  bool _open = false;
  bool _closed = false;

  /// Awaits [work] with [label] shown in the dialog, starting the debounce on
  /// the first call. Returns the result or rethrows its error; the dialog stays
  /// open for the next step either way.
  Future<T> track<T>(Future<T> work, String label) {
    _label.value = label;
    if (!_closed && !_open) _timer ??= Timer(_progressDelay, _show);
    return work;
  }

  void _show() {
    if (_closed || !_navigator.mounted) return;
    _open = true;
    showDialog<void>(
      context: _navigator.context,
      barrierDismissible: false,
      builder: (dialogContext) => PopScope(
        canPop: false,
        child: AlertDialog(
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ValueListenableBuilder<String>(
                valueListenable: _label,
                builder: (_, label, _) => Text(label),
              ),
              const SizedBox(height: 16),
              const LinearProgressIndicator(),
            ],
          ),
          actions: [
            if (onCancel != null)
              TextButton(
                onPressed: onCancel,
                child: Text(cancelLabel!),
              ),
          ],
        ),
      ),
    );
  }

  /// Closes the dialog (if it opened) and stops the debounce timer.
  void close() {
    if (_closed) return;
    _closed = true;
    _timer?.cancel();
    if (_open && _navigator.mounted) _navigator.pop();
    _open = false;
  }
}

/// Awaits [result] behind a single-step [ProgressDialogSession].
///
/// Returns the result, or rethrows whatever [result] fails with. The dialog is
/// always closed and the debounce timer cancelled before returning.
Future<T> awaitWithProgress<T>(
  BuildContext context, {
  required Future<T> result,
  required String progressLabel,
  VoidCallback? onCancel,
  String? cancelLabel,
}) async {
  final session = ProgressDialogSession(
    context,
    onCancel: onCancel,
    cancelLabel: cancelLabel,
  );
  try {
    return await session.track(result, progressLabel);
  } finally {
    session.close();
  }
}
