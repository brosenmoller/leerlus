// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Leerlus';

  @override
  String get settingsTooltip => 'Settings';

  @override
  String get navBrowse => 'Browse';

  @override
  String get navBrowseSubtitle => 'Explore quizzes & categories';

  @override
  String get navSpacedRepetition => 'Spaced Repetition';

  @override
  String get navSpacedRepetitionSubtitle => 'Review your due cards';

  @override
  String get navFavorites => 'Favorites';

  @override
  String get navFavoritesSubtitle => 'Your saved quizzes';

  @override
  String get navManageContent => 'Manage Content';

  @override
  String get navManageContentSubtitle => 'Create & edit questions';

  @override
  String get settingsTitle => 'Settings';

  @override
  String get settingsResetSrs => 'Reset all SRS data';

  @override
  String get settingsResetSrsDialogTitle => 'Reset SRS Data';

  @override
  String get settingsResetSrsDialogContent =>
      'Are you sure you want to reset all SRS data? This cannot be undone.';

  @override
  String get settingsResetSrsSuccess => 'All SRS data reset';

  @override
  String settingsVersion(String version) {
    return 'Version $version';
  }

  @override
  String get settingsLanguage => 'Language';

  @override
  String get settingsLanguageSystem => 'System default';

  @override
  String get settingsLanguageEnglish => 'English';

  @override
  String get settingsLanguageDutch => 'Dutch';

  @override
  String get settingsTheme => 'Theme';

  @override
  String get settingsThemeSystem => 'System default';

  @override
  String get settingsThemeLight => 'Light';

  @override
  String get settingsThemeDark => 'Dark';

  @override
  String get srsAlgoSectionTitle => 'SRS Algorithm';

  @override
  String get srsAlgoSectionSubtitle => 'Adjust scheduling behaviour';

  @override
  String get srsAlgoLapseMultiplier => 'Lapse multiplier';

  @override
  String get srsAlgoLapseDesc =>
      'On \"Again\", keep this fraction of the card\'s interval. After relearning, the card continues from there.';

  @override
  String get srsAlgoAgainPenalty => 'Again - ease penalty';

  @override
  String get srsAlgoAgainDesc =>
      'How much the ease factor drops on each lapse.';

  @override
  String get srsAlgoHardPenalty => 'Hard - ease penalty';

  @override
  String get srsAlgoHardDesc => 'How much the ease factor drops on \"Hard\".';

  @override
  String get srsAlgoGoodAdjust => 'Good - ease adjustment';

  @override
  String get srsAlgoGoodDesc =>
      'How much the ease factor shifts on \"Good\". Default 0 keeps it neutral.';

  @override
  String get srsAlgoEasyBonus => 'Easy - ease bonus';

  @override
  String get srsAlgoEasyDesc => 'How much the ease factor rises on \"Easy\".';

  @override
  String get srsAlgoHardStart => 'Hard - start interval';

  @override
  String get srsAlgoHardStartDesc =>
      'How soon a card you are still learning comes back on \"Hard\". Also the shortest interval Hard can give.';

  @override
  String get srsAlgoGoodStart => 'Good - start interval';

  @override
  String get srsAlgoGoodStartDesc =>
      'Interval when a new card is first answered \"Good\". Also the shortest interval Good can give.';

  @override
  String get srsAlgoEasyStart => 'Easy - start interval';

  @override
  String get srsAlgoEasyStartDesc =>
      'Interval when a new card is first answered \"Easy\". Also the shortest interval Easy can give.';

  @override
  String get srsAlgoHardMultiplier => 'Hard - interval multiplier';

  @override
  String get srsAlgoHardMultiplierDesc =>
      'On \"Hard\", the interval is multiplied by this, so the card comes back sooner than last time.';

  @override
  String get srsAlgoEasyMultiplier => 'Easy - interval multiplier';

  @override
  String get srsAlgoEasyMultiplierDesc =>
      'On \"Easy\", the interval grows by this much extra on top of the ease factor.';

  @override
  String get srsAlgoInitialEase => 'Initial ease factor';

  @override
  String get srsAlgoInitialEaseDesc =>
      'Starting ease factor for newly enrolled cards.';

  @override
  String get srsAlgoMaxInterval => 'Max interval';

  @override
  String get srsAlgoMaxIntervalDesc =>
      'Longest interval a card can be scheduled.';

  @override
  String srsAlgoMonths(int count) {
    return '$count mo';
  }

  @override
  String srsAlgoYears(int count) {
    return '$count yr';
  }

  @override
  String get srsAlgoResetDefaults => 'Reset to defaults';

  @override
  String get cancel => 'Cancel';

  @override
  String get confirm => 'Confirm';

  @override
  String get delete => 'Delete';

  @override
  String get save => 'Save';

  @override
  String get reset => 'Reset';

  @override
  String get edit => 'Edit';

  @override
  String get duplicate => 'Duplicate';

  @override
  String get required => 'Required';

  @override
  String get start => 'Start';

  @override
  String get retry => 'Retry';

  @override
  String get back => 'Back';

  @override
  String get home => 'Home';

  @override
  String get remove => 'Remove';

  @override
  String get saveChanges => 'Save Changes';

  @override
  String get foldersSection => 'Folders';

  @override
  String get quizzesSection => 'Quizzes';

  @override
  String get questionsSection => 'Questions';

  @override
  String get emptyFolder => 'Nothing here yet.';

  @override
  String get searchTooltip => 'Search';

  @override
  String get searchHint => 'Search folders, quizzes & questions…';

  @override
  String get searchBrowseHint => 'Search folders & quizzes…';

  @override
  String get searchNoResults => 'No results found.';

  @override
  String get searchQuestionsHint => 'Search questions…';

  @override
  String get streakSectionTitle => 'Streak';

  @override
  String get streakEnabledToggle => 'Enable streak tracking';

  @override
  String get streakEnabledSubtitle =>
      'Earn a streak day for each day you study';

  @override
  String get streakNotifsToggle => 'Daily reminder';

  @override
  String get streakNotifsSubtitle => 'Get a notification to keep your streak';

  @override
  String get streakNotifsTime => 'Reminder time';

  @override
  String get streakNotifsPermissionDenied =>
      'Notification permission is required for reminders.';

  @override
  String get streakNotifsBlockedTitle => 'Notifications are blocked';

  @override
  String get streakNotifsBlockedBody =>
      'Notification permission for Leerlus is turned off in your system settings. Open settings to allow daily reminders.';

  @override
  String get streakNotifsBlockedWarning =>
      'Reminders are on, but notifications are blocked in your system settings. Tap to fix.';

  @override
  String get streakNotifsOpenSettings => 'Open settings';

  @override
  String get streakNotifsOptions => 'Notification options';

  @override
  String get streakNotifsTest => 'Send test notification';

  @override
  String get streakNotifsTestSubtitle =>
      'Shows one now and another in about a minute';

  @override
  String get streakNotifsTestBody => 'This is a test reminder from Leerlus.';

  @override
  String get streakNotifsTestSent =>
      'Sent. A second one should arrive in about a minute.';

  @override
  String streakNotifsTestFailed(String error) {
    return 'Notification failed: $error';
  }

  @override
  String get streakNotifsSound => 'Sound';

  @override
  String get streakNotifsSoundSubtitle => 'Play a sound with the reminder';

  @override
  String get streakNotifsVibration => 'Vibration';

  @override
  String get streakNotifsVibrationSubtitle =>
      'Vibrate the phone with the reminder';

  @override
  String get streakResetButton => 'Reset streak';

  @override
  String get streakResetDialogTitle => 'Reset streak?';

  @override
  String get streakResetDialogContent => 'Your current streak will be lost.';

  @override
  String streakCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count day streak',
      one: '1 day streak',
    );
    return '$_temp0';
  }

  @override
  String streakFreezesRemaining(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count freezes left this week',
      one: '1 freeze left this week',
      zero: 'No freezes left this week',
    );
    return '$_temp0';
  }

  @override
  String get streakContinued => 'Streak continued!';

  @override
  String streakContinuedBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'You\'re on a $count-day streak!',
      one: 'You\'re on a 1-day streak!',
    );
    return '$_temp0';
  }

  @override
  String get streakFreezeUsed => 'Freeze used!';

  @override
  String streakFreezeUsedBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count freezes left this week',
      one: '1 freeze left this week',
      zero: 'No freezes left this week',
    );
    return '$_temp0';
  }

  @override
  String get streakReset => 'Streak reset';

  @override
  String get streakResetBody => 'Out of freezes, starting fresh at 1 day.';

  @override
  String get streakInfoTitle => 'Streak';

  @override
  String get streakLostTitle => 'Streak ended';

  @override
  String streakLostBody(int count) {
    return 'You missed too many days and ran out of freezes, so your $count day streak has ended. Start a new one today!';
  }

  @override
  String get streakLostDismiss => 'OK';

  @override
  String streakBest(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days',
      one: '1 day',
    );
    return 'Best: $_temp0';
  }

  @override
  String streakFreezesRestockOn(String date) {
    return 'Restocks on $date';
  }

  @override
  String get streakCalendarButton => 'Calendar';

  @override
  String get streakCalendarLegendStudied => 'Studied';

  @override
  String get streakCalendarLegendFreeze => 'Freeze';

  @override
  String get favoritesTitle => 'Favorites';

  @override
  String get favoritesEmpty => 'No favorite quizzes yet.';

  @override
  String get srsTitle => 'Spaced Repetition';

  @override
  String get srsNoQuestions => 'No spaced repetition questions available';

  @override
  String srsDue(int count) {
    return '$count due';
  }

  @override
  String srsCards(int count) {
    return '$count cards';
  }

  @override
  String srsOldestOverdue(String time) {
    return 'oldest $time overdue';
  }

  @override
  String srsNextIn(String time) {
    return 'next in $time';
  }

  @override
  String get srsStartNormalQuiz => 'Start normal quiz';

  @override
  String get srsNoSrsScheduling => 'No SRS scheduling';

  @override
  String get srsRemoveFromSrs => 'Remove from SRS';

  @override
  String get srsRemoveDialogTitle => 'Remove from spaced repetition?';

  @override
  String srsRemoveDialogContent(String quizTitle) {
    return 'All SRS progress for \"$quizTitle\" will be lost. This cannot be undone.';
  }

  @override
  String get srsNoQuestionsDue => 'No questions due';

  @override
  String get srsSessionComplete => 'Session Complete';

  @override
  String srsQuestionsReviewed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count questions reviewed',
      one: '1 question reviewed',
    );
    return '$_temp0';
  }

  @override
  String get srsAllCaughtUp => 'All caught up!';

  @override
  String get srsNoMoreDue => 'No more questions due right now.';

  @override
  String get srsStillDue => 'Still due';

  @override
  String srsQuestionsDue(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count questions due',
      one: '1 question due',
    );
    return '$_temp0';
  }

  @override
  String get srsBackToSpacedRepetition => 'Back to Spaced Repetition';

  @override
  String get srsReviewAll => 'Review all';

  @override
  String get srsAllDueTitle => 'All due questions';

  @override
  String srsQuickReviewLabel(int count) {
    return 'Quick review $count';
  }

  @override
  String srsQuickReviewTooltip(int count) {
    return 'Quick review $count most overdue';
  }

  @override
  String srsReviewAllTooltip(int count) {
    return 'Review all $count';
  }

  @override
  String srsContinueStillDue(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Continue · $count still due',
      one: 'Continue · 1 still due',
    );
    return '$_temp0';
  }

  @override
  String srsQuestionCount(int count) {
    return '$count questions';
  }

  @override
  String get srsViewListView => 'List view';

  @override
  String get srsViewFolderView => 'Folder view';

  @override
  String get srsHowWellKnew => 'How well did you know this?';

  @override
  String get srsAgain => 'Again';

  @override
  String get srsHard => 'Hard';

  @override
  String get srsGood => 'Good';

  @override
  String get srsEasy => 'Easy';

  @override
  String get srsMapNoBorders => 'No borders';

  @override
  String get srsMapNoBordersTooltip => 'Next time: find it without borders';

  @override
  String get durationNow => 'now';

  @override
  String durationSeconds(int n) {
    return '${n}s';
  }

  @override
  String durationDays(int n) {
    return '${n}d';
  }

  @override
  String durationHours(int n) {
    return '${n}h';
  }

  @override
  String durationMinutes(int n) {
    return '${n}m';
  }

  @override
  String get quizCompleted => 'Quiz Completed';

  @override
  String get noQuestions => 'No questions';

  @override
  String get manageContentTitle => 'Manage Content';

  @override
  String get addFolder => 'Add Folder';

  @override
  String get addQuiz => 'Add Quiz';

  @override
  String get addQuestion => 'Add Question';

  @override
  String get importExportTooltip => 'Import and export';

  @override
  String get importLusMenu => 'Import Leerlus pack (.lus)';

  @override
  String get importAnkiMenu => 'Import from Anki (.apkg, .colpkg)';

  @override
  String get importTextMenu => 'Import text file (.txt, .csv)';

  @override
  String get exportLusMenu => 'Export all as Leerlus pack (.lus)';

  @override
  String get exportAnkiMenu => 'Export all as Anki deck (.apkg)';

  @override
  String get exportFolderTooltip => 'Export folder (.lus)';

  @override
  String get exportQuizTooltip => 'Export quiz (.lus)';

  @override
  String get exportFolderAnki => 'Export folder to Anki';

  @override
  String get exportQuizAnki => 'Export quiz to Anki';

  @override
  String get exportFormatLus => 'Leerlus pack (.lus)';

  @override
  String get exportFormatAnki => 'Anki deck (.apkg)';

  @override
  String get flashcardFallbackTitle => 'Flashcard';

  @override
  String get importTextAnswerType => 'Rows become';

  @override
  String get importTextAsFlashcards => 'Flashcards';

  @override
  String get importTextAsTyped => 'Typed answer questions';

  @override
  String importSkippedCards(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count cards could not be converted',
      one: '1 card could not be converted',
    );
    return '$_temp0';
  }

  @override
  String get ankiSkippedTitle => 'Some questions stay behind';

  @override
  String get ankiSkippedBody =>
      'Anki has nothing like these questions, so they are left out of the export:';

  @override
  String get ankiNothingToExport => 'Nothing to export';

  @override
  String get ankiNothingToExportBody =>
      'None of these questions can be exported to Anki:';

  @override
  String get ankiExportAnyway => 'Export the rest';

  @override
  String ankiSkippedMap(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count map questions',
      one: '1 map question',
    );
    return '$_temp0';
  }

  @override
  String ankiSkippedImageClick(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count image click questions',
      one: '1 image click question',
    );
    return '$_temp0';
  }

  @override
  String ankiSkippedExternal(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count external quizzes',
      one: '1 external quiz',
    );
    return '$_temp0';
  }

  @override
  String ankiSkippedOcclusion(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count questions with image occlusion',
      one: '1 question with image occlusion',
    );
    return '$_temp0';
  }

  @override
  String ankiSkippedOther(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count other questions',
      one: '1 other question',
    );
    return '$_temp0';
  }

  @override
  String get moveTooltip => 'Move';

  @override
  String get moveToFolderTitle => 'Move to folder';

  @override
  String get moveHereButton => 'Move here';

  @override
  String get rootFolderCrumb => 'All content';

  @override
  String get noSubfolders => 'No subfolders';

  @override
  String get exportSelectionTooltip => 'Export selection';

  @override
  String get exportSelectionShareSubject => 'Leerlus selection export';

  @override
  String get deleteNItemsContent =>
      'Selected folders are deleted with everything inside them.';

  @override
  String moveNItemsDone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items moved',
      one: '1 item moved',
    );
    return '$_temp0';
  }

  @override
  String deleteNItemsTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Delete $count items?',
      one: 'Delete 1 item?',
    );
    return '$_temp0';
  }

  @override
  String get moveToQuizMenu => 'Move to quiz';

  @override
  String get moveToQuizTitle => 'Move to quiz';

  @override
  String get moveToQuizSearchHint => 'Search quizzes…';

  @override
  String get moveNoOtherQuizzes => 'No other quizzes available';

  @override
  String get moveQuestionDone => 'Question moved';

  @override
  String get selectItems => 'Select';

  @override
  String get selectAll => 'Select all';

  @override
  String nSelected(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count selected',
      one: '1 selected',
    );
    return '$_temp0';
  }

  @override
  String deleteNQuestionsTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Delete $count questions?',
      one: 'Delete 1 question?',
    );
    return '$_temp0';
  }

  @override
  String deleteNQuestionsDone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count questions deleted',
      one: '1 question deleted',
    );
    return '$_temp0';
  }

  @override
  String moveNQuestionsDone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count questions moved',
      one: '1 question moved',
    );
    return '$_temp0';
  }

  @override
  String duplicateNQuestionsDone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count questions duplicated',
      one: '1 question duplicated',
    );
    return '$_temp0';
  }

  @override
  String get moveToQuizNoFolder => 'No folder';

  @override
  String get importAction => 'Import';

  @override
  String importedItemsCount(int count) {
    return 'Imported $count new items';
  }

  @override
  String get importAlreadyUpToDate => 'Already up to date';

  @override
  String importUpdatedCount(int count) {
    return 'Updated $count existing items';
  }

  @override
  String importInsertedAndUpdatedCount(int inserted, int updated) {
    return 'Imported $inserted new items, updated $updated';
  }

  @override
  String get importOptionsTitle => 'Import';

  @override
  String get importUpdateExisting => 'Update existing items';

  @override
  String get importUpdateExistingSubtitle =>
      'Overwrite items already in your library with the version from this file. Your study progress and folder layout are kept.';

  @override
  String get importInProgress => 'Importing…';

  @override
  String get deleteInProgress => 'Deleting…';

  @override
  String get importCancelled => 'Import cancelled';

  @override
  String importProgressFile(int current, int total, String name) {
    return 'Importing $current of $total: $name…';
  }

  @override
  String importSomeFilesFailed(int count, String names) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count files could not be imported',
      one: '1 file could not be imported',
    );
    return '$_temp0: $names';
  }

  @override
  String importFailed(Object error) {
    return 'Import failed: $error';
  }

  @override
  String exportFailed(Object error) {
    return 'Export failed: $error';
  }

  @override
  String get exportInProgress => 'Exporting…';

  @override
  String get exportSaveDialogTitle => 'Save export';

  @override
  String get exportCancelled => 'Export cancelled';

  @override
  String exportedTo(Object path) {
    return 'Exported to $path';
  }

  @override
  String get folderContents => 'Folder contents';

  @override
  String get emptyFolderManage => 'Empty. Tap + to add a folder or quiz.';

  @override
  String get deleteFolderTitle => 'Delete Folder?';

  @override
  String deleteFolderContent(String name) {
    return 'This will delete \"$name\" and everything inside it.';
  }

  @override
  String get deleteQuizTitle => 'Delete Quiz?';

  @override
  String deleteQuizContent(String name) {
    return 'This will delete \"$name\" and all its questions.';
  }

  @override
  String get questionsSubtitle => 'Questions';

  @override
  String get noQuestionsYet => 'No questions yet. Add one below.';

  @override
  String get deleteQuestionTitle => 'Delete Question?';

  @override
  String get answerTypeMultipleChoiceChip => 'Multiple choice';

  @override
  String get answerTypeTypedChip => 'Typed';

  @override
  String get answerTypeImageClickChip => 'Image click';

  @override
  String get editFolderAppBarTitle => 'Edit Folder';

  @override
  String get addFolderAppBarTitle => 'Add Folder';

  @override
  String get folderNameLabel => 'Folder name';

  @override
  String get folderImageOptional => 'Folder image (optional)';

  @override
  String get editQuizAppBarTitle => 'Edit Quiz';

  @override
  String get addQuizAppBarTitle => 'Add Quiz';

  @override
  String get titleLabel => 'Title';

  @override
  String get quizImageOptional => 'Quiz image (optional)';

  @override
  String get languageCodeLabel => 'Language code';

  @override
  String get languageCodeHint => 'e.g. en, nl, de, fr';

  @override
  String get editQuestionAppBarTitle => 'Edit Question';

  @override
  String get addQuestionAppBarTitle => 'Add Question';

  @override
  String get questionLabel => 'Question';

  @override
  String get answerTypeLabel => 'Answer type';

  @override
  String get optionsLabel => 'Options';

  @override
  String optionN(int n) {
    return 'Option $n';
  }

  @override
  String get radioCorrectHint => 'Radio button = correct answer';

  @override
  String get checkboxCorrectHint => 'Check all correct answers';

  @override
  String get addOption => 'Add option';

  @override
  String get multipleCorrectAnswers => 'Multiple correct answers';

  @override
  String get showCorrectCount => 'Show answer count';

  @override
  String get showCorrectCountSubtitle =>
      'Tell students how many answers to select';

  @override
  String get checkAnswer => 'Submit';

  @override
  String get selectAllThatApply => 'Select all that apply';

  @override
  String selectNCorrectAnswers(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Select $count correct answers',
      one: 'Select 1 correct answer',
    );
    return '$_temp0';
  }

  @override
  String get selectAtLeastOneCorrect =>
      'Please mark at least one option as correct';

  @override
  String get duplicateOption => 'Options must be unique';

  @override
  String get acceptedAnswersLabel => 'Accepted Answers';

  @override
  String acceptedAnswerN(int n) {
    return 'Accepted answer $n';
  }

  @override
  String get atLeastOneRequired => 'At least one required';

  @override
  String get addVariant => 'Add variant';

  @override
  String get clickAreaImageLabel => 'Click area image';

  @override
  String get defineClickAreas => 'Define Click Areas';

  @override
  String editClickAreas(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count areas',
      one: '1 area',
    );
    return 'Edit Click Areas ($_temp0)';
  }

  @override
  String areasDefinedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count areas',
      one: '1 area',
    );
    return '$_temp0 defined ✓';
  }

  @override
  String get pleaseDefineClickArea => 'Please define at least one click area';

  @override
  String get flashcardSwapSides => 'Swap front and back';

  @override
  String get flashcardFrontSide => 'Front side';

  @override
  String get flashcardBackSide => 'Back side';

  @override
  String get flashcardFrontTextOptional => 'Front text (optional)';

  @override
  String get flashcardBackTextOptional => 'Back text (optional)';

  @override
  String get flashcardFrontRequired =>
      'Front side needs at least text or an image';

  @override
  String get flashcardBackRequired =>
      'Back side needs at least text or an image';

  @override
  String get flashcardSaveAndAddReversed => 'Save & add reversed copy';

  @override
  String get explanationOptional => 'Explanation (optional)';

  @override
  String get explanationTitle => 'Explanation';

  @override
  String get showExplanation => 'Show explanation';

  @override
  String get closeExplanation => 'Close explanation';

  @override
  String get closeImage => 'Close image';

  @override
  String get explanationMarkdownHint =>
      'Supports Markdown: ***bold italic***, * lists, ### headings';

  @override
  String get saveQuestion => 'Save Question';

  @override
  String get answerTypeMCLabel => 'Multiple Choice';

  @override
  String get answerTypeTypedLabel => 'Typed';

  @override
  String get answerTypeImageClickLabel => 'Image Click';

  @override
  String get answerTypeFlashcardLabel => 'Flashcard';

  @override
  String get answerTypeSortingLabel => 'Sorting';

  @override
  String get answerTypeSortingChip => 'Sorting';

  @override
  String get answerTypeSetLabel => 'Set';

  @override
  String get answerTypeSetChip => 'Set';

  @override
  String get answerTypeExternalLabel => 'External quiz';

  @override
  String get answerTypeExternalChip => 'External';

  @override
  String get answerTypeMapRegionLabel => 'Map';

  @override
  String get answerTypeMapRegionChip => 'Map';

  @override
  String get mapRegionNoMap =>
      'The map for this question is missing. Import its pack again, or sync with a device that has it.';

  @override
  String mapRegionMissingRegion(String id) {
    return 'Region $id is not on this map.';
  }

  @override
  String mapRegionYouTapped(String name) {
    return 'You tapped $name';
  }

  @override
  String get mapRegionPickHint => 'Tap the region this question asks for.';

  @override
  String get mapEditNotice =>
      'Map questions can\'t be fully edited in the app yet. Here you can change the text and pick a different region. To create map questions or change the map itself, build a .lus file externally and import it.';

  @override
  String mapRegionSelected(String name) {
    return 'Selected: $name';
  }

  @override
  String get externalOpenWebsite => 'Open website';

  @override
  String get externalOpenFailed => 'Could not open the website.';

  @override
  String get externalInAppTitle => 'In the app';

  @override
  String get externalNotAvailableTitle => 'Not available on this platform';

  @override
  String externalNotAvailableBody(String platforms) {
    return 'This quiz is practised in an app on $platforms.';
  }

  @override
  String get externalPractiseAnyway => 'Practise anyway';

  @override
  String get externalSkipForNow => 'Skip for now';

  @override
  String get externalScorePrompt => 'How many did you get right?';

  @override
  String get externalCorrectLabel => 'Correct';

  @override
  String get externalTotalLabel => 'Total';

  @override
  String get externalSubmit => 'Submit';

  @override
  String get externalScoreInvalid => 'Enter a score from 0 up to the total.';

  @override
  String get externalHistoryTitle => 'Recent rounds';

  @override
  String get externalHistoryEmpty => 'No rounds recorded yet.';

  @override
  String externalHistoryEntry(
    String date,
    int correct,
    int total,
    int percent,
  ) {
    return '$date: $correct/$total ($percent%)';
  }

  @override
  String externalHistoryChart(int count) {
    return 'Score trend over the last $count rounds';
  }

  @override
  String get externalUrlLabel => 'Website (optional)';

  @override
  String get externalAppLabel => 'App instructions (optional)';

  @override
  String get externalAppHint => 'What to practise in which app';

  @override
  String get externalAppPlatformsLabel => 'App available on';

  @override
  String get externalItemCountLabel => 'Items per round';

  @override
  String get externalSectionHelp =>
      'Practise this quiz on the website or in the app, then enter your score. The score sets when it comes back.';

  @override
  String externalGradingInfo(int easy, int good, int hard) {
    return '$easy% or more is Easy, $good% Good, $hard% Hard, lower is Again.';
  }

  @override
  String get externalNeedsSource => 'Add a website or app instructions.';

  @override
  String get externalInvalidUrl => 'Enter a valid http or https address.';

  @override
  String get externalNeedsPlatform =>
      'Choose at least one platform for the app.';

  @override
  String get externalItemCountInvalid => 'Items per round must be at least 1.';

  @override
  String get setAnswersLabel => 'Correct answers';

  @override
  String get setAnswersHelp =>
      'First entry is the correct answer; add comma-separated alternatives.';

  @override
  String setAnswerN(int n) {
    return 'Answer $n';
  }

  @override
  String get setAddAnswer => 'Add answer';

  @override
  String get setAtLeastTwo => 'At least 2 answers required';

  @override
  String get setHint => 'Type an answer…';

  @override
  String get setAdd => 'Add';

  @override
  String get setMissed => 'Missed';

  @override
  String get sortingItemsLabel => 'Items (correct order, top → bottom)';

  @override
  String get sortingItemsHelp =>
      'First entry is the correct item; add comma-separated alternatives.';

  @override
  String sortingItemN(int n) {
    return 'Item $n';
  }

  @override
  String get sortingManualAddItems => 'Let students add items manually';

  @override
  String get sortingManualAddItemsSubtitle =>
      'Hide the number of items; students add and order each item themselves';

  @override
  String get sortingAtLeastTwo => 'At least 2 items required';

  @override
  String get sortingEntryHint => 'Type an item…';

  @override
  String get addItem => 'Add item';

  @override
  String get showPreFilled => 'Show items pre-filled';

  @override
  String get showPreFilledSubtitle =>
      'Students drag items into the correct order; disable to have them type each item';

  @override
  String sortingCorrectAnswer(String answer) {
    return 'Correct: $answer';
  }

  @override
  String get sortingIncorrectHint =>
      'This is the correct order, green is what you entered correctly';

  @override
  String get unsavedChangesQuestion => 'Your question changes will be lost.';

  @override
  String get discardChangesTitle => 'Discard changes?';

  @override
  String get discardChangesDefault =>
      'You have unsaved changes that will be lost.';

  @override
  String get keepEditing => 'Keep editing';

  @override
  String get discard => 'Discard';

  @override
  String get navSync => 'Sync';

  @override
  String get navSyncSubtitle => 'Sync all content between two devices';

  @override
  String get syncTitle => 'Sync';

  @override
  String get syncInfo =>
      'Open this screen on both devices and make sure they are on the same Wi-Fi network.';

  @override
  String get syncNearbyDevices => 'Nearby devices';

  @override
  String get syncDiscovering => 'Searching for devices on your network…';

  @override
  String get syncRefresh => 'Refresh';

  @override
  String get syncWaitingForIncoming => 'Waiting for incoming sync';

  @override
  String get syncWaitingSubtitle =>
      'Another device can initiate a sync with you';

  @override
  String get syncRequestSent => 'Waiting for the other device to accept…';

  @override
  String syncConfirmMessage(String deviceName) {
    return 'Sync with $deviceName?';
  }

  @override
  String get syncAcceptTitle => 'Incoming sync request';

  @override
  String syncAcceptMessage(String deviceName) {
    return '$deviceName wants to sync with you.';
  }

  @override
  String syncAcceptHardSyncWarning(String deviceName) {
    return '$deviceName wants to override this device. Content here that $deviceName doesn\'t have will be permanently deleted, and your study progress, statistics and settings will be replaced by those on $deviceName.';
  }

  @override
  String get syncAccept => 'Accept';

  @override
  String get syncReject => 'Reject';

  @override
  String get syncInProgress => 'Syncing…';

  @override
  String get syncComplete => 'Sync complete';

  @override
  String get syncAlreadyUpToDate => 'Everything is already up to date.';

  @override
  String get syncFailed => 'Sync failed';

  @override
  String get syncSyncAgain => 'Sync again';

  @override
  String syncResultFolders(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count folders added',
      one: '1 folder added',
    );
    return '$_temp0';
  }

  @override
  String syncResultQuizzes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count quizzes added',
      one: '1 quiz added',
    );
    return '$_temp0';
  }

  @override
  String syncResultQuestions(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count questions added',
      one: '1 question added',
    );
    return '$_temp0';
  }

  @override
  String syncResultFoldersUpdated(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count folders updated',
      one: '1 folder updated',
    );
    return '$_temp0';
  }

  @override
  String syncResultQuizzesUpdated(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count quizzes updated',
      one: '1 quiz updated',
    );
    return '$_temp0';
  }

  @override
  String syncResultQuestionsUpdated(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count questions updated',
      one: '1 question updated',
    );
    return '$_temp0';
  }

  @override
  String syncResultSrs(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count SRS entries updated',
      one: '1 SRS entry updated',
    );
    return '$_temp0';
  }

  @override
  String get syncPermissionTitle => 'Network permission required';

  @override
  String get syncPermissionRationale =>
      'To discover nearby devices on your network, Leerlus needs the Nearby Wi-Fi Devices permission.';

  @override
  String get syncPermissionGrantButton => 'Grant permission';

  @override
  String get syncPermissionPermanentlyDenied =>
      'Permission was permanently denied. Please enable it in app settings.';

  @override
  String get syncOpenSettings => 'Open settings';

  @override
  String get syncTroubleshootingTitle => 'Experiencing problems?';

  @override
  String get syncFirewallHint =>
      'Windows Firewall may be blocking network traffic. When prompted, allow Leerlus through the firewall, or go to Windows Security → Firewall & network protection → Allow an app through Firewall.';

  @override
  String get syncSetupFailed => 'Could not start sync';

  @override
  String get syncHardSyncLabel => 'Override other device';

  @override
  String get syncHardSyncWarning =>
      'Content on the other device that doesn\'t exist on this device will be permanently deleted.';

  @override
  String syncOverrideTitle(String deviceName) {
    return 'Override $deviceName?';
  }

  @override
  String syncOverrideConfirm(String deviceName) {
    return 'All content on $deviceName that doesn\'t exist on this device will be permanently deleted. This cannot be undone.';
  }

  @override
  String get syncOverride => 'Override';

  @override
  String syncHardSyncComplete(String deviceName) {
    return 'Hard sync complete, $deviceName has been overridden.';
  }

  @override
  String syncResultFoldersDeleted(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count folders removed',
      one: '1 folder removed',
    );
    return '$_temp0';
  }

  @override
  String syncResultQuizzesDeleted(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count quizzes removed',
      one: '1 quiz removed',
    );
    return '$_temp0';
  }

  @override
  String syncResultQuestionsDeleted(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count questions removed',
      one: '1 question removed',
    );
    return '$_temp0';
  }

  @override
  String syncResultFavoritesRemoved(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count favorites removed',
      one: '1 favorite removed',
    );
    return '$_temp0';
  }

  @override
  String syncResultImagesFailed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count images failed to sync',
      one: '1 image failed to sync',
    );
    return '$_temp0';
  }

  @override
  String get settingsQuickReviewSize => 'Quick review size';

  @override
  String get settingsQuickReviewSizeDesc =>
      'How many questions a quick session contains.';

  @override
  String get settingsQuickReviewSizeUnlimited => 'Unlimited';

  @override
  String get settingsNewCardLimitToggle => 'Limit new questions';

  @override
  String get settingsNewCardLimitToggleDesc => 'New questions wait in a queue';

  @override
  String get settingsNewCardLimit => 'New questions per day';

  @override
  String get settingsNewCardLimitDesc =>
      'Maximum new questions per day and unstudied at once.';

  @override
  String srsNewQueued(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count new questions queued',
      one: '1 new question queued',
    );
    return '$_temp0';
  }

  @override
  String srsReleaseBatch(int count) {
    return 'Release $count';
  }

  @override
  String srsQueuedTag(int count) {
    return '$count queued';
  }

  @override
  String get settingsSessionProgress => 'Session progress';

  @override
  String get settingsSessionProgressSubtitle =>
      'How progress through a session is shown';

  @override
  String get settingsSessionProgressBar => 'Bar';

  @override
  String get settingsSessionProgressNumber => 'Number';

  @override
  String get settingsSessionProgressNone => 'None';

  @override
  String get settingsDefaultQuizLanguage => 'Default quiz language';

  @override
  String get settingsDefaultQuizLanguageNone => 'None (don\'t set)';

  @override
  String get syncThisDevice => 'This device';

  @override
  String syncDiscoverableAs(String name) {
    return 'Discoverable as: $name';
  }

  @override
  String get occlusionSectionTitle => 'Image Occlusion';

  @override
  String get occlusionFirstVariantOnly =>
      'Occlusion only applies to the first image of a side. When one of its other images is picked, it shows without occlusion.';

  @override
  String get defineOcclusionAreas => 'Define Occlusion Areas';

  @override
  String get editOcclusionAreas => 'Edit Occlusion Areas';

  @override
  String occlusionSummary(int hidden, int highlight) {
    return '$hidden hidden, $highlight highlighted ✓';
  }

  @override
  String get occlusionHideMode => 'Hide';

  @override
  String get occlusionHighlightMode => 'Highlight';

  @override
  String get occlusionClear => 'Clear occlusion';

  @override
  String get occlusionClearAll => 'Clear all';

  @override
  String occlusionImagesCount(int setCount, int totalCount) {
    return '$setCount/$totalCount images have occlusion';
  }

  @override
  String get occlusionTypeChangeTitle => 'Occlusion data will be lost';

  @override
  String occlusionTypeChangeContent(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count images have occlusion areas that',
      one: '1 image has occlusion areas that',
    );
    return '$_temp0 will be removed when switching question type.';
  }

  @override
  String get occlusionTypeChangeContinue => 'Switch anyway';

  @override
  String get contentLibraryTitle => 'Content Library';

  @override
  String get contentLibrarySubtitle =>
      'Manage images, audio and video on this device';

  @override
  String get contentLibraryEmpty => 'No content found';

  @override
  String get contentNotUsed => 'Not used';

  @override
  String get contentDeleteUnused => 'Delete unused';

  @override
  String contentDeleteUnusedConfirm(int count) {
    return 'Delete $count unused file(s)? This cannot be undone.';
  }

  @override
  String contentDeleteUnusedSuccess(int count) {
    return 'Deleted $count file(s)';
  }

  @override
  String get contentUpload => 'Add file';

  @override
  String get contentUploadSuccess => 'Added to library';

  @override
  String get contentUsedByTitle => 'Content usage';

  @override
  String get contentSearchHint => 'Search files…';

  @override
  String get contentFilterImages => 'Images';

  @override
  String get contentFilterAudio => 'Audio';

  @override
  String get contentFilterVideo => 'Video';

  @override
  String deleteOrphanImages(int count) {
    return 'Also delete $count unused image(s)';
  }

  @override
  String get saveOrphanImagesTitle => 'Remove unused images?';

  @override
  String get saveOrphanImagesContent =>
      'Saving removed images that are no longer referenced anywhere.';

  @override
  String get statsTitle => 'Statistics';

  @override
  String get statsToday => 'Today';

  @override
  String get statsAllTime => 'All Time';

  @override
  String get statsTotalAnswered => 'Questions answered';

  @override
  String get statsTotalSessions => 'Sessions completed';

  @override
  String get statsAccuracy => 'Accuracy';

  @override
  String get statsBestDay => 'Best day';

  @override
  String get statsActivity => 'Activity';

  @override
  String get statsLibrary => 'Library';

  @override
  String get statsEnrolledQuestions => 'Questions in SRS';

  @override
  String get statsTotalQuestions => 'Total questions';

  @override
  String get statsRange7Days => '7 days';

  @override
  String get statsRange3Months => '3 months';

  @override
  String get statsRange1Year => '1 year';

  @override
  String get statsRangeAllTime => 'All time';

  @override
  String get statsAnswerTypes => 'By Answer Type';

  @override
  String get statsSrs => 'SRS Quality';

  @override
  String get statsFunFacts => 'Fun Facts';

  @override
  String get statsMostActiveDay => 'Most active day';

  @override
  String get statsUniqueQuestions => 'Unique questions practiced';

  @override
  String get statsPerfectSessions => 'Perfect sessions';

  @override
  String get statsNoData =>
      'No activity recorded yet. Start a quiz to see your stats!';

  @override
  String get syncResultSettingsUpdated => 'Settings synced';

  @override
  String get syncResultStatisticsUpdated => 'Statistics synced';

  @override
  String get attachmentsTooltip => 'Attach media';

  @override
  String get attachmentsAddImage => 'Add image';

  @override
  String get attachmentsAddAudio => 'Add audio clip';

  @override
  String get attachmentsAddVideo => 'Add video';

  @override
  String get attachmentsReplaceImage => 'Replace with image';

  @override
  String get attachmentsReplaceAudio => 'Replace with audio clip';

  @override
  String get attachmentsReplaceVideo => 'Replace with video';

  @override
  String get attachmentsNewImage => 'New image…';

  @override
  String get attachmentsExistingImage => 'Existing image…';

  @override
  String get attachmentsNewAudio => 'New audio clip…';

  @override
  String get attachmentsExistingAudio => 'Existing audio clip…';

  @override
  String get attachmentsNewVideo => 'New video…';

  @override
  String get attachmentsExistingVideo => 'Existing video…';

  @override
  String attachmentsManage(int count) {
    return 'Manage attachments ($count)';
  }

  @override
  String get attachmentsView => 'View';

  @override
  String get attachmentsRemove => 'Remove';

  @override
  String get attachmentsRemoveTooltip => 'Remove attachment';

  @override
  String get attachmentsRandomizedHint =>
      'One attachment is picked at random each time this question appears. Add several of the same subject so students learn the concept, not one specific picture or clip.';

  @override
  String get attachmentsLargeFileTitle => 'Large file';

  @override
  String attachmentsLargeFileContent(String name, String size) {
    return '\"$name\" is $size MB. Large attachments slow down syncing and make .lus exports much bigger. Attach it anyway?';
  }

  @override
  String get attachmentsAttachAnyway => 'Attach anyway';

  @override
  String get mediaPlay => 'Play';

  @override
  String get mediaPause => 'Pause';

  @override
  String get mediaReplay => 'Replay';

  @override
  String get close => 'Close';

  @override
  String get flashcardFront => 'Front';

  @override
  String get flashcardBack => 'Back';

  @override
  String get flashcardCorrect => 'Correct';

  @override
  String get flashcardIncorrect => 'Incorrect';

  @override
  String get flashcardFlip => 'Flip card';

  @override
  String get imageClickNoImage => 'No image set for this question.';

  @override
  String get imagePickerNew => 'New image';

  @override
  String get imagePickerExisting => 'Existing image';

  @override
  String get typedAnswerLabel => 'Your Answer';

  @override
  String typedCorrectAnswer(String answers) {
    return 'Correct answer: $answers';
  }

  @override
  String quizQuestionCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count questions',
      one: '1 question',
    );
    return '$_temp0';
  }

  @override
  String folderSubfolderCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count folders',
      one: '1 folder',
    );
    return '$_temp0';
  }

  @override
  String folderQuizCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count quizzes',
      one: '1 quiz',
    );
    return '$_temp0';
  }

  @override
  String get folderEmpty => 'Empty';

  @override
  String mediaBrowserTitle(String kind) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'audio': 'Choose existing audio clip',
      'video': 'Choose existing video',
      'other': 'Choose existing image',
    });
    return '$_temp0';
  }

  @override
  String mediaBrowserSearchHint(String kind) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'audio': 'Search audio clips...',
      'video': 'Search videos...',
      'other': 'Search images...',
    });
    return '$_temp0';
  }

  @override
  String mediaBrowserEmpty(String kind) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'audio': 'No audio clips found',
      'video': 'No videos found',
      'other': 'No images found',
    });
    return '$_temp0';
  }

  @override
  String mediaBrowserNoResults(String query) {
    return 'No results for \"$query\"';
  }

  @override
  String get selectorTapFirstCorner => 'Tap to place the first corner';

  @override
  String get selectorTapOppositeCorner => 'Tap to place the opposite corner';

  @override
  String selectorKeepAddingPoints(int count) {
    return 'Keep tapping to add points ($count/3 minimum to close)';
  }

  @override
  String get selectorClosePolygon =>
      'Tap near ● to close the polygon, or keep adding points';

  @override
  String get selectorPolygon => 'Polygon';

  @override
  String get selectorRectangle => 'Rectangle';

  @override
  String get selectorComplete => 'Complete';

  @override
  String get areaSelectorTitle => 'Select Click Areas';

  @override
  String get areaSelectorStartPolygon =>
      'Tap anywhere to start drawing a polygon';

  @override
  String get areaSelectorShapeSelected =>
      'Shape selected. Tap Delete to remove, or tap outside to deselect';

  @override
  String get areaSelectorSelectOrStart =>
      'Tap a shape to select it, or tap an empty area to start a new polygon';

  @override
  String get areaSelectorDiscardMessage =>
      'Your area selection changes will be lost.';

  @override
  String get occlusionTitle => 'Occlusion Areas';

  @override
  String get occlusionStartHidden =>
      'Tap anywhere to start drawing a hidden area';

  @override
  String get occlusionShapeSelected => 'Shape selected. Tap Delete to remove';

  @override
  String get occlusionSelectOrDraw =>
      'Tap a shape to select it, or tap an empty area to draw a new one';

  @override
  String get occlusionHighlightFirstCorner =>
      'Tap to place the first corner of a highlight shape';

  @override
  String get occlusionClearDialogTitle => 'Clear all occlusions?';

  @override
  String occlusionClearDialogBodyNamed(String label) {
    return 'All hidden areas and highlights on \"$label\" will be removed. Other images are not affected.';
  }

  @override
  String get occlusionClearDialogBody =>
      'All hidden areas and highlights on this image will be removed.';

  @override
  String get occlusionClearConfirm => 'Clear';

  @override
  String get occlusionClearTooltip => 'Clear all occlusions on this image';

  @override
  String get occlusionDiscardMessage =>
      'Your occlusion area changes will be lost.';

  @override
  String get occlusionShapeRect => 'Rect';

  @override
  String get occlusionShapeCircle => 'Circle';

  @override
  String get occlusionImageLabel => 'Image';

  @override
  String occlusionImageLabelNumbered(int number) {
    return 'Image $number';
  }

  @override
  String get streakReminderBody =>
      'Don\'t forget to study. Keep your streak alive!';

  @override
  String get notificationChannelName => 'Daily Reminder';

  @override
  String get notificationChannelDescription =>
      'Daily reminder to keep your study streak';

  @override
  String get exportShareSubject => 'Leerlus export';

  @override
  String get exportFolderShareSubject => 'Leerlus folder export';

  @override
  String get exportQuizShareSubject => 'Leerlus quiz export';

  @override
  String syncProgressConnecting(String deviceName) {
    return 'Connecting to $deviceName…';
  }

  @override
  String get syncProgressReadingInventory => 'Reading remote inventory…';

  @override
  String get syncProgressSending => 'Sending local content…';

  @override
  String syncProgressRemoving(String deviceName) {
    return 'Removing content from $deviceName…';
  }

  @override
  String get syncProgressFetching => 'Fetching remote content…';

  @override
  String get syncProgressDownloadingImages => 'Downloading images…';

  @override
  String get syncProgressImporting => 'Importing content…';

  @override
  String get syncProgressComplete => 'Sync complete!';

  @override
  String get syncErrorRejected => 'Sync rejected';

  @override
  String get syncErrorBusy =>
      'The other device is busy with another sync. Try again in a moment.';

  @override
  String syncErrorReadInventory(int statusCode) {
    return 'Failed to read remote inventory ($statusCode)';
  }

  @override
  String syncErrorRemoteImport(int statusCode) {
    return 'Remote failed to import content ($statusCode)';
  }

  @override
  String syncErrorHardDelete(int statusCode) {
    return 'Hard delete failed ($statusCode)';
  }

  @override
  String syncErrorFetch(int statusCode) {
    return 'Failed to fetch remote content ($statusCode)';
  }

  @override
  String get syncErrorTimeout =>
      'Connection timed out. Make sure both devices are on the same network and try again.';

  @override
  String get srsAlgoChoice => 'Scheduling algorithm';

  @override
  String get srsAlgoSm2 => 'SM-2';

  @override
  String get srsAlgoFsrs => 'FSRS';

  @override
  String get srsAlgoInfoTooltip => 'About the algorithms';

  @override
  String get srsAlgoInfoTitle => 'SM-2 or FSRS?';

  @override
  String get srsAlgoInfoFsrs =>
      'A modern algorithm that models how well you know each question (its stability and difficulty) and schedules the next review for when you are about to forget it. In large benchmarks it needs noticeably fewer reviews than SM-2 for the same recall, and it copes well with reviews done late or early. You steer it with one meaningful knob, the desired retention.\n\nDownsides: the intervals are harder to predict by hand, and tuning it to your own memory needs a long review history plus the optimizer script.';

  @override
  String get srsAlgoInfoSm2 =>
      'The classic algorithm from 1987, the basis of older Anki versions. Every question has an ease factor that grows or shrinks with your answers, and every rule is a slider you can understand.\n\nDownsides: it learns little about each question, a few wrong answers can leave a question stuck on short intervals, and it generally asks for more reviews to reach the same recall.';

  @override
  String get srsAlgoInfoVerdict =>
      'For most people FSRS is the better choice. SM-2 remains for anyone who prefers simple, predictable intervals. Switching to FSRS makes a backup first and keeps your current due dates.';

  @override
  String get fsrsMaxIntervalNoLimit => 'No limit';

  @override
  String get fsrsMaxIntervalDesc =>
      'Longest interval a card can be scheduled. FSRS works best without a limit: a cap brings questions you know well back sooner than needed.';

  @override
  String get fsrsSwitchTitle => 'Switch to FSRS?';

  @override
  String get fsrsSwitchBody =>
      'Your progress carries over: every question keeps its due date, and FSRS takes over at its next review. A backup of your SRS data is made first, and you can switch back to SM-2 at any time.';

  @override
  String get fsrsSwitchConfirm => 'Switch';

  @override
  String get fsrsRetention => 'Desired retention';

  @override
  String get fsrsRetentionDesc =>
      'How likely you should be to still know a question when it comes due. Higher means more reviews.';

  @override
  String get fsrsLearningSteps => 'Learning steps (minutes)';

  @override
  String get fsrsLearningStepsDesc =>
      'Short repeats for a new question before it moves on to days, for example \"1, 10\".';

  @override
  String get fsrsRelearningSteps => 'Relearning steps (minutes)';

  @override
  String get fsrsRelearningStepsDesc =>
      'Short repeats after you forgot a question.';

  @override
  String get fsrsStepsInvalid => 'Enter whole minutes separated by commas';

  @override
  String get fsrsParameters => 'Model parameters';

  @override
  String get fsrsParametersDesc =>
      'Paste the 21 numbers from the optimizer to tune FSRS to your own review history. Leave empty for the defaults.';

  @override
  String get fsrsParametersDefault => 'Default';

  @override
  String get fsrsParametersCustom => 'Custom';

  @override
  String get fsrsParametersInvalid =>
      'Expected 21 numbers within the allowed range';

  @override
  String get srsDataSectionTitle => 'Backups and review history';

  @override
  String get srsDataSectionSubtitle =>
      'Back up your library and progress, or export your answers';

  @override
  String get srsBackupNow => 'Create backup now';

  @override
  String get srsBackupCreated => 'Backup created';

  @override
  String srsBackupFailed(Object error) {
    return 'Backup failed: $error';
  }

  @override
  String get srsBackupsEmpty => 'No backups yet';

  @override
  String get srsBackupReasonManual => 'Manual backup';

  @override
  String get srsBackupReasonPreFsrs => 'Before switching to FSRS';

  @override
  String get srsBackupReasonPreRestore => 'Before a restore';

  @override
  String get srsBackupRestore => 'Restore';

  @override
  String get srsBackupRestoreTitle => 'Restore this backup?';

  @override
  String get srsBackupRestoreBody =>
      'This replaces your folders, quizzes, questions, study progress, statistics and settings on this device with the backup. A backup of the current state is made first, so you can go back. Leerlus closes to finish the restore. Your other devices will sync their newer changes back; to make the restored state win, run a hard sync from this device.';

  @override
  String get srsBackupDeleteTitle => 'Delete this backup?';

  @override
  String get backupSrsOnly => 'SRS data only';

  @override
  String backupContentsNote(int count) {
    return 'A backup holds your folders, quizzes, questions, study progress, review history, statistics and settings. Images and other media are not included. The $count most recent backups are kept.';
  }

  @override
  String backupDetails(String reason, int count, String algorithm) {
    return '$reason · $count cards · $algorithm';
  }

  @override
  String get backupRestartTitle => 'Restart to finish';

  @override
  String get backupRestartBody =>
      'Leerlus will now close. Open it again to finish restoring the backup.';

  @override
  String get backupRestartClose => 'Close Leerlus';

  @override
  String get reviewHistoryExport => 'Export review history (CSV)';

  @override
  String reviewHistoryCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count answers recorded',
      one: '1 answer recorded',
      zero: 'No answers recorded yet',
    );
    return '$_temp0';
  }

  @override
  String get reviewHistoryShareSubject => 'Leerlus review history';

  @override
  String get statsMemory => 'Memory';

  @override
  String get statsTrueRetention => 'Recall on reviews (30 days)';

  @override
  String get statsAvgRetrievability => 'Average recall chance now';

  @override
  String get statsDueNextWeek => 'Due in the next 7 days';

  @override
  String statsDesiredRetention(String percent) {
    return 'Desired retention: $percent';
  }

  @override
  String get settingsTypoTolerance => 'Typo tolerance';

  @override
  String get settingsTypoToleranceOff => 'Off';

  @override
  String settingsTypoToleranceValue(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count characters',
      one: '1 character',
    );
    return '$_temp0';
  }

  @override
  String get settingsTypoToleranceDesc =>
      'How many characters a typed answer may be off. You are shown the typo and decide whether it counts as correct.';

  @override
  String get typoDialogTitle => 'Typo?';

  @override
  String get typoDialogBody => 'Your answer is right apart from a typo.';

  @override
  String get typoYouTyped => 'You typed';

  @override
  String get typoCorrection => 'Correct';

  @override
  String get typoMarkCorrect => 'Mark correct';

  @override
  String get typoMarkIncorrect => 'Mark incorrect';

  @override
  String get quizAllowTypos => 'Allow typos';

  @override
  String get quizAllowTyposDesc =>
      'Typed answers may be off by the typo tolerance set in Settings. Turn off for answers that must be exact.';

  @override
  String get mapBordersShow => 'Show borders';

  @override
  String get mapBordersHide => 'Hide borders';

  @override
  String get mapBackgroundOnline => 'Online map';

  @override
  String get mapBackgroundOffline => 'Offline map';

  @override
  String get settingsMapBackground => 'Map background';

  @override
  String get settingsMapBackgroundDesc =>
      'Online shows a detailed road map (OpenStreetMap); tiles you have seen are kept for offline use. Without a connection the offline map is shown automatically. Offline draws the outlines with cities, roads and rivers.';

  @override
  String get mapOfflineNoConnection => 'No connection: showing the offline map';

  @override
  String get settingsMapBorders => 'Map borders in review';

  @override
  String get settingsMapBordersDesc =>
      'Whether map questions in spaced repetition show region borders before you answer.';

  @override
  String get mapBordersAlways => 'Always show borders';

  @override
  String get mapBordersNever => 'Never show borders';

  @override
  String get mapBordersMixed => 'Borders until learned';

  @override
  String get mapBordersMixedDesc =>
      'A map question is learned with borders. Once it is in review, it starts over without them.';

  @override
  String get settingsMapBorderMisses => 'Borders return after';

  @override
  String settingsMapBorderMissesValue(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count misses in a row',
      one: '1 miss',
    );
    return '$_temp0';
  }

  @override
  String get settingsMapBorderMissesDesc =>
      'How many Again answers in a row without borders bring a map question\'s borders back.';

  @override
  String get undo => 'Undo';

  @override
  String get srsUndo => 'Undo last answer';

  @override
  String get srsSuspendCard => 'Suspend card';

  @override
  String get srsUnsuspendCard => 'Unsuspend card';

  @override
  String get srsCardSuspended => 'Card suspended';

  @override
  String get srsEditQuestion => 'Edit question';

  @override
  String get srsResetLapses => 'Reset lapse count';

  @override
  String get srsProblemCardsTitle => 'Problem cards';

  @override
  String get srsProblemCardsEmpty => 'No leeches or suspended cards.';

  @override
  String get srsLeechesSection => 'Leeches';

  @override
  String get srsLeechesHint =>
      'Cards you keep forgetting. Rewording or splitting them usually helps.';

  @override
  String get srsSuspendedSection => 'Suspended';

  @override
  String get srsSuspendedHint =>
      'Never due until you unsuspend them. Their schedule is kept.';

  @override
  String get srsSuspendSelected => 'Suspend';

  @override
  String get srsUnsuspendSelected => 'Unsuspend';

  @override
  String srsNCardsSuspended(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count cards suspended',
      one: 'Card suspended',
    );
    return '$_temp0';
  }

  @override
  String srsNCardsUnsuspended(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count cards unsuspended',
      one: 'Card unsuspended',
    );
    return '$_temp0';
  }

  @override
  String srsNLapsesReset(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count lapse counts reset',
      one: 'Lapse count reset',
    );
    return '$_temp0';
  }

  @override
  String get srsLeechTag => 'leech';

  @override
  String srsLapseCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Forgotten $count times',
      one: 'Forgotten once',
    );
    return '$_temp0';
  }

  @override
  String srsLeechCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count leeches',
      one: '1 leech',
    );
    return '$_temp0';
  }

  @override
  String srsSuspendedCount(int count) {
    return '$count suspended';
  }

  @override
  String get settingsLeechThreshold => 'Mark as leech after';

  @override
  String get settingsLeechThresholdOff => 'Off';

  @override
  String settingsLeechThresholdValue(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count lapses',
      one: '1 lapse',
    );
    return '$_temp0';
  }

  @override
  String get settingsLeechThresholdDesc =>
      'A card you forget this many times after learning it shows up under Problem cards in the SRS overview.';

  @override
  String get statsForecastTitle => 'Upcoming reviews';

  @override
  String statsForecastTomorrow(int count) {
    return 'Tomorrow: $count';
  }

  @override
  String statsForecastWeek(int count) {
    return 'Next 7 days: $count';
  }

  @override
  String statsForecastMonth(int count) {
    return 'Next 30 days: $count';
  }

  @override
  String get settingsEffects => 'Effects';

  @override
  String get effectsOff => 'Off';

  @override
  String get effectsSubtle => 'Subtle';

  @override
  String get effectsLively => 'Lively';

  @override
  String get effectsFull => 'Full';

  @override
  String get effectsOffDesc => 'No animations; screens switch instantly';

  @override
  String get effectsSubtleDesc =>
      'Confetti on a correct answer and smooth transitions';

  @override
  String get effectsLivelyDesc =>
      'Adds a combo meter and highlights after a session';

  @override
  String get effectsFullDesc =>
      'Adds lightning at big combos, encouraging messages and vibration';

  @override
  String get effectsInfoTitle => 'Effect levels';

  @override
  String get effectsInfoCumulative =>
      'Each level includes everything from the one above it.';

  @override
  String comboSemantics(int count) {
    return '$count correct in a row';
  }

  @override
  String encourageCombo1(int count) {
    return '$count in a row!';
  }

  @override
  String encourageCombo2(int count) {
    return 'On fire! $count correct in a row';
  }

  @override
  String encourageCombo3(int count) {
    return 'Combo x$count, keep it going!';
  }

  @override
  String encourageCombo4(int count) {
    return 'Unstoppable: $count straight!';
  }

  @override
  String get encourageComeback1 => 'Nice recovery!';

  @override
  String get encourageComeback2 => 'Back on track!';

  @override
  String get encourageComeback3 => 'That\'s the spirit!';

  @override
  String get encourageHalfway1 => 'Halfway there!';

  @override
  String get encourageHalfway2 => 'Half done, you\'ve got this!';

  @override
  String encourageSteady1(int count) {
    return '$count done, keep going!';
  }

  @override
  String encourageSteady2(int count) {
    return '$count answered. Great focus!';
  }

  @override
  String get encourageOneMore1 => 'One more to go!';

  @override
  String get encourageOneMore2 => 'Last one coming up!';

  @override
  String get sessionHighlightsTitle => 'Highlights';

  @override
  String get highlightPerfect => 'No mistakes';

  @override
  String highlightCombo(int count) {
    return 'Combo x$count';
  }

  @override
  String highlightNewLearned(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count new cards learned',
      one: '1 new card learned',
    );
    return '$_temp0';
  }

  @override
  String highlightPromoted(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count cards promoted',
      one: '1 card promoted',
    );
    return '$_temp0';
  }

  @override
  String highlightRestingLong(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count cards resting for a month or more',
      one: '1 card resting for a month or more',
    );
    return '$_temp0';
  }

  @override
  String get highlightComeback => 'Comeback';

  @override
  String get highlightSpeedy => 'Quick thinker';

  @override
  String highlightMarathon(int count) {
    return 'Marathon: $count answers';
  }

  @override
  String funFactFastest(String seconds) {
    return 'Your fastest answer took $seconds s';
  }

  @override
  String funFactAllTime(String count) {
    return 'That makes $count answers all time';
  }

  @override
  String funFactAboveAverage(int mine, int average) {
    return '$mine% correct, above your recent average of $average%';
  }

  @override
  String funFactStudyTime(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'You studied for $count minutes',
      one: 'You studied for 1 minute',
    );
    return '$_temp0';
  }
}
