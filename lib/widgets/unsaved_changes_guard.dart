import 'package:flutter/material.dart';
import 'package:leerlus/l10n/app_localizations.dart';

/// Asks for confirmation when leaving with unsaved changes. A direct
/// [Navigator.pop] bypasses it.
class UnsavedChangesGuard extends StatefulWidget {
  final bool hasChanges;
  final Widget child;

  final String? message;

  const UnsavedChangesGuard({
    super.key,
    required this.hasChanges,
    required this.child,
    this.message,
  });

  @override
  State<UnsavedChangesGuard> createState() => _UnsavedChangesGuardState();
}

class _UnsavedChangesGuardState extends State<UnsavedChangesGuard> {
  // Lets the pop after a confirmed discard through.
  bool _allowPop = false;

  @override
  Widget build(BuildContext context) {
    return PopScope<Object?>(
      canPop: _allowPop || !widget.hasChanges,
      onPopInvokedWithResult: (bool didPop, Object? result) {
        if (didPop) return;
        _promptDiscard();
      },
      child: widget.child,
    );
  }

  Future<void> _promptDiscard() async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.discardChangesTitle),
        content: Text(widget.message ?? l10n.discardChangesDefault),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(l10n.keepEditing),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Colors.red.shade700,
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(l10n.discard),
          ),
        ],
      ),
    );
    if ((confirmed ?? false) && mounted) {
      setState(() => _allowPop = true);
      Navigator.of(context).pop();
    }
  }
}
