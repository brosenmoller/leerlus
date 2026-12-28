import 'package:flutter/material.dart';
import 'package:leerlus/data/database/app_database.dart';
import 'package:leerlus/l10n/app_localizations.dart';
import 'package:leerlus/models/question_data.dart';
import 'package:leerlus/models/user_question_data.dart';
import 'package:leerlus/screens/manage_content_screens/edit_question_screen.dart';
import 'package:leerlus/services/question_service.dart';
import 'package:leerlus/services/srs_service.dart';
import 'package:leerlus/utils/edit_question_from_session.dart';
import 'package:leerlus/utils/text_field_selection_fix.dart';
import 'package:leerlus/widgets/screen_shortcuts.dart';

/// Leeches (cards that keep lapsing) and suspended cards, with actions to
/// fix, park or release them. Opened from the SRS overview.
class ProblemCardsScreen extends StatefulWidget {
  final AppDatabase db;

  const ProblemCardsScreen({super.key, required this.db});

  @override
  State<ProblemCardsScreen> createState() => _ProblemCardsScreenState();
}

enum _CardAction { edit, suspend, unsuspend, resetLapses, delete }

enum _BulkMenuAction { suspend, unsuspend, resetLapses, delete }

class _ProblemCardsScreenState extends State<ProblemCardsScreen> {
  final SrsService _srs = SrsService();
  final _searchController = TextEditingController();
  final _searchFocusNode = FocusNode();
  bool _searching = false;
  String _query = '';
  bool _selectionMode = false;
  final Set<String> _selectedIds = {};

  @override
  void initState() {
    super.initState();
    _srs.enrollmentRevision.addListener(_refresh);
  }

  @override
  void dispose() {
    _srs.enrollmentRevision.removeListener(_refresh);
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  /// Ctrl+F and the search action. With the bar already open it puts the caret
  /// back in the field.
  void _startSearch() {
    setState(() => _searching = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _searchFocusNode.requestFocus();
    });
  }

  void _stopSearch() {
    setState(() {
      _searching = false;
      _query = '';
      _searchController.clear();
    });
  }

  // ── Selection ─────────────────────────────────────────────────────────────

  void _toggleSelection(String id) {
    setState(() {
      _selectionMode = true;
      if (!_selectedIds.remove(id)) _selectedIds.add(id);
      // Deselecting the last card leaves selection mode, like the questions list.
      if (_selectedIds.isEmpty) _selectionMode = false;
    });
  }

  void _exitSelection() {
    if (!mounted) return;
    setState(() {
      _selectionMode = false;
      _selectedIds.clear();
    });
  }

  /// Selects every card in [visible], or clears them when they already are.
  void _toggleAll(List<UserQuestionData> visible) {
    final ids = visible.map((d) => d.questionId).toSet();
    setState(() {
      if (ids.every(_selectedIds.contains)) {
        _selectedIds.removeAll(ids);
      } else {
        _selectedIds.addAll(ids);
      }
    });
  }

  // ── Actions ───────────────────────────────────────────────────────────────
  // Shared by the tile menus and the selection bar.

  void _showUndoSnackBar(
      ScaffoldMessengerState messenger, String text, VoidCallback onUndo) {
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(SnackBar(
      // A snackbar with an action persists by default; this one is a
      // short-lived offer, so let it time out.
      persist: false,
      content: Text(text),
      action: SnackBarAction(
        label: AppLocalizations.of(context).undo,
        onPressed: onUndo,
      ),
    ));
  }

