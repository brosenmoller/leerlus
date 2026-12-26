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

enum _CardAction { edit, suspend, unsuspend, resetLapses }

class _ProblemCardsScreenState extends State<ProblemCardsScreen> {
  final SrsService _srs = SrsService();
  final _searchController = TextEditingController();
  final _searchFocusNode = FocusNode();
  bool _searching = false;
  String _query = '';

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
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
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
        final suspend = action == _CardAction.suspend;
        await _srs.setSuspended(data.questionId, suspend);
        messenger.hideCurrentSnackBar();
        messenger.showSnackBar(SnackBar(
          // A snackbar with an action persists by default; this one is a
          // short-lived offer, so let it time out.
          persist: false,
          content:
              Text(suspend ? l10n.srsCardSuspended : l10n.srsCardUnsuspended),
          action: SnackBarAction(
            label: l10n.undo,
            onPressed: () => _srs.setSuspended(data.questionId, !suspend),
          ),
        ));
      case _CardAction.resetLapses:
        await _srs.resetLapses(data.questionId);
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

    return ScreenShortcuts(
      onSearch: hasCards ? _startSearch : null,
      onEscape: _searching ? _stopSearch : null,
      child: _buildScaffold(l10n, leeches, suspended, hasCards),
    );
  }

  AppBar _buildAppBar(AppLocalizations l10n, bool hasCards) {
    if (!_searching) {
      return AppBar(
        title: Text(l10n.srsProblemCardsTitle),
        actions: [
          if (hasCards)
            IconButton(
              icon: const Icon(Icons.search),
              tooltip: l10n.searchTooltip,
              onPressed: _startSearch,
            ),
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

  Widget _buildScaffold(AppLocalizations l10n, List<UserQuestionData> leeches,
      List<UserQuestionData> suspended, bool hasCards) {
    return Scaffold(
      appBar: _buildAppBar(l10n, hasCards),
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

    return ListTile(
      leading: CircleAvatar(
        backgroundColor:
            data.suspended ? cs.surfaceContainerHighest : cs.errorContainer,
        child: Icon(
          data.suspended ? Icons.pause_rounded : Icons.bug_report_outlined,
          color: data.suspended ? cs.onSurfaceVariant : cs.onErrorContainer,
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
      trailing: PopupMenuButton<_CardAction>(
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
