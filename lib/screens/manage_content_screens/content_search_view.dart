import 'package:flutter/material.dart';
import 'package:leerlus/l10n/app_localizations.dart';
import 'package:leerlus/data/database/app_database.dart';
import 'package:leerlus/screens/manage_content_screens/manage_content_screen.dart';
import 'package:leerlus/screens/manage_content_screens/manage_folder_screen.dart';
import 'package:leerlus/screens/manage_content_screens/manage_questions_screen.dart';
import 'package:leerlus/services/question_service.dart';
import 'package:leerlus/utils/folder_navigation.dart';
import 'package:leerlus/widgets/folder_breadcrumbs.dart';

/// Live search over folders, quizzes and questions, with a chip per section. A
/// question opens its quiz's question list, scrolled to the question.
class ContentSearchView extends StatefulWidget {
  final AppDatabase db;

  /// Empty shows [emptyQueryChild].
  final String query;

  /// Limits results to this folder's subtree; null searches everything.
  final String? scopeFolderId;

  /// Shown below the chips while [query] is empty.
  final Widget emptyQueryChild;

  const ContentSearchView({
    super.key,
    required this.db,
    required this.query,
    required this.scopeFolderId,
    required this.emptyQueryChild,
  });

  @override
  State<ContentSearchView> createState() => _ContentSearchViewState();
}

