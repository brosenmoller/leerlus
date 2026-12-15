import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:leerlus/data/database/app_database.dart';
import 'package:leerlus/l10n/app_localizations.dart';
import 'package:leerlus/screens/srs_overview/problem_cards_screen.dart';
import 'package:leerlus/models/question_data.dart';
import 'package:leerlus/models/quiz_data.dart';
import 'package:leerlus/screens/quiz_session_screen.dart';
import 'package:leerlus/screens/srs_session_screen.dart';
import 'package:leerlus/screens/srs_overview/srs_folder_card.dart';
import 'package:leerlus/screens/srs_overview/srs_folder_screen.dart';
import 'package:leerlus/screens/srs_overview/srs_overview_data.dart';
import 'package:leerlus/screens/srs_overview/srs_quiz_card.dart';
import 'package:leerlus/screens/srs_overview/srs_review_fab.dart';
import 'package:leerlus/services/settings_service.dart';
import 'package:leerlus/services/question_service.dart';
import 'package:leerlus/services/srs_service.dart';
import 'package:leerlus/widgets/collapsible_app_bar_title.dart';

enum SrsViewMode { list, folder }

class SrsOverviewScreen extends StatefulWidget {
  /// For editing a problem card from [ProblemCardsScreen].
  final AppDatabase db;

  const SrsOverviewScreen({super.key, required this.db});

  @override
  State<SrsOverviewScreen> createState() => _SrsOverviewScreenState();
}

