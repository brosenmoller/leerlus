import 'dart:async';

import 'package:flutter/material.dart';

/// Quick work finishes within this delay, without the dialog flashing.
const _progressDelay = Duration(milliseconds: 500);

/// A progress dialog shared by consecutive steps; [track] updates its label.
///
/// It appears once the work has taken [_progressDelay]. [onCancel] adds a
/// Cancel button; without it the dialog cannot be dismissed. Always call
/// [close] at the end. The navigator is captured up front, so an unmounted
/// context is no problem.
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

  /// Awaits [work] with [label] shown. The dialog stays open for the next step,
  /// also after an error.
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

  /// Also stops the debounce timer.
  void close() {
    if (_closed) return;
    _closed = true;
    _timer?.cancel();
    if (_open && _navigator.mounted) _navigator.pop();
    _open = false;
  }
}

/// Awaits [result] behind a single-step [ProgressDialogSession].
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