class _ContentSearchViewState extends State<ContentSearchView> {
  // Kept here, so leaving the search restores the defaults.
  bool _showFolders = true;
  bool _showQuizzes = true;
  bool _showQuestions = true;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      children: [
        _buildFilterChips(l10n),
        Expanded(
          child: widget.query.trim().isEmpty
              ? widget.emptyQueryChild
              : _buildResultsList(l10n),
        ),
      ],
    );
  }

  Widget _buildFilterChips(AppLocalizations l10n) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 800),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
          child: Wrap(
            spacing: 8,
            children: [
              FilterChip(
                label: Text(l10n.foldersSection),
                selected: _showFolders,
                onSelected: (v) => setState(() => _showFolders = v),
              ),
              FilterChip(
                label: Text(l10n.quizzesSection),
                selected: _showQuizzes,
                onSelected: (v) => setState(() => _showQuizzes = v),
              ),
              FilterChip(
                label: Text(l10n.questionsSection),
                selected: _showQuestions,
                onSelected: (v) => setState(() => _showQuestions = v),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// [rootId] and every folder below it. Uses the list the stream delivered,
  /// since `db.getFolderSubtreeIds` would query on every keystroke.
  Set<String> _subtreeIds(List<Folder> allFolders, String rootId) {
    final childrenOf = <String, List<String>>{};
    for (final f in allFolders) {
      if (f.parentFolderId != null) {
        childrenOf.putIfAbsent(f.parentFolderId!, () => []).add(f.id);
      }
    }
    final ids = <String>{rootId};
    final queue = <String>[rootId];
    while (queue.isNotEmpty) {
      for (final child in childrenOf[queue.removeLast()] ?? const <String>[]) {
        if (ids.add(child)) queue.add(child);
      }
    }
    return ids;
  }

  Widget _buildResultsList(AppLocalizations l10n) {
    final db = widget.db;
    final query = widget.query.toLowerCase().trim();
    return StreamBuilder<List<Folder>>(
      stream: db.watchAllFolders(),
      builder: (context, folderSnap) {
        return StreamBuilder<List<Quiz>>(
          stream: db.watchAllQuizzes(),
          builder: (context, quizSnap) {
            return StreamBuilder<List<Question>>(
              stream: db.watchAllQuestions(),
              builder: (context, questionSnap) {
                if (!folderSnap.hasData ||
                    !quizSnap.hasData ||
                    !questionSnap.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }

                // Null = unscoped. The scope folder itself is never a result.
                final scope = widget.scopeFolderId == null
                    ? null
                    : _subtreeIds(folderSnap.data!, widget.scopeFolderId!);

                final folders = _showFolders
                    ? (folderSnap.data!
                        .where((f) =>
                            f.title.toLowerCase().contains(query) &&
                            (scope == null ||
                                (f.id != widget.scopeFolderId &&
                                    scope.contains(f.id))))
                        .toList()
                      ..sort((a, b) => a.title.compareTo(b.title)))
                    : const <Folder>[];

                bool quizInScope(Quiz q) =>
                    scope == null ||
                    (q.folderId != null && scope.contains(q.folderId!));

                final quizzes = _showQuizzes
                    ? (quizSnap.data!
                        .where((q) =>
                            q.title.toLowerCase().contains(query) &&
                            quizInScope(q))
                        .toList()
                      ..sort((a, b) => a.title.compareTo(b.title)))
                    : const <Quiz>[];

                // Built once instead of scanning every quiz per question.
                // Questions without a quiz are skipped.
                final quizById = {for (final q in quizSnap.data!) q.id: q};
                final questions = <_QuestionHit>[];
                if (_showQuestions) {
                  final quizIdByQuestion = <String, String>{
                    for (final quiz in QuestionService().getAllQuizzes())
                      for (final questionId in quiz.questionIds)
                        questionId: quiz.id,
                  };
                  for (final q in questionSnap.data!) {
                    if (!q.questionText.toLowerCase().contains(query)) continue;
                    final quiz = quizById[quizIdByQuestion[q.id]];
                    if (quiz == null || !quizInScope(quiz)) continue;
                    questions.add(_QuestionHit(q, quiz));
                  }
                  questions.sort((a, b) => a.question.questionText
                      .toLowerCase()
                      .compareTo(b.question.questionText.toLowerCase()));
                }

                if (folders.isEmpty && quizzes.isEmpty && questions.isEmpty) {
                  return Center(child: Text(l10n.searchNoResults));
                }

                return Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 800),
                    child: ListView(
                      padding: const EdgeInsets.only(bottom: 100),
                      children: [
                        if (folders.isNotEmpty) ...[
                          _SearchSectionHeader(label: l10n.foldersSection),
                          ...folders.map((f) => ListTile(
                                leading: const CircleAvatar(
                                    child: Icon(Icons.folder_outlined)),
                                title: Text(f.title),
                                subtitle: _parentSubtitle(f.parentFolderId),
                                onTap: () => _openFolder(
                                    context, f, folderSnap.data!),
                              )),
                        ],
                        if (quizzes.isNotEmpty) ...[
                          _SearchSectionHeader(label: l10n.quizzesSection),
                          ...quizzes.map((quiz) => ListTile(
                                leading: const CircleAvatar(
                                    child: Icon(Icons.quiz_outlined)),
                                title: Text(quiz.title),
                                subtitle: _parentSubtitle(quiz.folderId),
                                onTap: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => ManageQuestionsScreen(
                                        db: db, quiz: quiz),
                                  ),
                                ),
                              )),
                        ],
                        if (questions.isNotEmpty) ...[
                          _SearchSectionHeader(label: l10n.questionsSection),
                          ...questions.map((hit) => ListTile(
                                leading: const CircleAvatar(
                                    child: Icon(Icons.help_outline)),
                                title: Text(
                                  hit.question.questionText,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                subtitle: Text(hit.quiz.title),
                                onTap: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => ManageQuestionsScreen(
                                      db: db,
                                      quiz: hit.quiz,
                                      highlightQuestionId: hit.question.id,
                                    ),
                                  ),
                                ),
                              )),
                        ],
                      ],
                    ),
                  ),
                );
              },
            );
          },
        );
      },
    );
  }

  /// On wide screens back walks up the breadcrumb path.
  void _openFolder(BuildContext context, Folder f, List<Folder> allFolders) {
    final db = widget.db;
    if (!showBreadcrumbs(context)) {
      Navigator.push(
        context,
        folderRoute('manage', f.id, (_) => ManageFolderScreen(db: db, folder: f)),
      );
      return;
    }
    final byId = {for (final folder in allFolders) folder.id: folder};
    openFolderPath(
      context,
      kind: 'manage',
      path: ancestorPath(
        f.id,
        parentOf: (id) => byId[id]?.parentFolderId,
        titleOf: (id) => byId[id]?.title,
      ).map((c) => c.id).toList(),
      build: (id) => id == null
          ? ManageContentScreen(db: db)
          : ManageFolderScreen(db: db, folder: byId[id]),
    );
  }

  Widget? _parentSubtitle(String? parentFolderId) {
    if (parentFolderId == null) return null;
    final title = QuestionService().getFolder(parentFolderId)?.title;
    return title != null ? Text(title) : null;
  }
}

class _QuestionHit {
  final Question question;
  final Quiz quiz;
  const _QuestionHit(this.question, this.quiz);
}

class _SearchSectionHeader extends StatelessWidget {
  final String label;
  const _SearchSectionHeader({required this.label});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Text(
        label,
        style: Theme.of(context)
            .textTheme
            .labelMedium
            ?.copyWith(color: Colors.grey, letterSpacing: 1),
      ),
    );
  }
}