class _SrsOverviewScreenState extends State<SrsOverviewScreen> {
  final QuestionService questionService = QuestionService();
  final SrsService srsService = SrsService();
  SrsViewMode _viewMode = SrsViewMode.folder;
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
    _topUpNewCards();
  }

  /// Daily top-up of the new-question queue. Cheap and idempotent within a
  /// day, so it runs on open and whenever a pushed screen returns.
  Future<void> _topUpNewCards() async {
    final released = await srsService.releaseNewCards();
    if (released > 0 && mounted) setState(() {});
  }

  Future<void> _releaseBatch() async {
    await srsService.releaseNewCards(manual: true);
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colorScheme = Theme.of(context).colorScheme;

    final entries = computeSrsEntries(questionService, srsService);
    final (leechCount, suspendedCount) = _problemCounts();

    // Order is randomized by SrsSessionScreen (see scrambleQuestions), which
    // also keeps chained flashcards apart, so no shuffle is needed here.
    final allDueQuestions = entries.expand((e) => e.dueQuestions).toList();

    // The view toggle (bottom-left) is always there, so even with no FAB the
    // last card must clear it.
    final bottomPadding = max(
      SrsReviewFab.bottomClearance(context, allDueQuestions.length),
      88 + MediaQuery.paddingOf(context).bottom,
    );

    return Scaffold(
      floatingActionButton: allDueQuestions.isNotEmpty
          ? SrsReviewFab(
              dueCount: allDueQuestions.length,
              heroPrefix: 'srs-overview',
              onReview: ({bool quick = false}) => _start(
                  context, allDueQuestions, l10n.srsAllDueTitle,
                  quick: quick),
            )
          : null,
      body: Stack(
        children: [
          CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 120,
            pinned: true,
            backgroundColor: colorScheme.error,
            iconTheme: IconThemeData(color: colorScheme.onError),
            flexibleSpace: FlexibleSpaceBar(
              titlePadding: const EdgeInsets.fromLTRB(0, 0, 20, 16),
              title: CollapsibleAppBarTitle(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    l10n.srsTitle,
                    style: TextStyle(
                      color: colorScheme.onError,
                      fontWeight: FontWeight.bold,
                      fontSize: 22,
                      letterSpacing: -0.3,
                    ),
                  ),
                ),
              ),
              background: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      colorScheme.error,
                      colorScheme.tertiary,
                    ],
                  ),
                ),
                child: Align(
                  alignment: Alignment.centerRight,
                  child: Padding(
                    padding: const EdgeInsets.only(right: 24, bottom: 24),
                    child: Icon(
                      Icons.auto_awesome_rounded,
                      size: 80,
                      color: colorScheme.onError.withValues(alpha: 0.12),
                    ),
                  ),
                ),
              ),
            ),
          ),

          if (srsService.queuedCount > 0)
            SliverToBoxAdapter(
              child: _centered(child: _buildQueueRow(colorScheme, l10n)),
            ),

          if (leechCount + suspendedCount > 0)
            SliverToBoxAdapter(
              child: _centered(
                child: _buildProblemRow(
                    colorScheme, l10n, leechCount, suspendedCount),
              ),
            ),

          if (entries.isEmpty)
            SliverFillRemaining(
              child: Center(child: Text(l10n.srsNoQuestions)),
            )
          else if (_viewMode == SrsViewMode.list)
            _buildListSliver(entries, bottomPadding)
          else
            _buildFolderSliver(entries, bottomPadding),
        ],
          ),

          // View-mode toggle, floating bottom-left (mirrors the FAB).
          Positioned(
            left: 16,
            bottom: 16,
            child: SafeArea(
              child: _buildViewToggle(colorScheme, l10n),
            ),
          ),
        ],
      ),
    );
  }

  /// Deliberately quiet: a muted line, not a card, so it never competes with
  /// the due reviews.
  Widget _buildQueueRow(ColorScheme colorScheme, AppLocalizations l10n) {
    final queued = srsService.queuedCount;
    final settings = SettingsService();
    final batch = settings.newCardLimitEnabled
        ? settings.srsNewCardLimit.clamp(1, queued)
        : queued;
    final style = Theme.of(context)
        .textTheme
        .bodySmall
        ?.copyWith(color: colorScheme.outline);
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        children: [
          Icon(Icons.inbox_outlined, size: 16, color: colorScheme.outline),
          const SizedBox(width: 6),
          Expanded(child: Text(l10n.srsNewQueued(queued), style: style)),
          TextButton(
            style: TextButton.styleFrom(
              visualDensity: VisualDensity.compact,
              textStyle: Theme.of(context).textTheme.bodySmall,
            ),
            onPressed: _releaseBatch,
            child: Text(l10n.srsReleaseBatch(batch)),
          ),
        ],
      ),
    );
  }

  /// Leeches that are not suspended, and suspended cards (leech or not), as
  /// [ProblemCardsScreen] lists them.
  (int, int) _problemCounts() => (
        srsService.leeches().where((d) => !d.suspended).length,
        srsService.suspendedCards().length,
      );

  /// Same quiet style as the queue row: a way in, not a call to action.
  Widget _buildProblemRow(ColorScheme colorScheme, AppLocalizations l10n,
      int leeches, int suspended) {
    final style = Theme.of(context)
        .textTheme
        .bodySmall
        ?.copyWith(color: colorScheme.outline);
    final parts = [
      if (leeches > 0) l10n.srsLeechCount(leeches),
      if (suspended > 0) l10n.srsSuspendedCount(suspended),
    ];
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: () async {
        await Navigator.push(
          context,
          MaterialPageRoute(
              builder: (_) => ProblemCardsScreen(db: widget.db)),
        );
        if (mounted) setState(() {});
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            Icon(Icons.bug_report_outlined,
                size: 16, color: colorScheme.outline),
            const SizedBox(width: 6),
            Expanded(child: Text(parts.join(' · '), style: style)),
            Icon(Icons.chevron_right, size: 18, color: colorScheme.outline),
          ],
        ),
      ),
    );
  }

  Widget _buildViewToggle(ColorScheme colorScheme, AppLocalizations l10n) {
    return Material(
      elevation: 3,
      borderRadius: BorderRadius.circular(28),
      color: colorScheme.surfaceContainerHigh,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              tooltip: l10n.srsViewFolderView,
              isSelected: _viewMode == SrsViewMode.folder,
              onPressed: () => setState(() => _viewMode = SrsViewMode.folder),
              icon: Icon(
                Icons.account_tree_rounded,
                color: _viewMode == SrsViewMode.folder
                    ? colorScheme.primary
                    : colorScheme.onSurfaceVariant,
              ),
            ),
            IconButton(
              tooltip: l10n.srsViewListView,
              isSelected: _viewMode == SrsViewMode.list,
              onPressed: () => setState(() => _viewMode = SrsViewMode.list),
              icon: Icon(
                Icons.view_list_rounded,
                color: _viewMode == SrsViewMode.list
                    ? colorScheme.primary
                    : colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildListSliver(List<SrsQuizEntry> entries, double bottomPadding) {
    return SliverPadding(
      padding: EdgeInsets.only(top: 12, bottom: bottomPadding),
      sliver: SliverList.builder(
        itemCount: entries.length,
        itemBuilder: (context, index) => _centered(
          child: SrsQuizCard(
            entry: entries[index],
            onStart: _start,
            onStartNormal: _startNormal,
            onRemoveSrs: _removeSrs,
          ),
        ),
      ),
    );
  }

  Widget _buildFolderSliver(List<SrsQuizEntry> entries, double bottomPadding) {
    final entryByQuizId = {for (final e in entries) e.quiz.id: e};

    // Root level: only folders containing an SRS quiz somewhere below them.
    final nodes = <SrsFolderNode>[];
    for (final folder in questionService.getRootFolders()) {
      final node = buildSrsFolderNode(questionService, folder, entryByQuizId);
      if (node != null) nodes.add(node);
    }

    // Quizzes not assigned to any folder show as loose cards below the folders.
    final looseEntries =
        entries.where((e) => e.quiz.parentFolderId == null).toList();

    final itemCount = nodes.length + looseEntries.length;

    return SliverPadding(
      padding: EdgeInsets.only(top: 12, bottom: bottomPadding),
      sliver: SliverList.builder(
        itemCount: itemCount,
        itemBuilder: (context, index) {
          if (index < nodes.length) {
            return _centered(
              child: SrsFolderCard(
                node: nodes[index],
                onTap: () => _openFolder(context, nodes[index]),
                onReview: ({bool quick = false}) => _start(
                    context,
                    nodes[index].allDueRecursive,
                    nodes[index].folder.title,
                    quick: quick),
              ),
            );
          }
          final entry = looseEntries[index - nodes.length];
          return _centered(
            child: SrsQuizCard(
              entry: entry,
              onStart: _start,
              onStartNormal: _startNormal,
              onRemoveSrs: _removeSrs,
              showFolderTag: false,
            ),
          );
        },
      ),
    );
  }

  Widget _centered({required Widget child}) => Align(
        alignment: Alignment.center,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
            child: child,
          ),
        ),
      );

  void _openFolder(BuildContext context, SrsFolderNode node) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => SrsFolderScreen(folderId: node.folder.id),
      ),
    ).then((_) {
      if (mounted) setState(() {});
      _topUpNewCards();
    });
  }

  void _start(BuildContext context, List<QuestionData> questions, String title,
      {bool quick = false}) {
    // takeMostOverdue returns everything for a limit of 0, so this stays
    // correct even if a quick call arrives while quick review is off.
    final batch = quick
        ? srsService.takeMostOverdue(questions, SettingsService().srsBatchSize)
        : questions;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => SrsSessionScreen(
          questions: batch,
          sessionTitle: title,
          scopePool: questions,
        ),
      ),
    ).then((_) {
      if (mounted) setState(() {});
      _topUpNewCards();
    });
  }

  void _startNormal(BuildContext context, QuizData quiz) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => QuizSessionScreen(quizData: quiz),
      ),
    ).then((_) {
      if (mounted) setState(() {});
      _topUpNewCards();
    });
  }

  Future<void> _removeSrs(BuildContext context, SrsQuizEntry entry) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(l10n.srsRemoveDialogTitle),
        content: Text(l10n.srsRemoveDialogContent(entry.quizTitle)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Colors.red.shade700,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.remove),
          ),
        ],
      ),
    );
    if ((confirmed ?? false) && mounted) {
      for (final q in entry.allQuestions) {
        await srsService.setQuestionSrs(q, false);
      }
      setState(() {});
    }
  }
}