  Future<void> _setSuspended(List<String> ids, bool suspend) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    await _srs.setSuspendedAll(ids, suspend);
    if (!mounted) return;
    _showUndoSnackBar(
      messenger,
      suspend
          ? l10n.srsNCardsSuspended(ids.length)
          : l10n.srsNCardsUnsuspended(ids.length),
      () => _srs.setSuspendedAll(ids, !suspend),
    );
  }

  Future<void> _resetLapses(List<String> ids) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final cleared = await _srs.resetLapsesAll(ids);
    if (!mounted || cleared.isEmpty) return;
    _showUndoSnackBar(
      messenger,
      l10n.srsNLapsesReset(cleared.length),
      () => _srs.restoreLapses(cleared),
    );
  }

  Future<void> _delete(List<String> ids) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.deleteNQuestionsTitle(ids.length)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.delete),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    // An undo still on screen could bring back SRS data of a deleted card.
    messenger.hideCurrentSnackBar();
    for (final id in ids) {
      await widget.db.deleteQuestion(id);
      await _srs.deleteUserData(id);
    }
    await QuestionService().refresh();
    if (!mounted) return;
    _exitSelection();
    messenger.showSnackBar(
        SnackBar(content: Text(l10n.deleteNQuestionsDone(ids.length))));
  }

  bool _matches(UserQuestionData data, String query) {
    if (query.isEmpty) return true;
    final question = QuestionService().getQuestion(data.questionId);
    return question != null &&
        _promptOf(question).toLowerCase().contains(query);
  }

  static String _promptOf(QuestionData q) {
    final text = q.questionVariants.isNotEmpty ? q.questionVariants.first : '';
    if (text.trim().isNotEmpty) return text;
    return q.flashcardConfig?.frontText ?? '';
  }

  Future<void> _onAction(_CardAction action, UserQuestionData data) async {
    switch (action) {
      case _CardAction.edit:
        final quiz = quizOfQuestion(data.questionId);
        final row = await widget.db.getQuestionById(data.questionId);
        if (quiz == null || row == null || !mounted) return;
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => EditQuestionScreen(
              quizId: quiz.id,
              db: widget.db,
              question: row,
            ),
          ),
        );
        await QuestionService().refresh();
        _refresh();
      case _CardAction.suspend:
      case _CardAction.unsuspend:
        await _setSuspended([data.questionId], action == _CardAction.suspend);
      case _CardAction.resetLapses:
        await _resetLapses([data.questionId]);
      case _CardAction.delete:
        await _delete([data.questionId]);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final allSuspended = _srs.suspendedCards();
    final allLeeches = _srs.leeches().where((d) => !d.suspended).toList();
    final hasCards = allLeeches.isNotEmpty || allSuspended.isNotEmpty;

    final query = _query.toLowerCase().trim();
    final suspended = allSuspended.where((d) => _matches(d, query)).toList();
    final leeches = allLeeches.where((d) => _matches(d, query)).toList();

    // Drop selected cards that are no longer listed (unleeched, or changed by
    // a sync), and the mode itself once there is nothing left to select.
    final visibleIds = {
      for (final d in leeches) d.questionId,
      for (final d in suspended) d.questionId,
    };
    _selectedIds.retainAll(visibleIds);
    if (visibleIds.isEmpty) _selectionMode = false;

    return ScreenShortcuts(
      onSearch: hasCards && !_selectionMode ? _startSearch : null,
      // Selection can be started from search results, so it is left first.
      onEscape: _selectionMode
          ? _exitSelection
          : _searching
              ? _stopSearch
              : null,
      child: _buildScaffold(l10n, leeches, suspended, hasCards),
    );
  }

  AppBar _buildAppBar(AppLocalizations l10n, bool hasCards) {
    if (!_searching) {
      return AppBar(
        title: Text(l10n.srsProblemCardsTitle),
        actions: [
          if (hasCards) ...[
            IconButton(
              icon: const Icon(Icons.checklist),
              tooltip: l10n.selectItems,
              onPressed: () => setState(() => _selectionMode = true),
            ),
            IconButton(
              icon: const Icon(Icons.search),
              tooltip: l10n.searchTooltip,
              onPressed: _startSearch,
            ),
          ],
        ],
      );
    }
    return AppBar(
      title: TextField(
        controller: _searchController,
        focusNode: _searchFocusNode,
        onTap: collapseSelectionOnTap(_searchController),
        onChanged: (value) => setState(() => _query = value),
        style: const TextStyle(fontSize: 18),
        decoration: InputDecoration(
          hintText: l10n.searchQuestionsHint,
          border: InputBorder.none,
        ),
      ),
      actions: [
        IconButton(
          icon: const Icon(Icons.close),
          tooltip: l10n.close,
          onPressed: _stopSearch,
        ),
      ],
    );
  }

  AppBar _buildSelectionAppBar(
      AppLocalizations l10n, List<UserQuestionData> visible) {
    final selected =
        visible.where((d) => _selectedIds.contains(d.questionId)).toList();
    List<String> idsWhere(bool Function(UserQuestionData) test) =>
        [for (final d in selected.where(test)) d.questionId];
    // Each action only touches the cards it changes, so its undo reverts
    // exactly those.
    final toSuspend = idsWhere((d) => !d.suspended);
    final toUnsuspend = idsWhere((d) => d.suspended);
    final toReset = idsWhere((d) => d.lapses > 0);

    return AppBar(
      leading: IconButton(
        icon: const Icon(Icons.close),
        tooltip: l10n.cancel,
        onPressed: _exitSelection,
      ),
      title: Text(l10n.nSelected(selected.length)),
      actions: [
        IconButton(
          icon: const Icon(Icons.select_all),
          tooltip: l10n.selectAll,
          onPressed: () => _toggleAll(visible),
        ),
        PopupMenuButton<_BulkMenuAction>(
          enabled: selected.isNotEmpty,
          onSelected: (action) {
            switch (action) {
              case _BulkMenuAction.suspend:
                _exitSelection();
                _setSuspended(toSuspend, true);
              case _BulkMenuAction.unsuspend:
                _exitSelection();
                _setSuspended(toUnsuspend, false);
              case _BulkMenuAction.resetLapses:
                _exitSelection();
                _resetLapses(toReset);
              case _BulkMenuAction.delete:
                _delete([for (final d in selected) d.questionId]);
            }
          },
          itemBuilder: (_) => [
            PopupMenuItem(
              value: _BulkMenuAction.suspend,
              enabled: toSuspend.isNotEmpty,
              child: Text(l10n.srsSuspendSelected),
            ),
            PopupMenuItem(
              value: _BulkMenuAction.unsuspend,
              enabled: toUnsuspend.isNotEmpty,
              child: Text(l10n.srsUnsuspendSelected),
            ),
            PopupMenuItem(
              value: _BulkMenuAction.resetLapses,
              enabled: toReset.isNotEmpty,
              child: Text(l10n.srsResetLapses),
            ),
            PopupMenuItem(
              value: _BulkMenuAction.delete,
              child:
                  Text(l10n.delete, style: const TextStyle(color: Colors.red)),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildScaffold(AppLocalizations l10n, List<UserQuestionData> leeches,
      List<UserQuestionData> suspended, bool hasCards) {
    return Scaffold(
      appBar: _selectionMode
          ? _buildSelectionAppBar(l10n, [...leeches, ...suspended])
          : _buildAppBar(l10n, hasCards),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 800),
          child: leeches.isEmpty && suspended.isEmpty
              ? Center(
                  child: Text(hasCards
                      ? l10n.searchNoResults
                      : l10n.srsProblemCardsEmpty))
              : ListView(
                  padding: const EdgeInsets.only(bottom: 24),
                  children: [
                    if (leeches.isNotEmpty) ...[
                      _SectionHeader(
                        label: l10n.srsLeechesSection,
                        hint: l10n.srsLeechesHint,
                      ),
                      for (final d in leeches) _buildTile(d, l10n),
                    ],
                    if (suspended.isNotEmpty) ...[
                      _SectionHeader(
                        label: l10n.srsSuspendedSection,
                        hint: l10n.srsSuspendedHint,
                      ),
                      for (final d in suspended) _buildTile(d, l10n),
                    ],
                  ],
                ),
        ),
      ),
    );
  }

  Widget _buildTile(UserQuestionData data, AppLocalizations l10n) {
    final question = QuestionService().getQuestion(data.questionId);
    if (question == null) return const SizedBox.shrink();
    final quiz = quizOfQuestion(data.questionId);
    final leech = SrsService.isLeech(data);
    final cs = Theme.of(context).colorScheme;

    final subtitle = [
      if (quiz != null) quiz.title,
      if (data.lapses > 0) l10n.srsLapseCount(data.lapses),
    ].join(' · ');

    final isSelected = _selectedIds.contains(data.questionId);
    void toggle() => _toggleSelection(data.questionId);

    return ListTile(
      key: ValueKey(data.questionId),
      tileColor:
          isSelected ? cs.primaryContainer.withValues(alpha: 0.45) : null,
      onTap: _selectionMode ? toggle : null,
      onLongPress: _selectionMode ? null : toggle,
      leading: _selectionMode
          ? Checkbox(value: isSelected, onChanged: (_) => toggle())
          : CircleAvatar(
              backgroundColor: data.suspended
                  ? cs.surfaceContainerHighest
                  : cs.errorContainer,
              child: Icon(
                data.suspended
                    ? Icons.pause_rounded
                    : Icons.bug_report_outlined,
                color:
                    data.suspended ? cs.onSurfaceVariant : cs.onErrorContainer,
              ),
            ),
      title: Text(
        _promptOf(question),
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Row(
        children: [
          Flexible(
            child: Text(subtitle, overflow: TextOverflow.ellipsis),
          ),
          if (data.suspended && leech) ...[
            const SizedBox(width: 8),
            _Tag(label: l10n.srsLeechTag),
          ],
        ],
      ),
      trailing: _selectionMode ? null : PopupMenuButton<_CardAction>(
        onSelected: (a) => _onAction(a, data),
        itemBuilder: (_) => [
          PopupMenuItem(
            value: _CardAction.edit,
            child: Text(l10n.srsEditQuestion),
          ),
          if (data.suspended)
            PopupMenuItem(
              value: _CardAction.unsuspend,
              child: Text(l10n.srsUnsuspendCard),
            )
          else
            PopupMenuItem(
              value: _CardAction.suspend,
              child: Text(l10n.srsSuspendCard),
            ),
          if (data.lapses > 0)
            PopupMenuItem(
              value: _CardAction.resetLapses,
              child: Text(l10n.srsResetLapses),
            ),
          PopupMenuItem(
            value: _CardAction.delete,
            child: Text(l10n.delete, style: const TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String label;
  final String hint;
  const _SectionHeader({required this.label, required this.hint});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: theme.textTheme.titleSmall
                  ?.copyWith(color: theme.colorScheme.primary)),
          const SizedBox(height: 2),
          Text(hint,
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: theme.colorScheme.outline)),
        ],
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  final String label;
  const _Tag({required this.label});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      decoration: BoxDecoration(
        color: cs.errorContainer,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: TextStyle(fontSize: 11, color: cs.onErrorContainer),
      ),
    );
  }
}
