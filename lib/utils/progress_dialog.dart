import 'dart:async';

import 'package:flutter/material.dart';

/// Delay before showing the progress dialog. Quick work finishes first and
/// never shows a dialog (avoids a flash); anything slower shows it promptly.
const _progressDelay = Duration(milliseconds: 500);

/// Awaits [result] while showing a debounced progress dialog: the dialog only
/// appears if the work outlasts [_progressDelay]. With [onCancel] it gets a
/// Cancel button labelled [cancelLabel] (which should hard-cancel the work);
/// without it the dialog cannot be dismissed.
///
/// The navigator is captured up front, so the dialog still opens and closes
/// when [context] unmounts mid-work (a deleted tile's context, for one).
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
  assert(onCancel == null || cancelLabel != null);
  final navigator = Navigator.of(context, rootNavigator: true);
  var dialogOpen = false;

  final timer = Timer(_progressDelay, () {
    if (!navigator.mounted) return;
    dialogOpen = true;
    showDialog<void>(
      context: navigator.context,
      barrierDismissible: false,
      builder: (dialogContext) => PopScope(
        canPop: false,
        child: AlertDialog(
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(progressLabel),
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
  });

  try {
    return await result;
  } finally {
    timer.cancel();
    if (dialogOpen && navigator.mounted) navigator.pop();
  }
}
