import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_nl.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('nl'),
  ];

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'Leerlus'**
  String get appTitle;

  /// No description provided for @settingsTooltip.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settingsTooltip;

  /// No description provided for @navBrowse.
  ///
  /// In en, this message translates to:
  /// **'Browse'**
  String get navBrowse;

  /// No description provided for @navBrowseSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Explore quizzes & categories'**
  String get navBrowseSubtitle;

  /// No description provided for @navSpacedRepetition.
  ///
  /// In en, this message translates to:
  /// **'Spaced Repetition'**
  String get navSpacedRepetition;

  /// No description provided for @navSpacedRepetitionSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Review your due cards'**
  String get navSpacedRepetitionSubtitle;

  /// No description provided for @navFavorites.
  ///
  /// In en, this message translates to:
  /// **'Favorites'**
  String get navFavorites;

  /// No description provided for @navFavoritesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Your saved quizzes'**
  String get navFavoritesSubtitle;

  /// No description provided for @navManageContent.
  ///
  /// In en, this message translates to:
  /// **'Manage Content'**
  String get navManageContent;

  /// No description provided for @navManageContentSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Create & edit questions'**
  String get navManageContentSubtitle;

  /// No description provided for @settingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settingsTitle;

  /// No description provided for @settingsResetSrs.
  ///
  /// In en, this message translates to:
  /// **'Reset all SRS data'**
  String get settingsResetSrs;

  /// No description provided for @settingsResetSrsDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Reset SRS Data'**
  String get settingsResetSrsDialogTitle;

  /// No description provided for @settingsResetSrsDialogContent.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to reset all SRS data? This cannot be undone.'**
  String get settingsResetSrsDialogContent;

  /// No description provided for @settingsResetSrsSuccess.
  ///
  /// In en, this message translates to:
  /// **'All SRS data reset'**
  String get settingsResetSrsSuccess;

  /// No description provided for @settingsVersion.
  ///
  /// In en, this message translates to:
  /// **'Version {version}'**
  String settingsVersion(String version);

  /// No description provided for @settingsLanguage.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get settingsLanguage;

  /// No description provided for @settingsLanguageSystem.
  ///
  /// In en, this message translates to:
  /// **'System default'**
  String get settingsLanguageSystem;

  /// No description provided for @settingsLanguageEnglish.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get settingsLanguageEnglish;

  /// No description provided for @settingsLanguageDutch.
  ///
  /// In en, this message translates to:
  /// **'Dutch'**
  String get settingsLanguageDutch;

  /// No description provided for @settingsTheme.
  ///
  /// In en, this message translates to:
  /// **'Theme'**
  String get settingsTheme;

  /// No description provided for @settingsThemeSystem.
  ///
  /// In en, this message translates to:
  /// **'System default'**
  String get settingsThemeSystem;

  /// No description provided for @settingsThemeLight.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get settingsThemeLight;

  /// No description provided for @settingsThemeDark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get settingsThemeDark;

  /// No description provided for @srsAlgoSectionTitle.
  ///
  /// In en, this message translates to:
  /// **'SRS Algorithm'**
  String get srsAlgoSectionTitle;

  /// No description provided for @srsAlgoSectionSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Adjust scheduling behaviour'**
  String get srsAlgoSectionSubtitle;

  /// No description provided for @srsAlgoLapseMultiplier.
  ///
  /// In en, this message translates to:
  /// **'Lapse multiplier'**
  String get srsAlgoLapseMultiplier;

  /// No description provided for @srsAlgoLapseDesc.
  ///
  /// In en, this message translates to:
  /// **'On \"Again\", keep this fraction of the card\'s interval. After relearning, the card continues from there.'**
  String get srsAlgoLapseDesc;

  /// No description provided for @srsAlgoAgainPenalty.
  ///
  /// In en, this message translates to:
  /// **'Again - ease penalty'**
  String get srsAlgoAgainPenalty;

  /// No description provided for @srsAlgoAgainDesc.
  ///
  /// In en, this message translates to:
  /// **'How much the ease factor drops on each lapse.'**
  String get srsAlgoAgainDesc;

  /// No description provided for @srsAlgoHardPenalty.
  ///
  /// In en, this message translates to:
  /// **'Hard - ease penalty'**
  String get srsAlgoHardPenalty;

  /// No description provided for @srsAlgoHardDesc.
  ///
  /// In en, this message translates to:
  /// **'How much the ease factor drops on \"Hard\".'**
  String get srsAlgoHardDesc;

  /// No description provided for @srsAlgoGoodAdjust.
  ///
  /// In en, this message translates to:
  /// **'Good - ease adjustment'**
  String get srsAlgoGoodAdjust;

  /// No description provided for @srsAlgoGoodDesc.
  ///
  /// In en, this message translates to:
  /// **'How much the ease factor shifts on \"Good\". Default 0 keeps it neutral.'**
  String get srsAlgoGoodDesc;

  /// No description provided for @srsAlgoEasyBonus.
  ///
  /// In en, this message translates to:
  /// **'Easy - ease bonus'**
  String get srsAlgoEasyBonus;

  /// No description provided for @srsAlgoEasyDesc.
  ///
  /// In en, this message translates to:
  /// **'How much the ease factor rises on \"Easy\".'**
  String get srsAlgoEasyDesc;

  /// No description provided for @srsAlgoHardStart.
  ///
  /// In en, this message translates to:
  /// **'Hard - start interval'**
  String get srsAlgoHardStart;

  /// No description provided for @srsAlgoHardStartDesc.
  ///
  /// In en, this message translates to:
  /// **'How soon a card you are still learning comes back on \"Hard\". Also the shortest interval Hard can give.'**
  String get srsAlgoHardStartDesc;

  /// No description provided for @srsAlgoGoodStart.
  ///
  /// In en, this message translates to:
  /// **'Good - start interval'**
  String get srsAlgoGoodStart;

  /// No description provided for @srsAlgoGoodStartDesc.
  ///
  /// In en, this message translates to:
  /// **'Interval when a new card is first answered \"Good\". Also the shortest interval Good can give.'**
  String get srsAlgoGoodStartDesc;

  /// No description provided for @srsAlgoEasyStart.
  ///
  /// In en, this message translates to:
  /// **'Easy - start interval'**
  String get srsAlgoEasyStart;

  /// No description provided for @srsAlgoEasyStartDesc.
  ///
  /// In en, this message translates to:
  /// **'Interval when a new card is first answered \"Easy\". Also the shortest interval Easy can give.'**
  String get srsAlgoEasyStartDesc;

  /// No description provided for @srsAlgoHardMultiplier.
  ///
  /// In en, this message translates to:
  /// **'Hard - interval multiplier'**
  String get srsAlgoHardMultiplier;

  /// No description provided for @srsAlgoHardMultiplierDesc.
  ///
  /// In en, this message translates to:
  /// **'On \"Hard\", the interval is multiplied by this, so the card comes back sooner than last time.'**
  String get srsAlgoHardMultiplierDesc;

  /// No description provided for @srsAlgoEasyMultiplier.
  ///
  /// In en, this message translates to:
  /// **'Easy - interval multiplier'**
  String get srsAlgoEasyMultiplier;

  /// No description provided for @srsAlgoEasyMultiplierDesc.
  ///
  /// In en, this message translates to:
  /// **'On \"Easy\", the interval grows by this much extra on top of the ease factor.'**
  String get srsAlgoEasyMultiplierDesc;

  /// No description provided for @srsAlgoInitialEase.
  ///
  /// In en, this message translates to:
  /// **'Initial ease factor'**
  String get srsAlgoInitialEase;

  /// No description provided for @srsAlgoInitialEaseDesc.
  ///
  /// In en, this message translates to:
  /// **'Starting ease factor for newly enrolled cards.'**
  String get srsAlgoInitialEaseDesc;

  /// No description provided for @srsAlgoMaxInterval.
  ///
  /// In en, this message translates to:
  /// **'Max interval'**
  String get srsAlgoMaxInterval;

  /// No description provided for @srsAlgoMaxIntervalDesc.
  ///
  /// In en, this message translates to:
  /// **'Longest interval a card can be scheduled.'**
  String get srsAlgoMaxIntervalDesc;

  /// No description provided for @srsAlgoMonths.
  ///
  /// In en, this message translates to:
  /// **'{count} mo'**
  String srsAlgoMonths(int count);

  /// No description provided for @srsAlgoYears.
  ///
  /// In en, this message translates to:
  /// **'{count} yr'**
  String srsAlgoYears(int count);

  /// No description provided for @srsAlgoResetDefaults.
  ///
  /// In en, this message translates to:
  /// **'Reset to defaults'**
  String get srsAlgoResetDefaults;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @confirm.
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get confirm;

  /// No description provided for @delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @reset.
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get reset;

  /// No description provided for @edit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get edit;

  /// No description provided for @duplicate.
  ///
  /// In en, this message translates to:
  /// **'Duplicate'**
  String get duplicate;

  /// No description provided for @required.
  ///
  /// In en, this message translates to:
  /// **'Required'**
  String get required;

  /// No description provided for @start.
  ///
  /// In en, this message translates to:
  /// **'Start'**
  String get start;

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get retry;

  /// No description provided for @back.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get back;

  /// No description provided for @home.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get home;

  /// No description provided for @remove.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get remove;

  /// No description provided for @saveChanges.
  ///
  /// In en, this message translates to:
  /// **'Save Changes'**
  String get saveChanges;

  /// No description provided for @foldersSection.
  ///
  /// In en, this message translates to:
  /// **'Folders'**
  String get foldersSection;

  /// No description provided for @quizzesSection.
  ///
  /// In en, this message translates to:
  /// **'Quizzes'**
  String get quizzesSection;

  /// No description provided for @questionsSection.
  ///
  /// In en, this message translates to:
  /// **'Questions'**
  String get questionsSection;

  /// No description provided for @emptyFolder.
  ///
  /// In en, this message translates to:
  /// **'Nothing here yet.'**
  String get emptyFolder;

  /// No description provided for @searchTooltip.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get searchTooltip;

  /// No description provided for @searchHint.
  ///
  /// In en, this message translates to:
  /// **'Search folders, quizzes & questions…'**
  String get searchHint;

  /// No description provided for @searchBrowseHint.
  ///
  /// In en, this message translates to:
  /// **'Search folders & quizzes…'**
  String get searchBrowseHint;

  /// No description provided for @searchNoResults.
  ///
  /// In en, this message translates to:
  /// **'No results found.'**
  String get searchNoResults;

  /// No description provided for @searchQuestionsHint.
  ///
  /// In en, this message translates to:
  /// **'Search questions…'**
  String get searchQuestionsHint;

  /// No description provided for @streakSectionTitle.
  ///
  /// In en, this message translates to:
  /// **'Streak'**
  String get streakSectionTitle;

  /// No description provided for @streakEnabledToggle.
  ///
  /// In en, this message translates to:
  /// **'Enable streak tracking'**
  String get streakEnabledToggle;

  /// No description provided for @streakEnabledSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Earn a streak day for each day you study'**
  String get streakEnabledSubtitle;

  /// No description provided for @streakNotifsToggle.
  ///
  /// In en, this message translates to:
  /// **'Daily reminder'**
  String get streakNotifsToggle;

  /// No description provided for @streakNotifsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Get a notification to keep your streak'**
  String get streakNotifsSubtitle;

  /// No description provided for @streakNotifsTime.
  ///
  /// In en, this message translates to:
  /// **'Reminder time'**
  String get streakNotifsTime;

  /// No description provided for @streakNotifsPermissionDenied.
  ///
  /// In en, this message translates to:
  /// **'Notification permission is required for reminders.'**
  String get streakNotifsPermissionDenied;

  /// No description provided for @streakNotifsBlockedTitle.
  ///
  /// In en, this message translates to:
  /// **'Notifications are blocked'**
  String get streakNotifsBlockedTitle;

  /// No description provided for @streakNotifsBlockedBody.
  ///
  /// In en, this message translates to:
  /// **'Notification permission for Leerlus is turned off in your system settings. Open settings to allow daily reminders.'**
  String get streakNotifsBlockedBody;

  /// No description provided for @streakNotifsBlockedWarning.
  ///
  /// In en, this message translates to:
  /// **'Reminders are on, but notifications are blocked in your system settings. Tap to fix.'**
  String get streakNotifsBlockedWarning;

  /// No description provided for @streakNotifsOpenSettings.
  ///
  /// In en, this message translates to:
  /// **'Open settings'**
  String get streakNotifsOpenSettings;

  /// No description provided for @streakNotifsOptions.
  ///
  /// In en, this message translates to:
  /// **'Notification options'**
  String get streakNotifsOptions;

  /// No description provided for @streakNotifsTest.
  ///
  /// In en, this message translates to:
  /// **'Send test notification'**
  String get streakNotifsTest;

  /// No description provided for @streakNotifsTestSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Shows one now and another in about a minute'**
  String get streakNotifsTestSubtitle;

  /// No description provided for @streakNotifsTestBody.
  ///
  /// In en, this message translates to:
  /// **'This is a test reminder from Leerlus.'**
  String get streakNotifsTestBody;

  /// No description provided for @streakNotifsTestSent.
  ///
  /// In en, this message translates to:
  /// **'Sent. A second one should arrive in about a minute.'**
  String get streakNotifsTestSent;

  /// No description provided for @streakNotifsTestFailed.
  ///
  /// In en, this message translates to:
  /// **'Notification failed: {error}'**
  String streakNotifsTestFailed(String error);

  /// No description provided for @streakNotifsSound.
  ///
  /// In en, this message translates to:
  /// **'Sound'**
  String get streakNotifsSound;

  /// No description provided for @streakNotifsSoundSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Play a sound with the reminder'**
  String get streakNotifsSoundSubtitle;

  /// No description provided for @streakNotifsVibration.
  ///
  /// In en, this message translates to:
  /// **'Vibration'**
  String get streakNotifsVibration;

  /// No description provided for @streakNotifsVibrationSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Vibrate the phone with the reminder'**
  String get streakNotifsVibrationSubtitle;

  /// No description provided for @streakResetButton.
  ///
  /// In en, this message translates to:
  /// **'Reset streak'**
  String get streakResetButton;

  /// No description provided for @streakResetDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Reset streak?'**
  String get streakResetDialogTitle;

  /// No description provided for @streakResetDialogContent.
  ///
  /// In en, this message translates to:
  /// **'Your current streak will be lost.'**
  String get streakResetDialogContent;

  /// No description provided for @streakCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 day streak} other{{count} day streak}}'**
  String streakCount(int count);

  /// No description provided for @streakFreezesRemaining.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No freezes left this week} =1{1 freeze left this week} other{{count} freezes left this week}}'**
  String streakFreezesRemaining(int count);

  /// No description provided for @streakContinued.
  ///
  /// In en, this message translates to:
  /// **'Streak continued!'**
  String get streakContinued;

  /// No description provided for @streakContinuedBody.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{You\'re on a 1-day streak!} other{You\'re on a {count}-day streak!}}'**
  String streakContinuedBody(int count);

  /// No description provided for @streakFreezeUsed.
  ///
  /// In en, this message translates to:
  /// **'Freeze used!'**
  String get streakFreezeUsed;

  /// No description provided for @streakFreezeUsedBody.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No freezes left this week} =1{1 freeze left this week} other{{count} freezes left this week}}'**
  String streakFreezeUsedBody(int count);

  /// No description provided for @streakReset.
  ///
  /// In en, this message translates to:
  /// **'Streak reset'**
  String get streakReset;

  /// No description provided for @streakResetBody.
  ///
  /// In en, this message translates to:
  /// **'Out of freezes, starting fresh at 1 day.'**
  String get streakResetBody;

  /// No description provided for @streakInfoTitle.
  ///
  /// In en, this message translates to:
  /// **'Streak'**
  String get streakInfoTitle;

  /// No description provided for @streakLostTitle.
  ///
  /// In en, this message translates to:
  /// **'Streak ended'**
  String get streakLostTitle;

  /// No description provided for @streakLostBody.
  ///
  /// In en, this message translates to:
  /// **'You missed too many days and ran out of freezes, so your {count} day streak has ended. Start a new one today!'**
  String streakLostBody(int count);

  /// No description provided for @streakLostDismiss.
  ///
  /// In en, this message translates to:
  /// **'OK'**
  String get streakLostDismiss;

  /// No description provided for @streakBest.
  ///
  /// In en, this message translates to:
  /// **'Best: {count, plural, =1{1 day} other{{count} days}}'**
  String streakBest(int count);

  /// No description provided for @streakFreezesRestockOn.
  ///
  /// In en, this message translates to:
  /// **'Restocks on {date}'**
  String streakFreezesRestockOn(String date);

  /// No description provided for @streakCalendarButton.
  ///
  /// In en, this message translates to:
  /// **'Calendar'**
  String get streakCalendarButton;

  /// No description provided for @streakCalendarLegendStudied.
  ///
  /// In en, this message translates to:
  /// **'Studied'**
  String get streakCalendarLegendStudied;

  /// No description provided for @streakCalendarLegendFreeze.
  ///
  /// In en, this message translates to:
  /// **'Freeze'**
  String get streakCalendarLegendFreeze;

  /// No description provided for @favoritesTitle.
  ///
  /// In en, this message translates to:
  /// **'Favorites'**
  String get favoritesTitle;

  /// No description provided for @favoritesEmpty.
  ///
  /// In en, this message translates to:
  /// **'No favorite quizzes yet.'**
  String get favoritesEmpty;

  /// No description provided for @srsTitle.
  ///
  /// In en, this message translates to:
  /// **'Spaced Repetition'**
  String get srsTitle;

  /// No description provided for @srsNoQuestions.
  ///
  /// In en, this message translates to:
  /// **'No spaced repetition questions available'**
  String get srsNoQuestions;

  /// No description provided for @srsDue.
  ///
  /// In en, this message translates to:
  /// **'{count} due'**
  String srsDue(int count);

  /// No description provided for @srsCards.
  ///
  /// In en, this message translates to:
  /// **'{count} cards'**
  String srsCards(int count);

  /// No description provided for @srsOldestOverdue.
  ///
  /// In en, this message translates to:
  /// **'oldest {time} overdue'**
  String srsOldestOverdue(String time);

  /// No description provided for @srsNextIn.
  ///
  /// In en, this message translates to:
  /// **'next in {time}'**
  String srsNextIn(String time);

  /// No description provided for @srsStartNormalQuiz.
  ///
  /// In en, this message translates to:
  /// **'Start normal quiz'**
  String get srsStartNormalQuiz;

  /// No description provided for @srsNoSrsScheduling.
  ///
  /// In en, this message translates to:
  /// **'No SRS scheduling'**
  String get srsNoSrsScheduling;

  /// No description provided for @srsRemoveFromSrs.
  ///
  /// In en, this message translates to:
  /// **'Remove from SRS'**
  String get srsRemoveFromSrs;

  /// No description provided for @srsRemoveDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Remove from spaced repetition?'**
  String get srsRemoveDialogTitle;

  /// No description provided for @srsRemoveDialogContent.
  ///
  /// In en, this message translates to:
  /// **'All SRS progress for \"{quizTitle}\" will be lost. This cannot be undone.'**
  String srsRemoveDialogContent(String quizTitle);

  /// No description provided for @srsNoQuestionsDue.
  ///
  /// In en, this message translates to:
  /// **'No questions due'**
  String get srsNoQuestionsDue;

  /// No description provided for @srsSessionComplete.
  ///
  /// In en, this message translates to:
  /// **'Session Complete'**
  String get srsSessionComplete;

  /// No description provided for @srsQuestionsReviewed.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 question reviewed} other{{count} questions reviewed}}'**
  String srsQuestionsReviewed(int count);

  /// No description provided for @srsAllCaughtUp.
  ///
  /// In en, this message translates to:
  /// **'All caught up!'**
  String get srsAllCaughtUp;

  /// No description provided for @srsNoMoreDue.
  ///
  /// In en, this message translates to:
  /// **'No more questions due right now.'**
  String get srsNoMoreDue;

  /// No description provided for @srsStillDue.
  ///
  /// In en, this message translates to:
  /// **'Still due'**
  String get srsStillDue;

  /// No description provided for @srsQuestionsDue.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 question due} other{{count} questions due}}'**
  String srsQuestionsDue(int count);

  /// No description provided for @srsBackToSpacedRepetition.
  ///
  /// In en, this message translates to:
  /// **'Back to Spaced Repetition'**
  String get srsBackToSpacedRepetition;

  /// No description provided for @srsReviewAll.
  ///
  /// In en, this message translates to:
  /// **'Review all'**
  String get srsReviewAll;

  /// No description provided for @srsAllDueTitle.
  ///
  /// In en, this message translates to:
  /// **'All due questions'**
  String get srsAllDueTitle;

  /// No description provided for @srsQuickReviewLabel.
  ///
  /// In en, this message translates to:
  /// **'Quick review {count}'**
  String srsQuickReviewLabel(int count);

  /// No description provided for @srsQuickReviewTooltip.
  ///
  /// In en, this message translates to:
  /// **'Quick review {count} most overdue'**
  String srsQuickReviewTooltip(int count);

  /// No description provided for @srsReviewAllTooltip.
  ///
  /// In en, this message translates to:
  /// **'Review all {count}'**
  String srsReviewAllTooltip(int count);

  /// No description provided for @srsContinueStillDue.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Continue · 1 still due} other{Continue · {count} still due}}'**
  String srsContinueStillDue(int count);

  /// No description provided for @srsQuestionCount.
  ///
  /// In en, this message translates to:
  /// **'{count} questions'**
  String srsQuestionCount(int count);

  /// No description provided for @srsViewListView.
  ///
  /// In en, this message translates to:
  /// **'List view'**
  String get srsViewListView;

  /// No description provided for @srsViewFolderView.
  ///
  /// In en, this message translates to:
  /// **'Folder view'**
  String get srsViewFolderView;

  /// No description provided for @srsHowWellKnew.
  ///
  /// In en, this message translates to:
  /// **'How well did you know this?'**
  String get srsHowWellKnew;

  /// No description provided for @srsAgain.
  ///
  /// In en, this message translates to:
  /// **'Again'**
  String get srsAgain;

  /// No description provided for @srsHard.
  ///
  /// In en, this message translates to:
  /// **'Hard'**
  String get srsHard;

  /// No description provided for @srsGood.
  ///
  /// In en, this message translates to:
  /// **'Good'**
  String get srsGood;

  /// No description provided for @srsEasy.
  ///
  /// In en, this message translates to:
  /// **'Easy'**
  String get srsEasy;

  /// No description provided for @srsMapNoBorders.
  ///
  /// In en, this message translates to:
  /// **'No borders'**
  String get srsMapNoBorders;

  /// No description provided for @srsMapNoBordersTooltip.
  ///
  /// In en, this message translates to:
  /// **'Next time: find it without borders'**
  String get srsMapNoBordersTooltip;

  /// No description provided for @durationNow.
  ///
  /// In en, this message translates to:
  /// **'now'**
  String get durationNow;

  /// No description provided for @durationSeconds.
  ///
  /// In en, this message translates to:
  /// **'{n}s'**
  String durationSeconds(int n);

  /// No description provided for @durationDays.
  ///
  /// In en, this message translates to:
  /// **'{n}d'**
  String durationDays(int n);

  /// No description provided for @durationHours.
  ///
  /// In en, this message translates to:
  /// **'{n}h'**
  String durationHours(int n);

  /// No description provided for @durationMinutes.
  ///
  /// In en, this message translates to:
  /// **'{n}m'**
  String durationMinutes(int n);

  /// No description provided for @quizCompleted.
  ///
  /// In en, this message translates to:
  /// **'Quiz Completed'**
  String get quizCompleted;

  /// No description provided for @noQuestions.
  ///
  /// In en, this message translates to:
  /// **'No questions'**
  String get noQuestions;

  /// No description provided for @manageContentTitle.
  ///
  /// In en, this message translates to:
  /// **'Manage Content'**
  String get manageContentTitle;

  /// No description provided for @addFolder.
  ///
  /// In en, this message translates to:
  /// **'Add Folder'**
  String get addFolder;

  /// No description provided for @addQuiz.
  ///
  /// In en, this message translates to:
  /// **'Add Quiz'**
  String get addQuiz;

  /// No description provided for @addQuestion.
  ///
  /// In en, this message translates to:
  /// **'Add Question'**
  String get addQuestion;

  /// No description provided for @importExportTooltip.
  ///
  /// In en, this message translates to:
  /// **'Import and export'**
  String get importExportTooltip;

  /// No description provided for @importLusMenu.
  ///
  /// In en, this message translates to:
  /// **'Import Leerlus pack (.lus)'**
  String get importLusMenu;

  /// No description provided for @importAnkiMenu.
  ///
  /// In en, this message translates to:
  /// **'Import from Anki (.apkg, .colpkg)'**
  String get importAnkiMenu;

  /// No description provided for @importTextMenu.
  ///
  /// In en, this message translates to:
  /// **'Import text file (.txt, .csv)'**
  String get importTextMenu;

  /// No description provided for @exportLusMenu.
  ///
  /// In en, this message translates to:
  /// **'Export all as Leerlus pack (.lus)'**
  String get exportLusMenu;

  /// No description provided for @exportAnkiMenu.
  ///
  /// In en, this message translates to:
  /// **'Export all as Anki deck (.apkg)'**
  String get exportAnkiMenu;

  /// No description provided for @exportFolderTooltip.
  ///
  /// In en, this message translates to:
  /// **'Export folder (.lus)'**
  String get exportFolderTooltip;

  /// No description provided for @exportQuizTooltip.
  ///
  /// In en, this message translates to:
  /// **'Export quiz (.lus)'**
  String get exportQuizTooltip;

  /// No description provided for @exportFolderAnki.
  ///
  /// In en, this message translates to:
  /// **'Export folder to Anki'**
  String get exportFolderAnki;

  /// No description provided for @exportQuizAnki.
  ///
  /// In en, this message translates to:
  /// **'Export quiz to Anki'**
  String get exportQuizAnki;

  /// No description provided for @exportFormatLus.
  ///
  /// In en, this message translates to:
  /// **'Leerlus pack (.lus)'**
  String get exportFormatLus;

  /// No description provided for @exportFormatAnki.
  ///
  /// In en, this message translates to:
  /// **'Anki deck (.apkg)'**
  String get exportFormatAnki;

  /// No description provided for @flashcardFallbackTitle.
  ///
  /// In en, this message translates to:
  /// **'Flashcard'**
  String get flashcardFallbackTitle;

  /// No description provided for @importTextAnswerType.
  ///
  /// In en, this message translates to:
  /// **'Rows become'**
  String get importTextAnswerType;

  /// No description provided for @importTextAsFlashcards.
  ///
  /// In en, this message translates to:
  /// **'Flashcards'**
  String get importTextAsFlashcards;

  /// No description provided for @importTextAsTyped.
  ///
  /// In en, this message translates to:
  /// **'Typed answer questions'**
  String get importTextAsTyped;

  /// No description provided for @importSkippedCards.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 card could not be converted} other{{count} cards could not be converted}}'**
  String importSkippedCards(int count);

  /// No description provided for @ankiSkippedTitle.
  ///
  /// In en, this message translates to:
  /// **'Some questions stay behind'**
  String get ankiSkippedTitle;

  /// No description provided for @ankiSkippedBody.
  ///
  /// In en, this message translates to:
  /// **'Anki has nothing like these questions, so they are left out of the export:'**
  String get ankiSkippedBody;

  /// No description provided for @ankiNothingToExport.
  ///
  /// In en, this message translates to:
  /// **'Nothing to export'**
  String get ankiNothingToExport;

  /// No description provided for @ankiNothingToExportBody.
  ///
  /// In en, this message translates to:
  /// **'None of these questions can be exported to Anki:'**
  String get ankiNothingToExportBody;

  /// No description provided for @ankiExportAnyway.
  ///
  /// In en, this message translates to:
  /// **'Export the rest'**
  String get ankiExportAnyway;

  /// No description provided for @ankiSkippedMap.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 map question} other{{count} map questions}}'**
  String ankiSkippedMap(int count);

  /// No description provided for @ankiSkippedImageClick.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 image click question} other{{count} image click questions}}'**
  String ankiSkippedImageClick(int count);

  /// No description provided for @ankiSkippedExternal.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 external quiz} other{{count} external quizzes}}'**
  String ankiSkippedExternal(int count);

  /// No description provided for @ankiSkippedOcclusion.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 question with image occlusion} other{{count} questions with image occlusion}}'**
  String ankiSkippedOcclusion(int count);

  /// No description provided for @ankiSkippedOther.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 other question} other{{count} other questions}}'**
  String ankiSkippedOther(int count);

  /// No description provided for @moveTooltip.
  ///
  /// In en, this message translates to:
  /// **'Move'**
  String get moveTooltip;

  /// No description provided for @moveToFolderTitle.
  ///
  /// In en, this message translates to:
  /// **'Move to folder'**
  String get moveToFolderTitle;

  /// No description provided for @moveHereButton.
  ///
  /// In en, this message translates to:
  /// **'Move here'**
  String get moveHereButton;

  /// No description provided for @rootFolderCrumb.
  ///
  /// In en, this message translates to:
  /// **'All content'**
  String get rootFolderCrumb;

  /// No description provided for @noSubfolders.
  ///
  /// In en, this message translates to:
  /// **'No subfolders'**
  String get noSubfolders;

  /// No description provided for @exportSelectionTooltip.
  ///
  /// In en, this message translates to:
  /// **'Export selection'**
  String get exportSelectionTooltip;

  /// No description provided for @exportSelectionShareSubject.
  ///
  /// In en, this message translates to:
  /// **'Leerlus selection export'**
  String get exportSelectionShareSubject;

  /// No description provided for @deleteNItemsContent.
  ///
  /// In en, this message translates to:
  /// **'Selected folders are deleted with everything inside them.'**
  String get deleteNItemsContent;

  /// No description provided for @moveNItemsDone.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 item moved} other{{count} items moved}}'**
  String moveNItemsDone(int count);

  /// No description provided for @deleteNItemsTitle.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Delete 1 item?} other{Delete {count} items?}}'**
  String deleteNItemsTitle(int count);

  /// No description provided for @moveToQuizMenu.
  ///
  /// In en, this message translates to:
  /// **'Move to quiz'**
  String get moveToQuizMenu;

  /// No description provided for @moveToQuizTitle.
  ///
  /// In en, this message translates to:
  /// **'Move to quiz'**
  String get moveToQuizTitle;

  /// No description provided for @moveToQuizSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search quizzes…'**
  String get moveToQuizSearchHint;

  /// No description provided for @moveNoOtherQuizzes.
  ///
  /// In en, this message translates to:
  /// **'No other quizzes available'**
  String get moveNoOtherQuizzes;

  /// No description provided for @moveQuestionDone.
  ///
  /// In en, this message translates to:
  /// **'Question moved'**
  String get moveQuestionDone;

  /// No description provided for @selectItems.
  ///
  /// In en, this message translates to:
  /// **'Select'**
  String get selectItems;

  /// No description provided for @selectAll.
  ///
  /// In en, this message translates to:
  /// **'Select all'**
  String get selectAll;

  /// No description provided for @nSelected.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 selected} other{{count} selected}}'**
  String nSelected(int count);

  /// No description provided for @deleteNQuestionsTitle.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Delete 1 question?} other{Delete {count} questions?}}'**
  String deleteNQuestionsTitle(int count);

  /// No description provided for @deleteNQuestionsDone.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 question deleted} other{{count} questions deleted}}'**
  String deleteNQuestionsDone(int count);

  /// No description provided for @moveNQuestionsDone.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 question moved} other{{count} questions moved}}'**
  String moveNQuestionsDone(int count);

  /// No description provided for @duplicateNQuestionsDone.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 question duplicated} other{{count} questions duplicated}}'**
  String duplicateNQuestionsDone(int count);

  /// No description provided for @moveToQuizNoFolder.
  ///
  /// In en, this message translates to:
  /// **'No folder'**
  String get moveToQuizNoFolder;

  /// No description provided for @importAction.
  ///
  /// In en, this message translates to:
  /// **'Import'**
  String get importAction;

  /// No description provided for @importedItemsCount.
  ///
  /// In en, this message translates to:
  /// **'Imported {count} new items'**
  String importedItemsCount(int count);

  /// No description provided for @importAlreadyUpToDate.
  ///
  /// In en, this message translates to:
  /// **'Already up to date'**
  String get importAlreadyUpToDate;

  /// No description provided for @importUpdatedCount.
  ///
  /// In en, this message translates to:
  /// **'Updated {count} existing items'**
  String importUpdatedCount(int count);

  /// No description provided for @importInsertedAndUpdatedCount.
  ///
  /// In en, this message translates to:
  /// **'Imported {inserted} new items, updated {updated}'**
  String importInsertedAndUpdatedCount(int inserted, int updated);

  /// No description provided for @importOptionsTitle.
  ///
  /// In en, this message translates to:
  /// **'Import'**
  String get importOptionsTitle;

  /// No description provided for @importUpdateExisting.
  ///
  /// In en, this message translates to:
  /// **'Update existing items'**
  String get importUpdateExisting;

  /// No description provided for @importUpdateExistingSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Overwrite items already in your library with the version from this file. Your study progress and folder layout are kept.'**
  String get importUpdateExistingSubtitle;

  /// No description provided for @importInProgress.
  ///
  /// In en, this message translates to:
  /// **'Importing…'**
  String get importInProgress;

  /// No description provided for @deleteInProgress.
  ///
  /// In en, this message translates to:
  /// **'Deleting…'**
  String get deleteInProgress;

  /// No description provided for @importCancelled.
  ///
  /// In en, this message translates to:
  /// **'Import cancelled'**
  String get importCancelled;

  /// No description provided for @importProgressFile.
  ///
  /// In en, this message translates to:
  /// **'Importing {current} of {total}: {name}…'**
  String importProgressFile(int current, int total, String name);

  /// No description provided for @importSomeFilesFailed.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 file could not be imported} other{{count} files could not be imported}}: {names}'**
  String importSomeFilesFailed(int count, String names);

  /// No description provided for @importFailed.
  ///
  /// In en, this message translates to:
  /// **'Import failed: {error}'**
  String importFailed(Object error);

  /// No description provided for @exportFailed.
  ///
  /// In en, this message translates to:
  /// **'Export failed: {error}'**
  String exportFailed(Object error);

  /// No description provided for @exportInProgress.
  ///
  /// In en, this message translates to:
  /// **'Exporting…'**
  String get exportInProgress;

  /// No description provided for @exportSaveDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Save export'**
  String get exportSaveDialogTitle;

  /// No description provided for @exportCancelled.
  ///
  /// In en, this message translates to:
  /// **'Export cancelled'**
  String get exportCancelled;

  /// No description provided for @exportedTo.
  ///
  /// In en, this message translates to:
  /// **'Exported to {path}'**
  String exportedTo(Object path);

  /// No description provided for @folderContents.
  ///
  /// In en, this message translates to:
  /// **'Folder contents'**
  String get folderContents;

  /// No description provided for @emptyFolderManage.
  ///
  /// In en, this message translates to:
  /// **'Empty. Tap + to add a folder or quiz.'**
  String get emptyFolderManage;

  /// No description provided for @deleteFolderTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete Folder?'**
  String get deleteFolderTitle;

  /// No description provided for @deleteFolderContent.
  ///
  /// In en, this message translates to:
  /// **'This will delete \"{name}\" and everything inside it.'**
  String deleteFolderContent(String name);

  /// No description provided for @deleteQuizTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete Quiz?'**
  String get deleteQuizTitle;

  /// No description provided for @deleteQuizContent.
  ///
  /// In en, this message translates to:
  /// **'This will delete \"{name}\" and all its questions.'**
  String deleteQuizContent(String name);

  /// No description provided for @questionsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Questions'**
  String get questionsSubtitle;

  /// No description provided for @noQuestionsYet.
  ///
  /// In en, this message translates to:
  /// **'No questions yet. Add one below.'**
  String get noQuestionsYet;

  /// No description provided for @deleteQuestionTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete Question?'**
  String get deleteQuestionTitle;

  /// No description provided for @answerTypeMultipleChoiceChip.
  ///
  /// In en, this message translates to:
  /// **'Multiple choice'**
  String get answerTypeMultipleChoiceChip;

  /// No description provided for @answerTypeTypedChip.
  ///
  /// In en, this message translates to:
  /// **'Typed'**
  String get answerTypeTypedChip;

  /// No description provided for @answerTypeImageClickChip.
  ///
  /// In en, this message translates to:
  /// **'Image click'**
  String get answerTypeImageClickChip;

  /// No description provided for @editFolderAppBarTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit Folder'**
  String get editFolderAppBarTitle;

  /// No description provided for @addFolderAppBarTitle.
  ///
  /// In en, this message translates to:
  /// **'Add Folder'**
  String get addFolderAppBarTitle;

  /// No description provided for @folderNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Folder name'**
  String get folderNameLabel;

  /// No description provided for @folderImageOptional.
  ///
  /// In en, this message translates to:
  /// **'Folder image (optional)'**
  String get folderImageOptional;

  /// No description provided for @editQuizAppBarTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit Quiz'**
  String get editQuizAppBarTitle;

  /// No description provided for @addQuizAppBarTitle.
  ///
  /// In en, this message translates to:
  /// **'Add Quiz'**
  String get addQuizAppBarTitle;

  /// No description provided for @titleLabel.
  ///
  /// In en, this message translates to:
  /// **'Title'**
  String get titleLabel;

  /// No description provided for @quizImageOptional.
  ///
  /// In en, this message translates to:
  /// **'Quiz image (optional)'**
  String get quizImageOptional;

  /// No description provided for @languageCodeLabel.
  ///
  /// In en, this message translates to:
  /// **'Language code'**
  String get languageCodeLabel;

  /// No description provided for @languageCodeHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. en, nl, de, fr'**
  String get languageCodeHint;

  /// No description provided for @editQuestionAppBarTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit Question'**
  String get editQuestionAppBarTitle;

  /// No description provided for @addQuestionAppBarTitle.
  ///
  /// In en, this message translates to:
  /// **'Add Question'**
  String get addQuestionAppBarTitle;

  /// No description provided for @questionLabel.
  ///
  /// In en, this message translates to:
  /// **'Question'**
  String get questionLabel;

  /// No description provided for @answerTypeLabel.
  ///
  /// In en, this message translates to:
  /// **'Answer type'**
  String get answerTypeLabel;

  /// No description provided for @optionsLabel.
  ///
  /// In en, this message translates to:
  /// **'Options'**
  String get optionsLabel;

  /// No description provided for @optionN.
  ///
  /// In en, this message translates to:
  /// **'Option {n}'**
  String optionN(int n);

  /// No description provided for @radioCorrectHint.
  ///
  /// In en, this message translates to:
  /// **'Radio button = correct answer'**
  String get radioCorrectHint;

  /// No description provided for @checkboxCorrectHint.
  ///
  /// In en, this message translates to:
  /// **'Check all correct answers'**
  String get checkboxCorrectHint;

  /// No description provided for @addOption.
  ///
  /// In en, this message translates to:
  /// **'Add option'**
  String get addOption;

  /// No description provided for @multipleCorrectAnswers.
  ///
  /// In en, this message translates to:
  /// **'Multiple correct answers'**
  String get multipleCorrectAnswers;

  /// No description provided for @showCorrectCount.
  ///
  /// In en, this message translates to:
  /// **'Show answer count'**
  String get showCorrectCount;

  /// No description provided for @showCorrectCountSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Tell students how many answers to select'**
  String get showCorrectCountSubtitle;

  /// No description provided for @checkAnswer.
  ///
  /// In en, this message translates to:
  /// **'Submit'**
  String get checkAnswer;

  /// No description provided for @selectAllThatApply.
  ///
  /// In en, this message translates to:
  /// **'Select all that apply'**
  String get selectAllThatApply;

  /// No description provided for @selectNCorrectAnswers.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Select 1 correct answer} other{Select {count} correct answers}}'**
  String selectNCorrectAnswers(int count);

  /// No description provided for @selectAtLeastOneCorrect.
  ///
  /// In en, this message translates to:
  /// **'Please mark at least one option as correct'**
  String get selectAtLeastOneCorrect;

  /// No description provided for @duplicateOption.
  ///
  /// In en, this message translates to:
  /// **'Options must be unique'**
  String get duplicateOption;

  /// No description provided for @acceptedAnswersLabel.
  ///
  /// In en, this message translates to:
  /// **'Accepted Answers'**
  String get acceptedAnswersLabel;

  /// No description provided for @acceptedAnswerN.
  ///
  /// In en, this message translates to:
  /// **'Accepted answer {n}'**
  String acceptedAnswerN(int n);

  /// No description provided for @atLeastOneRequired.
  ///
  /// In en, this message translates to:
  /// **'At least one required'**
  String get atLeastOneRequired;

  /// No description provided for @addVariant.
  ///
  /// In en, this message translates to:
  /// **'Add variant'**
  String get addVariant;

  /// No description provided for @clickAreaImageLabel.
  ///
  /// In en, this message translates to:
  /// **'Click area image'**
  String get clickAreaImageLabel;

  /// No description provided for @defineClickAreas.
  ///
  /// In en, this message translates to:
  /// **'Define Click Areas'**
  String get defineClickAreas;

  /// No description provided for @editClickAreas.
  ///
  /// In en, this message translates to:
  /// **'Edit Click Areas ({count, plural, =1{1 area} other{{count} areas}})'**
  String editClickAreas(int count);

  /// No description provided for @areasDefinedCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 area} other{{count} areas}} defined ✓'**
  String areasDefinedCount(int count);

  /// No description provided for @pleaseDefineClickArea.
  ///
  /// In en, this message translates to:
  /// **'Please define at least one click area'**
  String get pleaseDefineClickArea;

  /// No description provided for @flashcardSwapSides.
  ///
  /// In en, this message translates to:
  /// **'Swap front and back'**
  String get flashcardSwapSides;

  /// No description provided for @flashcardFrontSide.
  ///
  /// In en, this message translates to:
  /// **'Front side'**
  String get flashcardFrontSide;

  /// No description provided for @flashcardBackSide.
  ///
  /// In en, this message translates to:
  /// **'Back side'**
  String get flashcardBackSide;

  /// No description provided for @flashcardFrontTextOptional.
  ///
  /// In en, this message translates to:
  /// **'Front text (optional)'**
  String get flashcardFrontTextOptional;

  /// No description provided for @flashcardBackTextOptional.
  ///
  /// In en, this message translates to:
  /// **'Back text (optional)'**
  String get flashcardBackTextOptional;

  /// No description provided for @flashcardFrontRequired.
  ///
  /// In en, this message translates to:
  /// **'Front side needs at least text or an image'**
  String get flashcardFrontRequired;

  /// No description provided for @flashcardBackRequired.
  ///
  /// In en, this message translates to:
  /// **'Back side needs at least text or an image'**
  String get flashcardBackRequired;

  /// No description provided for @flashcardSaveAndAddReversed.
  ///
  /// In en, this message translates to:
  /// **'Save & add reversed copy'**
  String get flashcardSaveAndAddReversed;

  /// No description provided for @explanationOptional.
  ///
  /// In en, this message translates to:
  /// **'Explanation (optional)'**
  String get explanationOptional;

  /// No description provided for @explanationTitle.
  ///
  /// In en, this message translates to:
  /// **'Explanation'**
  String get explanationTitle;

  /// No description provided for @showExplanation.
  ///
  /// In en, this message translates to:
  /// **'Show explanation'**
  String get showExplanation;

  /// No description provided for @closeExplanation.
  ///
  /// In en, this message translates to:
  /// **'Close explanation'**
  String get closeExplanation;

  /// No description provided for @closeImage.
  ///
  /// In en, this message translates to:
  /// **'Close image'**
  String get closeImage;

  /// No description provided for @explanationMarkdownHint.
  ///
  /// In en, this message translates to:
  /// **'Supports Markdown: ***bold italic***, * lists, ### headings'**
  String get explanationMarkdownHint;

  /// No description provided for @saveQuestion.
  ///
  /// In en, this message translates to:
  /// **'Save Question'**
  String get saveQuestion;

  /// No description provided for @answerTypeMCLabel.
  ///
  /// In en, this message translates to:
  /// **'Multiple Choice'**
  String get answerTypeMCLabel;

  /// No description provided for @answerTypeTypedLabel.
  ///
  /// In en, this message translates to:
  /// **'Typed'**
  String get answerTypeTypedLabel;

  /// No description provided for @answerTypeImageClickLabel.
  ///
  /// In en, this message translates to:
  /// **'Image Click'**
  String get answerTypeImageClickLabel;

  /// No description provided for @answerTypeFlashcardLabel.
  ///
  /// In en, this message translates to:
  /// **'Flashcard'**
  String get answerTypeFlashcardLabel;

  /// No description provided for @answerTypeSortingLabel.
  ///
  /// In en, this message translates to:
  /// **'Sorting'**
  String get answerTypeSortingLabel;

  /// No description provided for @answerTypeSortingChip.
  ///
  /// In en, this message translates to:
  /// **'Sorting'**
  String get answerTypeSortingChip;

  /// No description provided for @answerTypeSetLabel.
  ///
  /// In en, this message translates to:
  /// **'Set'**
  String get answerTypeSetLabel;

  /// No description provided for @answerTypeSetChip.
  ///
  /// In en, this message translates to:
  /// **'Set'**
  String get answerTypeSetChip;

  /// No description provided for @answerTypeExternalLabel.
  ///
  /// In en, this message translates to:
  /// **'External quiz'**
  String get answerTypeExternalLabel;

  /// No description provided for @answerTypeExternalChip.
  ///
  /// In en, this message translates to:
  /// **'External'**
  String get answerTypeExternalChip;

  /// No description provided for @answerTypeMapRegionLabel.
  ///
  /// In en, this message translates to:
  /// **'Map'**
  String get answerTypeMapRegionLabel;

  /// No description provided for @answerTypeMapRegionChip.
  ///
  /// In en, this message translates to:
  /// **'Map'**
  String get answerTypeMapRegionChip;

  /// No description provided for @mapRegionNoMap.
  ///
  /// In en, this message translates to:
  /// **'The map for this question is missing. Import its pack again, or sync with a device that has it.'**
  String get mapRegionNoMap;

  /// No description provided for @mapRegionMissingRegion.
  ///
  /// In en, this message translates to:
  /// **'Region {id} is not on this map.'**
  String mapRegionMissingRegion(String id);

  /// No description provided for @mapRegionYouTapped.
  ///
  /// In en, this message translates to:
  /// **'You tapped {name}'**
  String mapRegionYouTapped(String name);

  /// No description provided for @mapRegionPickHint.
  ///
  /// In en, this message translates to:
  /// **'Tap the region this question asks for.'**
  String get mapRegionPickHint;

  /// No description provided for @mapEditNotice.
  ///
  /// In en, this message translates to:
  /// **'Map questions can\'t be fully edited in the app yet. Here you can change the text and pick a different region. To create map questions or change the map itself, build a .lus file externally and import it.'**
  String get mapEditNotice;

  /// No description provided for @mapRegionSelected.
  ///
  /// In en, this message translates to:
  /// **'Selected: {name}'**
  String mapRegionSelected(String name);

  /// No description provided for @externalOpenWebsite.
  ///
  /// In en, this message translates to:
  /// **'Open website'**
  String get externalOpenWebsite;

  /// No description provided for @externalOpenFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not open the website.'**
  String get externalOpenFailed;

  /// No description provided for @externalInAppTitle.
  ///
  /// In en, this message translates to:
  /// **'In the app'**
  String get externalInAppTitle;

  /// No description provided for @externalNotAvailableTitle.
  ///
  /// In en, this message translates to:
  /// **'Not available on this platform'**
  String get externalNotAvailableTitle;

  /// No description provided for @externalNotAvailableBody.
  ///
  /// In en, this message translates to:
  /// **'This quiz is practised in an app on {platforms}.'**
  String externalNotAvailableBody(String platforms);

  /// No description provided for @externalPractiseAnyway.
  ///
  /// In en, this message translates to:
  /// **'Practise anyway'**
  String get externalPractiseAnyway;

  /// No description provided for @externalSkipForNow.
  ///
  /// In en, this message translates to:
  /// **'Skip for now'**
  String get externalSkipForNow;

  /// No description provided for @externalScorePrompt.
  ///
  /// In en, this message translates to:
  /// **'How many did you get right?'**
  String get externalScorePrompt;

  /// No description provided for @externalCorrectLabel.
  ///
  /// In en, this message translates to:
  /// **'Correct'**
  String get externalCorrectLabel;

  /// No description provided for @externalTotalLabel.
  ///
  /// In en, this message translates to:
  /// **'Total'**
  String get externalTotalLabel;

  /// No description provided for @externalSubmit.
  ///
  /// In en, this message translates to:
  /// **'Submit'**
  String get externalSubmit;

  /// No description provided for @externalScoreInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a score from 0 up to the total.'**
  String get externalScoreInvalid;

  /// No description provided for @externalHistoryTitle.
  ///
  /// In en, this message translates to:
  /// **'Recent rounds'**
  String get externalHistoryTitle;

  /// No description provided for @externalHistoryEmpty.
  ///
  /// In en, this message translates to:
  /// **'No rounds recorded yet.'**
  String get externalHistoryEmpty;

  /// No description provided for @externalHistoryEntry.
  ///
  /// In en, this message translates to:
  /// **'{date}: {correct}/{total} ({percent}%)'**
  String externalHistoryEntry(String date, int correct, int total, int percent);

  /// No description provided for @externalHistoryChart.
  ///
  /// In en, this message translates to:
  /// **'Score trend over the last {count} rounds'**
  String externalHistoryChart(int count);

  /// No description provided for @externalUrlLabel.
  ///
  /// In en, this message translates to:
  /// **'Website (optional)'**
  String get externalUrlLabel;

  /// No description provided for @externalAppLabel.
  ///
  /// In en, this message translates to:
  /// **'App instructions (optional)'**
  String get externalAppLabel;

  /// No description provided for @externalAppHint.
  ///
  /// In en, this message translates to:
  /// **'What to practise in which app'**
  String get externalAppHint;

  /// No description provided for @externalAppPlatformsLabel.
  ///
  /// In en, this message translates to:
  /// **'App available on'**
  String get externalAppPlatformsLabel;

  /// No description provided for @externalItemCountLabel.
  ///
  /// In en, this message translates to:
  /// **'Items per round'**
  String get externalItemCountLabel;

  /// No description provided for @externalSectionHelp.
  ///
  /// In en, this message translates to:
  /// **'Practise this quiz on the website or in the app, then enter your score. The score sets when it comes back.'**
  String get externalSectionHelp;

  /// No description provided for @externalGradingInfo.
  ///
  /// In en, this message translates to:
  /// **'{easy}% or more is Easy, {good}% Good, {hard}% Hard, lower is Again.'**
  String externalGradingInfo(int easy, int good, int hard);

  /// No description provided for @externalNeedsSource.
  ///
  /// In en, this message translates to:
  /// **'Add a website or app instructions.'**
  String get externalNeedsSource;

  /// No description provided for @externalInvalidUrl.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid http or https address.'**
  String get externalInvalidUrl;

  /// No description provided for @externalNeedsPlatform.
  ///
  /// In en, this message translates to:
  /// **'Choose at least one platform for the app.'**
  String get externalNeedsPlatform;

  /// No description provided for @externalItemCountInvalid.
  ///
  /// In en, this message translates to:
  /// **'Items per round must be at least 1.'**
  String get externalItemCountInvalid;

  /// No description provided for @setAnswersLabel.
  ///
  /// In en, this message translates to:
  /// **'Correct answers'**
  String get setAnswersLabel;

  /// No description provided for @setAnswersHelp.
  ///
  /// In en, this message translates to:
  /// **'First entry is the correct answer; add comma-separated alternatives.'**
  String get setAnswersHelp;

  /// No description provided for @setAnswerN.
  ///
  /// In en, this message translates to:
  /// **'Answer {n}'**
  String setAnswerN(int n);

  /// No description provided for @setAddAnswer.
  ///
  /// In en, this message translates to:
  /// **'Add answer'**
  String get setAddAnswer;

  /// No description provided for @setAtLeastTwo.
  ///
  /// In en, this message translates to:
  /// **'At least 2 answers required'**
  String get setAtLeastTwo;

  /// No description provided for @setHint.
  ///
  /// In en, this message translates to:
  /// **'Type an answer…'**
  String get setHint;

  /// No description provided for @setAdd.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get setAdd;

  /// No description provided for @setMissed.
  ///
  /// In en, this message translates to:
  /// **'Missed'**
  String get setMissed;

  /// No description provided for @sortingItemsLabel.
  ///
  /// In en, this message translates to:
  /// **'Items (correct order, top → bottom)'**
  String get sortingItemsLabel;

  /// No description provided for @sortingItemsHelp.
  ///
  /// In en, this message translates to:
  /// **'First entry is the correct item; add comma-separated alternatives.'**
  String get sortingItemsHelp;

  /// No description provided for @sortingItemN.
  ///
  /// In en, this message translates to:
  /// **'Item {n}'**
  String sortingItemN(int n);

  /// No description provided for @sortingManualAddItems.
  ///
  /// In en, this message translates to:
  /// **'Let students add items manually'**
  String get sortingManualAddItems;

  /// No description provided for @sortingManualAddItemsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Hide the number of items; students add and order each item themselves'**
  String get sortingManualAddItemsSubtitle;

  /// No description provided for @sortingAtLeastTwo.
  ///
  /// In en, this message translates to:
  /// **'At least 2 items required'**
  String get sortingAtLeastTwo;

  /// No description provided for @sortingEntryHint.
  ///
  /// In en, this message translates to:
  /// **'Type an item…'**
  String get sortingEntryHint;

  /// No description provided for @addItem.
  ///
  /// In en, this message translates to:
  /// **'Add item'**
  String get addItem;

  /// No description provided for @showPreFilled.
  ///
  /// In en, this message translates to:
  /// **'Show items pre-filled'**
  String get showPreFilled;

  /// No description provided for @showPreFilledSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Students drag items into the correct order; disable to have them type each item'**
  String get showPreFilledSubtitle;

  /// No description provided for @sortingCorrectAnswer.
  ///
  /// In en, this message translates to:
  /// **'Correct: {answer}'**
  String sortingCorrectAnswer(String answer);

  /// No description provided for @sortingIncorrectHint.
  ///
  /// In en, this message translates to:
  /// **'This is the correct order, green is what you entered correctly'**
  String get sortingIncorrectHint;

  /// No description provided for @unsavedChangesQuestion.
  ///
  /// In en, this message translates to:
  /// **'Your question changes will be lost.'**
  String get unsavedChangesQuestion;

  /// No description provided for @discardChangesTitle.
  ///
  /// In en, this message translates to:
  /// **'Discard changes?'**
  String get discardChangesTitle;

  /// No description provided for @discardChangesDefault.
  ///
  /// In en, this message translates to:
  /// **'You have unsaved changes that will be lost.'**
  String get discardChangesDefault;

  /// No description provided for @keepEditing.
  ///
  /// In en, this message translates to:
  /// **'Keep editing'**
  String get keepEditing;

  /// No description provided for @discard.
  ///
  /// In en, this message translates to:
  /// **'Discard'**
  String get discard;

  /// No description provided for @navSync.
  ///
  /// In en, this message translates to:
  /// **'Sync'**
  String get navSync;

  /// No description provided for @navSyncSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Sync all content between two devices'**
  String get navSyncSubtitle;

  /// No description provided for @syncTitle.
  ///
  /// In en, this message translates to:
  /// **'Sync'**
  String get syncTitle;

  /// No description provided for @syncInfo.
  ///
  /// In en, this message translates to:
  /// **'Open this screen on both devices and make sure they are on the same Wi-Fi network.'**
  String get syncInfo;

  /// No description provided for @syncNearbyDevices.
  ///
  /// In en, this message translates to:
  /// **'Nearby devices'**
  String get syncNearbyDevices;

  /// No description provided for @syncDiscovering.
  ///
  /// In en, this message translates to:
  /// **'Searching for devices on your network…'**
  String get syncDiscovering;

  /// No description provided for @syncRefresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get syncRefresh;

  /// No description provided for @syncWaitingForIncoming.
  ///
  /// In en, this message translates to:
  /// **'Waiting for incoming sync'**
  String get syncWaitingForIncoming;

  /// No description provided for @syncWaitingSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Another device can initiate a sync with you'**
  String get syncWaitingSubtitle;

  /// No description provided for @syncRequestSent.
  ///
  /// In en, this message translates to:
  /// **'Waiting for the other device to accept…'**
  String get syncRequestSent;

  /// No description provided for @syncConfirmMessage.
  ///
  /// In en, this message translates to:
  /// **'Sync with {deviceName}?'**
  String syncConfirmMessage(String deviceName);

  /// No description provided for @syncAcceptTitle.
  ///
  /// In en, this message translates to:
  /// **'Incoming sync request'**
  String get syncAcceptTitle;

  /// No description provided for @syncAcceptMessage.
  ///
  /// In en, this message translates to:
  /// **'{deviceName} wants to sync with you.'**
  String syncAcceptMessage(String deviceName);

  /// No description provided for @syncAcceptHardSyncWarning.
  ///
  /// In en, this message translates to:
  /// **'{deviceName} wants to override this device. Content here that {deviceName} doesn\'t have will be permanently deleted, and your study progress, statistics and settings will be replaced by those on {deviceName}.'**
  String syncAcceptHardSyncWarning(String deviceName);

  /// No description provided for @syncAccept.
  ///
  /// In en, this message translates to:
  /// **'Accept'**
  String get syncAccept;

  /// No description provided for @syncReject.
  ///
  /// In en, this message translates to:
  /// **'Reject'**
  String get syncReject;

  /// No description provided for @syncInProgress.
  ///
  /// In en, this message translates to:
  /// **'Syncing…'**
  String get syncInProgress;

  /// No description provided for @syncComplete.
  ///
  /// In en, this message translates to:
  /// **'Sync complete'**
  String get syncComplete;

  /// No description provided for @syncAlreadyUpToDate.
  ///
  /// In en, this message translates to:
  /// **'Everything is already up to date.'**
  String get syncAlreadyUpToDate;

  /// No description provided for @syncFailed.
  ///
  /// In en, this message translates to:
  /// **'Sync failed'**
  String get syncFailed;

  /// No description provided for @syncSyncAgain.
  ///
  /// In en, this message translates to:
  /// **'Sync again'**
  String get syncSyncAgain;

  /// No description provided for @syncResultFolders.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 folder added} other{{count} folders added}}'**
  String syncResultFolders(int count);

  /// No description provided for @syncResultQuizzes.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 quiz added} other{{count} quizzes added}}'**
  String syncResultQuizzes(int count);

  /// No description provided for @syncResultQuestions.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 question added} other{{count} questions added}}'**
  String syncResultQuestions(int count);

  /// No description provided for @syncResultFoldersUpdated.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 folder updated} other{{count} folders updated}}'**
  String syncResultFoldersUpdated(int count);

  /// No description provided for @syncResultQuizzesUpdated.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 quiz updated} other{{count} quizzes updated}}'**
  String syncResultQuizzesUpdated(int count);

  /// No description provided for @syncResultQuestionsUpdated.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 question updated} other{{count} questions updated}}'**
  String syncResultQuestionsUpdated(int count);

  /// No description provided for @syncResultSrs.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 SRS entry updated} other{{count} SRS entries updated}}'**
  String syncResultSrs(int count);

  /// No description provided for @syncPermissionTitle.
  ///
  /// In en, this message translates to:
  /// **'Network permission required'**
  String get syncPermissionTitle;

  /// No description provided for @syncPermissionRationale.
  ///
  /// In en, this message translates to:
  /// **'To discover nearby devices on your network, Leerlus needs the Nearby Wi-Fi Devices permission.'**
  String get syncPermissionRationale;

  /// No description provided for @syncPermissionGrantButton.
  ///
  /// In en, this message translates to:
  /// **'Grant permission'**
  String get syncPermissionGrantButton;

  /// No description provided for @syncPermissionPermanentlyDenied.
  ///
  /// In en, this message translates to:
  /// **'Permission was permanently denied. Please enable it in app settings.'**
  String get syncPermissionPermanentlyDenied;

  /// No description provided for @syncOpenSettings.
  ///
  /// In en, this message translates to:
  /// **'Open settings'**
  String get syncOpenSettings;

  /// No description provided for @syncTroubleshootingTitle.
  ///
  /// In en, this message translates to:
  /// **'Experiencing problems?'**
  String get syncTroubleshootingTitle;

  /// No description provided for @syncFirewallHint.
  ///
  /// In en, this message translates to:
  /// **'Windows Firewall may be blocking network traffic. When prompted, allow Leerlus through the firewall, or go to Windows Security → Firewall & network protection → Allow an app through Firewall.'**
  String get syncFirewallHint;

  /// No description provided for @syncSetupFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not start sync'**
  String get syncSetupFailed;

  /// No description provided for @syncHardSyncLabel.
  ///
  /// In en, this message translates to:
  /// **'Override other device'**
  String get syncHardSyncLabel;

  /// No description provided for @syncHardSyncWarning.
  ///
  /// In en, this message translates to:
  /// **'Content on the other device that doesn\'t exist on this device will be permanently deleted.'**
  String get syncHardSyncWarning;

  /// No description provided for @syncOverrideTitle.
  ///
  /// In en, this message translates to:
  /// **'Override {deviceName}?'**
  String syncOverrideTitle(String deviceName);

  /// No description provided for @syncOverrideConfirm.
  ///
  /// In en, this message translates to:
  /// **'All content on {deviceName} that doesn\'t exist on this device will be permanently deleted. This cannot be undone.'**
  String syncOverrideConfirm(String deviceName);

  /// No description provided for @syncOverride.
  ///
  /// In en, this message translates to:
  /// **'Override'**
  String get syncOverride;

  /// No description provided for @syncHardSyncComplete.
  ///
  /// In en, this message translates to:
  /// **'Hard sync complete, {deviceName} has been overridden.'**
  String syncHardSyncComplete(String deviceName);

  /// No description provided for @syncResultFoldersDeleted.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 folder removed} other{{count} folders removed}}'**
  String syncResultFoldersDeleted(int count);

  /// No description provided for @syncResultQuizzesDeleted.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 quiz removed} other{{count} quizzes removed}}'**
  String syncResultQuizzesDeleted(int count);

  /// No description provided for @syncResultQuestionsDeleted.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 question removed} other{{count} questions removed}}'**
  String syncResultQuestionsDeleted(int count);

  /// No description provided for @syncResultFavoritesRemoved.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 favorite removed} other{{count} favorites removed}}'**
  String syncResultFavoritesRemoved(int count);

  /// No description provided for @syncResultImagesFailed.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 image failed to sync} other{{count} images failed to sync}}'**
  String syncResultImagesFailed(int count);

  /// No description provided for @settingsQuickReviewSize.
  ///
  /// In en, this message translates to:
  /// **'Quick review size'**
  String get settingsQuickReviewSize;

  /// No description provided for @settingsQuickReviewSizeDesc.
  ///
  /// In en, this message translates to:
  /// **'How many questions a quick session contains.'**
  String get settingsQuickReviewSizeDesc;

  /// No description provided for @settingsQuickReviewSizeUnlimited.
  ///
  /// In en, this message translates to:
  /// **'Unlimited'**
  String get settingsQuickReviewSizeUnlimited;

  /// No description provided for @settingsNewCardLimitToggle.
  ///
  /// In en, this message translates to:
  /// **'Limit new questions'**
  String get settingsNewCardLimitToggle;

  /// No description provided for @settingsNewCardLimitToggleDesc.
  ///
  /// In en, this message translates to:
  /// **'New questions wait in a queue'**
  String get settingsNewCardLimitToggleDesc;

  /// No description provided for @settingsNewCardLimit.
  ///
  /// In en, this message translates to:
  /// **'New questions per day'**
  String get settingsNewCardLimit;

  /// No description provided for @settingsNewCardLimitDesc.
  ///
  /// In en, this message translates to:
  /// **'Maximum new questions per day and unstudied at once.'**
  String get settingsNewCardLimitDesc;

  /// No description provided for @srsNewQueued.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 new question queued} other{{count} new questions queued}}'**
  String srsNewQueued(int count);

  /// No description provided for @srsReleaseBatch.
  ///
  /// In en, this message translates to:
  /// **'Release {count}'**
  String srsReleaseBatch(int count);

  /// No description provided for @srsQueuedTag.
  ///
  /// In en, this message translates to:
  /// **'{count} queued'**
  String srsQueuedTag(int count);

  /// No description provided for @settingsSessionProgress.
  ///
  /// In en, this message translates to:
  /// **'Session progress'**
  String get settingsSessionProgress;

  /// No description provided for @settingsSessionProgressSubtitle.
  ///
  /// In en, this message translates to:
  /// **'How progress through a session is shown'**
  String get settingsSessionProgressSubtitle;

  /// No description provided for @settingsSessionProgressBar.
  ///
  /// In en, this message translates to:
  /// **'Bar'**
  String get settingsSessionProgressBar;

  /// No description provided for @settingsSessionProgressNumber.
  ///
  /// In en, this message translates to:
  /// **'Number'**
  String get settingsSessionProgressNumber;

  /// No description provided for @settingsSessionProgressNone.
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get settingsSessionProgressNone;

  /// No description provided for @settingsDefaultQuizLanguage.
  ///
  /// In en, this message translates to:
  /// **'Default quiz language'**
  String get settingsDefaultQuizLanguage;

  /// No description provided for @settingsDefaultQuizLanguageNone.
  ///
  /// In en, this message translates to:
  /// **'None (don\'t set)'**
  String get settingsDefaultQuizLanguageNone;

  /// No description provided for @syncThisDevice.
  ///
  /// In en, this message translates to:
  /// **'This device'**
  String get syncThisDevice;

  /// No description provided for @syncDiscoverableAs.
  ///
  /// In en, this message translates to:
  /// **'Discoverable as: {name}'**
  String syncDiscoverableAs(String name);

  /// No description provided for @occlusionSectionTitle.
  ///
  /// In en, this message translates to:
  /// **'Image Occlusion'**
  String get occlusionSectionTitle;

  /// No description provided for @occlusionFirstVariantOnly.
  ///
  /// In en, this message translates to:
  /// **'Occlusion only applies to the first image of a side. When one of its other images is picked, it shows without occlusion.'**
  String get occlusionFirstVariantOnly;

  /// No description provided for @defineOcclusionAreas.
  ///
  /// In en, this message translates to:
  /// **'Define Occlusion Areas'**
  String get defineOcclusionAreas;

  /// No description provided for @editOcclusionAreas.
  ///
  /// In en, this message translates to:
  /// **'Edit Occlusion Areas'**
  String get editOcclusionAreas;

  /// No description provided for @occlusionSummary.
  ///
  /// In en, this message translates to:
  /// **'{hidden} hidden, {highlight} highlighted ✓'**
  String occlusionSummary(int hidden, int highlight);

  /// No description provided for @occlusionHideMode.
  ///
  /// In en, this message translates to:
  /// **'Hide'**
  String get occlusionHideMode;

  /// No description provided for @occlusionHighlightMode.
  ///
  /// In en, this message translates to:
  /// **'Highlight'**
  String get occlusionHighlightMode;

  /// No description provided for @occlusionClear.
  ///
  /// In en, this message translates to:
  /// **'Clear occlusion'**
  String get occlusionClear;

  /// No description provided for @occlusionClearAll.
  ///
  /// In en, this message translates to:
  /// **'Clear all'**
  String get occlusionClearAll;

  /// No description provided for @occlusionImagesCount.
  ///
  /// In en, this message translates to:
  /// **'{setCount}/{totalCount} images have occlusion'**
  String occlusionImagesCount(int setCount, int totalCount);

  /// No description provided for @occlusionTypeChangeTitle.
  ///
  /// In en, this message translates to:
  /// **'Occlusion data will be lost'**
  String get occlusionTypeChangeTitle;

  /// No description provided for @occlusionTypeChangeContent.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 image has occlusion areas that} other{{count} images have occlusion areas that}} will be removed when switching question type.'**
  String occlusionTypeChangeContent(int count);

  /// No description provided for @occlusionTypeChangeContinue.
  ///
  /// In en, this message translates to:
  /// **'Switch anyway'**
  String get occlusionTypeChangeContinue;

  /// No description provided for @contentLibraryTitle.
  ///
  /// In en, this message translates to:
  /// **'Content Library'**
  String get contentLibraryTitle;

  /// No description provided for @contentLibrarySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Manage images, audio and video on this device'**
  String get contentLibrarySubtitle;

  /// No description provided for @contentLibraryEmpty.
  ///
  /// In en, this message translates to:
  /// **'No content found'**
  String get contentLibraryEmpty;

  /// No description provided for @contentNotUsed.
  ///
  /// In en, this message translates to:
  /// **'Not used'**
  String get contentNotUsed;

  /// No description provided for @contentDeleteUnused.
  ///
  /// In en, this message translates to:
  /// **'Delete unused'**
  String get contentDeleteUnused;

  /// No description provided for @contentDeleteUnusedConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete {count} unused file(s)? This cannot be undone.'**
  String contentDeleteUnusedConfirm(int count);

  /// No description provided for @contentDeleteUnusedSuccess.
  ///
  /// In en, this message translates to:
  /// **'Deleted {count} file(s)'**
  String contentDeleteUnusedSuccess(int count);

  /// No description provided for @contentUpload.
  ///
  /// In en, this message translates to:
  /// **'Add file'**
  String get contentUpload;

  /// No description provided for @contentUploadSuccess.
  ///
  /// In en, this message translates to:
  /// **'Added to library'**
  String get contentUploadSuccess;

  /// No description provided for @contentUsedByTitle.
  ///
  /// In en, this message translates to:
  /// **'Content usage'**
  String get contentUsedByTitle;

  /// No description provided for @contentSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search files…'**
  String get contentSearchHint;

  /// No description provided for @contentFilterImages.
  ///
  /// In en, this message translates to:
  /// **'Images'**
  String get contentFilterImages;

  /// No description provided for @contentFilterAudio.
  ///
  /// In en, this message translates to:
  /// **'Audio'**
  String get contentFilterAudio;

  /// No description provided for @contentFilterVideo.
  ///
  /// In en, this message translates to:
  /// **'Video'**
  String get contentFilterVideo;

  /// No description provided for @deleteOrphanImages.
  ///
  /// In en, this message translates to:
  /// **'Also delete {count} unused image(s)'**
  String deleteOrphanImages(int count);

  /// No description provided for @saveOrphanImagesTitle.
  ///
  /// In en, this message translates to:
  /// **'Remove unused images?'**
  String get saveOrphanImagesTitle;

  /// No description provided for @saveOrphanImagesContent.
  ///
  /// In en, this message translates to:
  /// **'Saving removed images that are no longer referenced anywhere.'**
  String get saveOrphanImagesContent;

  /// No description provided for @statsTitle.
  ///
  /// In en, this message translates to:
  /// **'Statistics'**
  String get statsTitle;

  /// No description provided for @statsToday.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get statsToday;

  /// No description provided for @statsAllTime.
  ///
  /// In en, this message translates to:
  /// **'All Time'**
  String get statsAllTime;

  /// No description provided for @statsTotalAnswered.
  ///
  /// In en, this message translates to:
  /// **'Questions answered'**
  String get statsTotalAnswered;

  /// No description provided for @statsTotalSessions.
  ///
  /// In en, this message translates to:
  /// **'Sessions completed'**
  String get statsTotalSessions;

  /// No description provided for @statsAccuracy.
  ///
  /// In en, this message translates to:
  /// **'Accuracy'**
  String get statsAccuracy;

  /// No description provided for @statsBestDay.
  ///
  /// In en, this message translates to:
  /// **'Best day'**
  String get statsBestDay;

  /// No description provided for @statsActivity.
  ///
  /// In en, this message translates to:
  /// **'Activity'**
  String get statsActivity;

  /// No description provided for @statsLibrary.
  ///
  /// In en, this message translates to:
  /// **'Library'**
  String get statsLibrary;

  /// No description provided for @statsEnrolledQuestions.
  ///
  /// In en, this message translates to:
  /// **'Questions in SRS'**
  String get statsEnrolledQuestions;

  /// No description provided for @statsTotalQuestions.
  ///
  /// In en, this message translates to:
  /// **'Total questions'**
  String get statsTotalQuestions;

  /// No description provided for @statsRange7Days.
  ///
  /// In en, this message translates to:
  /// **'7 days'**
  String get statsRange7Days;

  /// No description provided for @statsRange3Months.
  ///
  /// In en, this message translates to:
  /// **'3 months'**
  String get statsRange3Months;

  /// No description provided for @statsRange1Year.
  ///
  /// In en, this message translates to:
  /// **'1 year'**
  String get statsRange1Year;

  /// No description provided for @statsRangeAllTime.
  ///
  /// In en, this message translates to:
  /// **'All time'**
  String get statsRangeAllTime;

  /// No description provided for @statsAnswerTypes.
  ///
  /// In en, this message translates to:
  /// **'By Answer Type'**
  String get statsAnswerTypes;

  /// No description provided for @statsSrs.
  ///
  /// In en, this message translates to:
  /// **'SRS Quality'**
  String get statsSrs;

  /// No description provided for @statsFunFacts.
  ///
  /// In en, this message translates to:
  /// **'Fun Facts'**
  String get statsFunFacts;

  /// No description provided for @statsMostActiveDay.
  ///
  /// In en, this message translates to:
  /// **'Most active day'**
  String get statsMostActiveDay;

  /// No description provided for @statsUniqueQuestions.
  ///
  /// In en, this message translates to:
  /// **'Unique questions practiced'**
  String get statsUniqueQuestions;

  /// No description provided for @statsPerfectSessions.
  ///
  /// In en, this message translates to:
  /// **'Perfect sessions'**
  String get statsPerfectSessions;

  /// No description provided for @statsNoData.
  ///
  /// In en, this message translates to:
  /// **'No activity recorded yet. Start a quiz to see your stats!'**
  String get statsNoData;

  /// No description provided for @syncResultSettingsUpdated.
  ///
  /// In en, this message translates to:
  /// **'Settings synced'**
  String get syncResultSettingsUpdated;

  /// No description provided for @syncResultStatisticsUpdated.
  ///
  /// In en, this message translates to:
  /// **'Statistics synced'**
  String get syncResultStatisticsUpdated;

  /// No description provided for @attachmentsTooltip.
  ///
  /// In en, this message translates to:
  /// **'Attach media'**
  String get attachmentsTooltip;

  /// No description provided for @attachmentsAddImage.
  ///
  /// In en, this message translates to:
  /// **'Add image'**
  String get attachmentsAddImage;

  /// No description provided for @attachmentsAddAudio.
  ///
  /// In en, this message translates to:
  /// **'Add audio clip'**
  String get attachmentsAddAudio;

  /// No description provided for @attachmentsAddVideo.
  ///
  /// In en, this message translates to:
  /// **'Add video'**
  String get attachmentsAddVideo;

  /// No description provided for @attachmentsReplaceImage.
  ///
  /// In en, this message translates to:
  /// **'Replace with image'**
  String get attachmentsReplaceImage;

  /// No description provided for @attachmentsReplaceAudio.
  ///
  /// In en, this message translates to:
  /// **'Replace with audio clip'**
  String get attachmentsReplaceAudio;

  /// No description provided for @attachmentsReplaceVideo.
  ///
  /// In en, this message translates to:
  /// **'Replace with video'**
  String get attachmentsReplaceVideo;

  /// No description provided for @attachmentsNewImage.
  ///
  /// In en, this message translates to:
  /// **'New image…'**
  String get attachmentsNewImage;

  /// No description provided for @attachmentsExistingImage.
  ///
  /// In en, this message translates to:
  /// **'Existing image…'**
  String get attachmentsExistingImage;

  /// No description provided for @attachmentsNewAudio.
  ///
  /// In en, this message translates to:
  /// **'New audio clip…'**
  String get attachmentsNewAudio;

  /// No description provided for @attachmentsExistingAudio.
  ///
  /// In en, this message translates to:
  /// **'Existing audio clip…'**
  String get attachmentsExistingAudio;

  /// No description provided for @attachmentsNewVideo.
  ///
  /// In en, this message translates to:
  /// **'New video…'**
  String get attachmentsNewVideo;

  /// No description provided for @attachmentsExistingVideo.
  ///
  /// In en, this message translates to:
  /// **'Existing video…'**
  String get attachmentsExistingVideo;

  /// No description provided for @attachmentsManage.
  ///
  /// In en, this message translates to:
  /// **'Manage attachments ({count})'**
  String attachmentsManage(int count);

  /// No description provided for @attachmentsView.
  ///
  /// In en, this message translates to:
  /// **'View'**
  String get attachmentsView;

  /// No description provided for @attachmentsRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get attachmentsRemove;

  /// No description provided for @attachmentsRemoveTooltip.
  ///
  /// In en, this message translates to:
  /// **'Remove attachment'**
  String get attachmentsRemoveTooltip;

  /// No description provided for @attachmentsRandomizedHint.
  ///
  /// In en, this message translates to:
  /// **'One attachment is picked at random each time this question appears. Add several of the same subject so students learn the concept, not one specific picture or clip.'**
  String get attachmentsRandomizedHint;

  /// No description provided for @attachmentsLargeFileTitle.
  ///
  /// In en, this message translates to:
  /// **'Large file'**
  String get attachmentsLargeFileTitle;

  /// No description provided for @attachmentsLargeFileContent.
  ///
  /// In en, this message translates to:
  /// **'\"{name}\" is {size} MB. Large attachments slow down syncing and make .lus exports much bigger. Attach it anyway?'**
  String attachmentsLargeFileContent(String name, String size);

  /// No description provided for @attachmentsAttachAnyway.
  ///
  /// In en, this message translates to:
  /// **'Attach anyway'**
  String get attachmentsAttachAnyway;

  /// No description provided for @mediaPlay.
  ///
  /// In en, this message translates to:
  /// **'Play'**
  String get mediaPlay;

  /// No description provided for @mediaPause.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get mediaPause;

  /// No description provided for @mediaReplay.
  ///
  /// In en, this message translates to:
  /// **'Replay'**
  String get mediaReplay;

  /// No description provided for @close.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get close;

  /// No description provided for @flashcardFront.
  ///
  /// In en, this message translates to:
  /// **'Front'**
  String get flashcardFront;

  /// No description provided for @flashcardBack.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get flashcardBack;

  /// No description provided for @flashcardCorrect.
  ///
  /// In en, this message translates to:
  /// **'Correct'**
  String get flashcardCorrect;

  /// No description provided for @flashcardIncorrect.
  ///
  /// In en, this message translates to:
  /// **'Incorrect'**
  String get flashcardIncorrect;

  /// No description provided for @flashcardFlip.
  ///
  /// In en, this message translates to:
  /// **'Flip card'**
  String get flashcardFlip;

  /// No description provided for @imageClickNoImage.
  ///
  /// In en, this message translates to:
  /// **'No image set for this question.'**
  String get imageClickNoImage;

  /// No description provided for @imagePickerNew.
  ///
  /// In en, this message translates to:
  /// **'New image'**
  String get imagePickerNew;

  /// No description provided for @imagePickerExisting.
  ///
  /// In en, this message translates to:
  /// **'Existing image'**
  String get imagePickerExisting;

  /// No description provided for @typedAnswerLabel.
  ///
  /// In en, this message translates to:
  /// **'Your Answer'**
  String get typedAnswerLabel;

  /// No description provided for @typedCorrectAnswer.
  ///
  /// In en, this message translates to:
  /// **'Correct answer: {answers}'**
  String typedCorrectAnswer(String answers);

  /// No description provided for @quizQuestionCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 question} other{{count} questions}}'**
  String quizQuestionCount(int count);

  /// No description provided for @folderSubfolderCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 folder} other{{count} folders}}'**
  String folderSubfolderCount(int count);

  /// No description provided for @folderQuizCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 quiz} other{{count} quizzes}}'**
  String folderQuizCount(int count);

  /// No description provided for @folderEmpty.
  ///
  /// In en, this message translates to:
  /// **'Empty'**
  String get folderEmpty;

  /// No description provided for @mediaBrowserTitle.
  ///
  /// In en, this message translates to:
  /// **'{kind, select, audio{Choose existing audio clip} video{Choose existing video} other{Choose existing image}}'**
  String mediaBrowserTitle(String kind);

  /// No description provided for @mediaBrowserSearchHint.
  ///
  /// In en, this message translates to:
  /// **'{kind, select, audio{Search audio clips...} video{Search videos...} other{Search images...}}'**
  String mediaBrowserSearchHint(String kind);

  /// No description provided for @mediaBrowserEmpty.
  ///
  /// In en, this message translates to:
  /// **'{kind, select, audio{No audio clips found} video{No videos found} other{No images found}}'**
  String mediaBrowserEmpty(String kind);

  /// No description provided for @mediaBrowserNoResults.
  ///
  /// In en, this message translates to:
  /// **'No results for \"{query}\"'**
  String mediaBrowserNoResults(String query);

  /// No description provided for @selectorTapFirstCorner.
  ///
  /// In en, this message translates to:
  /// **'Tap to place the first corner'**
  String get selectorTapFirstCorner;

  /// No description provided for @selectorTapOppositeCorner.
  ///
  /// In en, this message translates to:
  /// **'Tap to place the opposite corner'**
  String get selectorTapOppositeCorner;

  /// No description provided for @selectorKeepAddingPoints.
  ///
  /// In en, this message translates to:
  /// **'Keep tapping to add points ({count}/3 minimum to close)'**
  String selectorKeepAddingPoints(int count);

  /// No description provided for @selectorClosePolygon.
  ///
  /// In en, this message translates to:
  /// **'Tap near ● to close the polygon, or keep adding points'**
  String get selectorClosePolygon;

  /// No description provided for @selectorPolygon.
  ///
  /// In en, this message translates to:
  /// **'Polygon'**
  String get selectorPolygon;

  /// No description provided for @selectorRectangle.
  ///
  /// In en, this message translates to:
  /// **'Rectangle'**
  String get selectorRectangle;

  /// No description provided for @selectorComplete.
  ///
  /// In en, this message translates to:
  /// **'Complete'**
  String get selectorComplete;

  /// No description provided for @areaSelectorTitle.
  ///
  /// In en, this message translates to:
  /// **'Select Click Areas'**
  String get areaSelectorTitle;

  /// No description provided for @areaSelectorStartPolygon.
  ///
  /// In en, this message translates to:
  /// **'Tap anywhere to start drawing a polygon'**
  String get areaSelectorStartPolygon;

  /// No description provided for @areaSelectorShapeSelected.
  ///
  /// In en, this message translates to:
  /// **'Shape selected. Tap Delete to remove, or tap outside to deselect'**
  String get areaSelectorShapeSelected;

  /// No description provided for @areaSelectorSelectOrStart.
  ///
  /// In en, this message translates to:
  /// **'Tap a shape to select it, or tap an empty area to start a new polygon'**
  String get areaSelectorSelectOrStart;

  /// No description provided for @areaSelectorDiscardMessage.
  ///
  /// In en, this message translates to:
  /// **'Your area selection changes will be lost.'**
  String get areaSelectorDiscardMessage;

  /// No description provided for @occlusionTitle.
  ///
  /// In en, this message translates to:
  /// **'Occlusion Areas'**
  String get occlusionTitle;

  /// No description provided for @occlusionStartHidden.
  ///
  /// In en, this message translates to:
  /// **'Tap anywhere to start drawing a hidden area'**
  String get occlusionStartHidden;

  /// No description provided for @occlusionShapeSelected.
  ///
  /// In en, this message translates to:
  /// **'Shape selected. Tap Delete to remove'**
  String get occlusionShapeSelected;

  /// No description provided for @occlusionSelectOrDraw.
  ///
  /// In en, this message translates to:
  /// **'Tap a shape to select it, or tap an empty area to draw a new one'**
  String get occlusionSelectOrDraw;

  /// No description provided for @occlusionHighlightFirstCorner.
  ///
  /// In en, this message translates to:
  /// **'Tap to place the first corner of a highlight shape'**
  String get occlusionHighlightFirstCorner;

  /// No description provided for @occlusionClearDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Clear all occlusions?'**
  String get occlusionClearDialogTitle;

  /// No description provided for @occlusionClearDialogBodyNamed.
  ///
  /// In en, this message translates to:
  /// **'All hidden areas and highlights on \"{label}\" will be removed. Other images are not affected.'**
  String occlusionClearDialogBodyNamed(String label);

  /// No description provided for @occlusionClearDialogBody.
  ///
  /// In en, this message translates to:
  /// **'All hidden areas and highlights on this image will be removed.'**
  String get occlusionClearDialogBody;

  /// No description provided for @occlusionClearConfirm.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get occlusionClearConfirm;

  /// No description provided for @occlusionClearTooltip.
  ///
  /// In en, this message translates to:
  /// **'Clear all occlusions on this image'**
  String get occlusionClearTooltip;

  /// No description provided for @occlusionDiscardMessage.
  ///
  /// In en, this message translates to:
  /// **'Your occlusion area changes will be lost.'**
  String get occlusionDiscardMessage;

  /// No description provided for @occlusionShapeRect.
  ///
  /// In en, this message translates to:
  /// **'Rect'**
  String get occlusionShapeRect;

  /// No description provided for @occlusionShapeCircle.
  ///
  /// In en, this message translates to:
  /// **'Circle'**
  String get occlusionShapeCircle;

  /// No description provided for @occlusionImageLabel.
  ///
  /// In en, this message translates to:
  /// **'Image'**
  String get occlusionImageLabel;

  /// No description provided for @occlusionImageLabelNumbered.
  ///
  /// In en, this message translates to:
  /// **'Image {number}'**
  String occlusionImageLabelNumbered(int number);

  /// No description provided for @streakReminderBody.
  ///
  /// In en, this message translates to:
  /// **'Don\'t forget to study. Keep your streak alive!'**
  String get streakReminderBody;

  /// No description provided for @notificationChannelName.
  ///
  /// In en, this message translates to:
  /// **'Daily Reminder'**
  String get notificationChannelName;

  /// No description provided for @notificationChannelDescription.
  ///
  /// In en, this message translates to:
  /// **'Daily reminder to keep your study streak'**
  String get notificationChannelDescription;

  /// No description provided for @exportShareSubject.
  ///
  /// In en, this message translates to:
  /// **'Leerlus export'**
  String get exportShareSubject;

  /// No description provided for @exportFolderShareSubject.
  ///
  /// In en, this message translates to:
  /// **'Leerlus folder export'**
  String get exportFolderShareSubject;

  /// No description provided for @exportQuizShareSubject.
  ///
  /// In en, this message translates to:
  /// **'Leerlus quiz export'**
  String get exportQuizShareSubject;

  /// No description provided for @syncProgressConnecting.
  ///
  /// In en, this message translates to:
  /// **'Connecting to {deviceName}…'**
  String syncProgressConnecting(String deviceName);

  /// No description provided for @syncProgressReadingInventory.
  ///
  /// In en, this message translates to:
  /// **'Reading remote inventory…'**
  String get syncProgressReadingInventory;

  /// No description provided for @syncProgressSending.
  ///
  /// In en, this message translates to:
  /// **'Sending local content…'**
  String get syncProgressSending;

  /// No description provided for @syncProgressRemoving.
  ///
  /// In en, this message translates to:
  /// **'Removing content from {deviceName}…'**
  String syncProgressRemoving(String deviceName);

  /// No description provided for @syncProgressFetching.
  ///
  /// In en, this message translates to:
  /// **'Fetching remote content…'**
  String get syncProgressFetching;

  /// No description provided for @syncProgressDownloadingImages.
  ///
  /// In en, this message translates to:
  /// **'Downloading images…'**
  String get syncProgressDownloadingImages;

  /// No description provided for @syncProgressImporting.
  ///
  /// In en, this message translates to:
  /// **'Importing content…'**
  String get syncProgressImporting;

  /// No description provided for @syncProgressComplete.
  ///
  /// In en, this message translates to:
  /// **'Sync complete!'**
  String get syncProgressComplete;

  /// No description provided for @syncErrorRejected.
  ///
  /// In en, this message translates to:
  /// **'Sync rejected'**
  String get syncErrorRejected;

  /// No description provided for @syncErrorBusy.
  ///
  /// In en, this message translates to:
  /// **'The other device is busy with another sync. Try again in a moment.'**
  String get syncErrorBusy;

  /// No description provided for @syncErrorReadInventory.
  ///
  /// In en, this message translates to:
  /// **'Failed to read remote inventory ({statusCode})'**
  String syncErrorReadInventory(int statusCode);

  /// No description provided for @syncErrorRemoteImport.
  ///
  /// In en, this message translates to:
  /// **'Remote failed to import content ({statusCode})'**
  String syncErrorRemoteImport(int statusCode);

  /// No description provided for @syncErrorHardDelete.
  ///
  /// In en, this message translates to:
  /// **'Hard delete failed ({statusCode})'**
  String syncErrorHardDelete(int statusCode);

  /// No description provided for @syncErrorFetch.
  ///
  /// In en, this message translates to:
  /// **'Failed to fetch remote content ({statusCode})'**
  String syncErrorFetch(int statusCode);

  /// No description provided for @syncErrorTimeout.
  ///
  /// In en, this message translates to:
  /// **'Connection timed out. Make sure both devices are on the same network and try again.'**
  String get syncErrorTimeout;

  /// No description provided for @srsAlgoChoice.
  ///
  /// In en, this message translates to:
  /// **'Scheduling algorithm'**
  String get srsAlgoChoice;

  /// No description provided for @srsAlgoSm2.
  ///
  /// In en, this message translates to:
  /// **'SM-2'**
  String get srsAlgoSm2;

  /// No description provided for @srsAlgoFsrs.
  ///
  /// In en, this message translates to:
  /// **'FSRS'**
  String get srsAlgoFsrs;

  /// No description provided for @srsAlgoInfoTooltip.
  ///
  /// In en, this message translates to:
  /// **'About the algorithms'**
  String get srsAlgoInfoTooltip;

  /// No description provided for @srsAlgoInfoTitle.
  ///
  /// In en, this message translates to:
  /// **'SM-2 or FSRS?'**
  String get srsAlgoInfoTitle;

  /// No description provided for @srsAlgoInfoFsrs.
  ///
  /// In en, this message translates to:
  /// **'A modern algorithm that models how well you know each question (its stability and difficulty) and schedules the next review for when you are about to forget it. In large benchmarks it needs noticeably fewer reviews than SM-2 for the same recall, and it copes well with reviews done late or early. You steer it with one meaningful knob, the desired retention.\n\nDownsides: the intervals are harder to predict by hand, and tuning it to your own memory needs a long review history plus the optimizer script.'**
  String get srsAlgoInfoFsrs;

  /// No description provided for @srsAlgoInfoSm2.
  ///
  /// In en, this message translates to:
  /// **'The classic algorithm from 1987, the basis of older Anki versions. Every question has an ease factor that grows or shrinks with your answers, and every rule is a slider you can understand.\n\nDownsides: it learns little about each question, a few wrong answers can leave a question stuck on short intervals, and it generally asks for more reviews to reach the same recall.'**
  String get srsAlgoInfoSm2;

  /// No description provided for @srsAlgoInfoVerdict.
  ///
  /// In en, this message translates to:
  /// **'For most people FSRS is the better choice. SM-2 remains for anyone who prefers simple, predictable intervals. Switching to FSRS makes a backup first and keeps your current due dates.'**
  String get srsAlgoInfoVerdict;

  /// No description provided for @fsrsMaxIntervalNoLimit.
  ///
  /// In en, this message translates to:
  /// **'No limit'**
  String get fsrsMaxIntervalNoLimit;

  /// No description provided for @fsrsMaxIntervalDesc.
  ///
  /// In en, this message translates to:
  /// **'Longest interval a card can be scheduled. FSRS works best without a limit: a cap brings questions you know well back sooner than needed.'**
  String get fsrsMaxIntervalDesc;

  /// No description provided for @fsrsSwitchTitle.
  ///
  /// In en, this message translates to:
  /// **'Switch to FSRS?'**
  String get fsrsSwitchTitle;

  /// No description provided for @fsrsSwitchBody.
  ///
  /// In en, this message translates to:
  /// **'Your progress carries over: every question keeps its due date, and FSRS takes over at its next review. A backup of your SRS data is made first, and you can switch back to SM-2 at any time.'**
  String get fsrsSwitchBody;

  /// No description provided for @fsrsSwitchConfirm.
  ///
  /// In en, this message translates to:
  /// **'Switch'**
  String get fsrsSwitchConfirm;

  /// No description provided for @fsrsRetention.
  ///
  /// In en, this message translates to:
  /// **'Desired retention'**
  String get fsrsRetention;

  /// No description provided for @fsrsRetentionDesc.
  ///
  /// In en, this message translates to:
  /// **'How likely you should be to still know a question when it comes due. Higher means more reviews.'**
  String get fsrsRetentionDesc;

  /// No description provided for @fsrsLearningSteps.
  ///
  /// In en, this message translates to:
  /// **'Learning steps (minutes)'**
  String get fsrsLearningSteps;

  /// No description provided for @fsrsLearningStepsDesc.
  ///
  /// In en, this message translates to:
  /// **'Short repeats for a new question before it moves on to days, for example \"1, 10\".'**
  String get fsrsLearningStepsDesc;

  /// No description provided for @fsrsRelearningSteps.
  ///
  /// In en, this message translates to:
  /// **'Relearning steps (minutes)'**
  String get fsrsRelearningSteps;

  /// No description provided for @fsrsRelearningStepsDesc.
  ///
  /// In en, this message translates to:
  /// **'Short repeats after you forgot a question.'**
  String get fsrsRelearningStepsDesc;

  /// No description provided for @fsrsStepsInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter whole minutes separated by commas'**
  String get fsrsStepsInvalid;

  /// No description provided for @fsrsParameters.
  ///
  /// In en, this message translates to:
  /// **'Model parameters'**
  String get fsrsParameters;

  /// No description provided for @fsrsParametersDesc.
  ///
  /// In en, this message translates to:
  /// **'Paste the 21 numbers from the optimizer to tune FSRS to your own review history. Leave empty for the defaults.'**
  String get fsrsParametersDesc;

  /// No description provided for @fsrsParametersDefault.
  ///
  /// In en, this message translates to:
  /// **'Default'**
  String get fsrsParametersDefault;

  /// No description provided for @fsrsParametersCustom.
  ///
  /// In en, this message translates to:
  /// **'Custom'**
  String get fsrsParametersCustom;

  /// No description provided for @fsrsParametersInvalid.
  ///
  /// In en, this message translates to:
  /// **'Expected 21 numbers within the allowed range'**
  String get fsrsParametersInvalid;

  /// No description provided for @srsDataSectionTitle.
  ///
  /// In en, this message translates to:
  /// **'Backups and review history'**
  String get srsDataSectionTitle;

  /// No description provided for @srsDataSectionSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Back up your library and progress, or export your answers'**
  String get srsDataSectionSubtitle;

  /// No description provided for @srsBackupNow.
  ///
  /// In en, this message translates to:
  /// **'Create backup now'**
  String get srsBackupNow;

  /// No description provided for @srsBackupCreated.
  ///
  /// In en, this message translates to:
  /// **'Backup created'**
  String get srsBackupCreated;

  /// No description provided for @srsBackupFailed.
  ///
  /// In en, this message translates to:
  /// **'Backup failed: {error}'**
  String srsBackupFailed(Object error);

  /// No description provided for @srsBackupsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No backups yet'**
  String get srsBackupsEmpty;

  /// No description provided for @srsBackupReasonManual.
  ///
  /// In en, this message translates to:
  /// **'Manual backup'**
  String get srsBackupReasonManual;

  /// No description provided for @srsBackupReasonPreFsrs.
  ///
  /// In en, this message translates to:
  /// **'Before switching to FSRS'**
  String get srsBackupReasonPreFsrs;

  /// No description provided for @srsBackupReasonPreRestore.
  ///
  /// In en, this message translates to:
  /// **'Before a restore'**
  String get srsBackupReasonPreRestore;

  /// No description provided for @srsBackupRestore.
  ///
  /// In en, this message translates to:
  /// **'Restore'**
  String get srsBackupRestore;

  /// No description provided for @srsBackupRestoreTitle.
  ///
  /// In en, this message translates to:
  /// **'Restore this backup?'**
  String get srsBackupRestoreTitle;

  /// No description provided for @srsBackupRestoreBody.
  ///
  /// In en, this message translates to:
  /// **'This replaces your folders, quizzes, questions, study progress, statistics and settings on this device with the backup. A backup of the current state is made first, so you can go back. Leerlus closes to finish the restore. Your other devices will sync their newer changes back; to make the restored state win, run a hard sync from this device.'**
  String get srsBackupRestoreBody;

  /// No description provided for @srsBackupDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete this backup?'**
  String get srsBackupDeleteTitle;

  /// No description provided for @backupSrsOnly.
  ///
  /// In en, this message translates to:
  /// **'SRS data only'**
  String get backupSrsOnly;

  /// No description provided for @backupContentsNote.
  ///
  /// In en, this message translates to:
  /// **'A backup holds your folders, quizzes, questions, study progress, review history, statistics and settings. Images and other media are not included. The {count} most recent backups are kept.'**
  String backupContentsNote(int count);

  /// No description provided for @backupDetails.
  ///
  /// In en, this message translates to:
  /// **'{reason} · {count} cards · {algorithm}'**
  String backupDetails(String reason, int count, String algorithm);

  /// No description provided for @backupRestartTitle.
  ///
  /// In en, this message translates to:
  /// **'Restart to finish'**
  String get backupRestartTitle;

  /// No description provided for @backupRestartBody.
  ///
  /// In en, this message translates to:
  /// **'Leerlus will now close. Open it again to finish restoring the backup.'**
  String get backupRestartBody;

  /// No description provided for @backupRestartClose.
  ///
  /// In en, this message translates to:
  /// **'Close Leerlus'**
  String get backupRestartClose;

  /// No description provided for @reviewHistoryExport.
  ///
  /// In en, this message translates to:
  /// **'Export review history (CSV)'**
  String get reviewHistoryExport;

  /// No description provided for @reviewHistoryCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No answers recorded yet} =1{1 answer recorded} other{{count} answers recorded}}'**
  String reviewHistoryCount(int count);

  /// No description provided for @reviewHistoryShareSubject.
  ///
  /// In en, this message translates to:
  /// **'Leerlus review history'**
  String get reviewHistoryShareSubject;

  /// No description provided for @statsMemory.
  ///
  /// In en, this message translates to:
  /// **'Memory'**
  String get statsMemory;

  /// No description provided for @statsTrueRetention.
  ///
  /// In en, this message translates to:
  /// **'Recall on reviews (30 days)'**
  String get statsTrueRetention;

  /// No description provided for @statsAvgRetrievability.
  ///
  /// In en, this message translates to:
  /// **'Average recall chance now'**
  String get statsAvgRetrievability;

  /// No description provided for @statsDueNextWeek.
  ///
  /// In en, this message translates to:
  /// **'Due in the next 7 days'**
  String get statsDueNextWeek;

  /// No description provided for @statsDesiredRetention.
  ///
  /// In en, this message translates to:
  /// **'Desired retention: {percent}'**
  String statsDesiredRetention(String percent);

  /// No description provided for @settingsTypoTolerance.
  ///
  /// In en, this message translates to:
  /// **'Typo tolerance'**
  String get settingsTypoTolerance;

  /// No description provided for @settingsTypoToleranceOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get settingsTypoToleranceOff;

  /// No description provided for @settingsTypoToleranceValue.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 character} other{{count} characters}}'**
  String settingsTypoToleranceValue(int count);

  /// No description provided for @settingsTypoToleranceDesc.
  ///
  /// In en, this message translates to:
  /// **'How many characters a typed answer may be off. You are shown the typo and decide whether it counts as correct.'**
  String get settingsTypoToleranceDesc;

  /// No description provided for @typoDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Typo?'**
  String get typoDialogTitle;

  /// No description provided for @typoDialogBody.
  ///
  /// In en, this message translates to:
  /// **'Your answer is right apart from a typo.'**
  String get typoDialogBody;

  /// No description provided for @typoYouTyped.
  ///
  /// In en, this message translates to:
  /// **'You typed'**
  String get typoYouTyped;

  /// No description provided for @typoCorrection.
  ///
  /// In en, this message translates to:
  /// **'Correct'**
  String get typoCorrection;

  /// No description provided for @typoMarkCorrect.
  ///
  /// In en, this message translates to:
  /// **'Mark correct'**
  String get typoMarkCorrect;

  /// No description provided for @typoMarkIncorrect.
  ///
  /// In en, this message translates to:
  /// **'Mark incorrect'**
  String get typoMarkIncorrect;

  /// No description provided for @quizAllowTypos.
  ///
  /// In en, this message translates to:
  /// **'Allow typos'**
  String get quizAllowTypos;

  /// No description provided for @quizAllowTyposDesc.
  ///
  /// In en, this message translates to:
  /// **'Typed answers may be off by the typo tolerance set in Settings. Turn off for answers that must be exact.'**
  String get quizAllowTyposDesc;

  /// No description provided for @mapBordersShow.
  ///
  /// In en, this message translates to:
  /// **'Show borders'**
  String get mapBordersShow;

  /// No description provided for @mapBordersHide.
  ///
  /// In en, this message translates to:
  /// **'Hide borders'**
  String get mapBordersHide;

  /// No description provided for @mapBackgroundOnline.
  ///
  /// In en, this message translates to:
  /// **'Online map'**
  String get mapBackgroundOnline;

  /// No description provided for @mapBackgroundOffline.
  ///
  /// In en, this message translates to:
  /// **'Offline map'**
  String get mapBackgroundOffline;

  /// No description provided for @settingsMapBackground.
  ///
  /// In en, this message translates to:
  /// **'Map background'**
  String get settingsMapBackground;

  /// No description provided for @settingsMapBackgroundDesc.
  ///
  /// In en, this message translates to:
  /// **'Online shows a detailed road map (OpenStreetMap); tiles you have seen are kept for offline use. Without a connection the offline map is shown automatically. Offline draws the outlines with cities, roads and rivers.'**
  String get settingsMapBackgroundDesc;

  /// No description provided for @mapOfflineNoConnection.
  ///
  /// In en, this message translates to:
  /// **'No connection: showing the offline map'**
  String get mapOfflineNoConnection;

  /// No description provided for @settingsMapBorders.
  ///
  /// In en, this message translates to:
  /// **'Map borders in review'**
  String get settingsMapBorders;

  /// No description provided for @settingsMapBordersDesc.
  ///
  /// In en, this message translates to:
  /// **'Whether map questions in spaced repetition show region borders before you answer.'**
  String get settingsMapBordersDesc;

  /// No description provided for @mapBordersAlways.
  ///
  /// In en, this message translates to:
  /// **'Always show borders'**
  String get mapBordersAlways;

  /// No description provided for @mapBordersNever.
  ///
  /// In en, this message translates to:
  /// **'Never show borders'**
  String get mapBordersNever;

  /// No description provided for @mapBordersMixed.
  ///
  /// In en, this message translates to:
  /// **'Borders until learned'**
  String get mapBordersMixed;

  /// No description provided for @mapBordersMixedDesc.
  ///
  /// In en, this message translates to:
  /// **'A map question is learned with borders. Once it is in review, it starts over without them.'**
  String get mapBordersMixedDesc;

  /// No description provided for @settingsMapBorderMisses.
  ///
  /// In en, this message translates to:
  /// **'Borders return after'**
  String get settingsMapBorderMisses;

  /// No description provided for @settingsMapBorderMissesValue.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 miss} other{{count} misses in a row}}'**
  String settingsMapBorderMissesValue(int count);

  /// No description provided for @settingsMapBorderMissesDesc.
  ///
  /// In en, this message translates to:
  /// **'How many Again answers in a row without borders bring a map question\'s borders back.'**
  String get settingsMapBorderMissesDesc;

  /// No description provided for @undo.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get undo;

  /// No description provided for @srsUndo.
  ///
  /// In en, this message translates to:
  /// **'Undo last answer'**
  String get srsUndo;

  /// No description provided for @srsSuspendCard.
  ///
  /// In en, this message translates to:
  /// **'Suspend card'**
  String get srsSuspendCard;

  /// No description provided for @srsUnsuspendCard.
  ///
  /// In en, this message translates to:
  /// **'Unsuspend card'**
  String get srsUnsuspendCard;

  /// No description provided for @srsCardSuspended.
  ///
  /// In en, this message translates to:
  /// **'Card suspended'**
  String get srsCardSuspended;

  /// No description provided for @srsEditQuestion.
  ///
  /// In en, this message translates to:
  /// **'Edit question'**
  String get srsEditQuestion;

  /// No description provided for @srsResetLapses.
  ///
  /// In en, this message translates to:
  /// **'Reset lapse count'**
  String get srsResetLapses;

  /// No description provided for @srsProblemCardsTitle.
  ///
  /// In en, this message translates to:
  /// **'Problem cards'**
  String get srsProblemCardsTitle;

  /// No description provided for @srsProblemCardsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No leeches or suspended cards.'**
  String get srsProblemCardsEmpty;

  /// No description provided for @srsLeechesSection.
  ///
  /// In en, this message translates to:
  /// **'Leeches'**
  String get srsLeechesSection;

  /// No description provided for @srsLeechesHint.
  ///
  /// In en, this message translates to:
  /// **'Cards you keep forgetting. Rewording or splitting them usually helps.'**
  String get srsLeechesHint;

  /// No description provided for @srsSuspendedSection.
  ///
  /// In en, this message translates to:
  /// **'Suspended'**
  String get srsSuspendedSection;

  /// No description provided for @srsSuspendedHint.
  ///
  /// In en, this message translates to:
  /// **'Never due until you unsuspend them. Their schedule is kept.'**
  String get srsSuspendedHint;

  /// No description provided for @srsSuspendSelected.
  ///
  /// In en, this message translates to:
  /// **'Suspend'**
  String get srsSuspendSelected;

  /// No description provided for @srsUnsuspendSelected.
  ///
  /// In en, this message translates to:
  /// **'Unsuspend'**
  String get srsUnsuspendSelected;

  /// No description provided for @srsNCardsSuspended.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Card suspended} other{{count} cards suspended}}'**
  String srsNCardsSuspended(int count);

  /// No description provided for @srsNCardsUnsuspended.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Card unsuspended} other{{count} cards unsuspended}}'**
  String srsNCardsUnsuspended(int count);

  /// No description provided for @srsNLapsesReset.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Lapse count reset} other{{count} lapse counts reset}}'**
  String srsNLapsesReset(int count);

  /// No description provided for @srsLeechTag.
  ///
  /// In en, this message translates to:
  /// **'leech'**
  String get srsLeechTag;

  /// No description provided for @srsLapseCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Forgotten once} other{Forgotten {count} times}}'**
  String srsLapseCount(int count);

  /// No description provided for @srsLeechCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 leech} other{{count} leeches}}'**
  String srsLeechCount(int count);

  /// No description provided for @srsSuspendedCount.
  ///
  /// In en, this message translates to:
  /// **'{count} suspended'**
  String srsSuspendedCount(int count);

  /// No description provided for @settingsLeechThreshold.
  ///
  /// In en, this message translates to:
  /// **'Mark as leech after'**
  String get settingsLeechThreshold;

  /// No description provided for @settingsLeechThresholdOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get settingsLeechThresholdOff;

  /// No description provided for @settingsLeechThresholdValue.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 lapse} other{{count} lapses}}'**
  String settingsLeechThresholdValue(int count);

  /// No description provided for @settingsLeechThresholdDesc.
  ///
  /// In en, this message translates to:
  /// **'A card you forget this many times after learning it shows up under Problem cards in the SRS overview.'**
  String get settingsLeechThresholdDesc;

  /// No description provided for @statsForecastTitle.
  ///
  /// In en, this message translates to:
  /// **'Upcoming reviews'**
  String get statsForecastTitle;

  /// No description provided for @statsForecastTomorrow.
  ///
  /// In en, this message translates to:
  /// **'Tomorrow: {count}'**
  String statsForecastTomorrow(int count);

  /// No description provided for @statsForecastWeek.
  ///
  /// In en, this message translates to:
  /// **'Next 7 days: {count}'**
  String statsForecastWeek(int count);

  /// No description provided for @statsForecastMonth.
  ///
  /// In en, this message translates to:
  /// **'Next 30 days: {count}'**
  String statsForecastMonth(int count);

  /// No description provided for @settingsEffects.
  ///
  /// In en, this message translates to:
  /// **'Effects'**
  String get settingsEffects;

  /// No description provided for @effectsOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get effectsOff;

  /// No description provided for @effectsSubtle.
  ///
  /// In en, this message translates to:
  /// **'Subtle'**
  String get effectsSubtle;

  /// No description provided for @effectsLively.
  ///
  /// In en, this message translates to:
  /// **'Lively'**
  String get effectsLively;

  /// No description provided for @effectsFull.
  ///
  /// In en, this message translates to:
  /// **'Full'**
  String get effectsFull;

  /// No description provided for @effectsOffDesc.
  ///
  /// In en, this message translates to:
  /// **'No animations; screens switch instantly'**
  String get effectsOffDesc;

  /// No description provided for @effectsSubtleDesc.
  ///
  /// In en, this message translates to:
  /// **'Confetti on a correct answer and smooth transitions'**
  String get effectsSubtleDesc;

  /// No description provided for @effectsLivelyDesc.
  ///
  /// In en, this message translates to:
  /// **'Adds a combo meter and highlights after a session'**
  String get effectsLivelyDesc;

  /// No description provided for @effectsFullDesc.
  ///
  /// In en, this message translates to:
  /// **'Adds lightning at big combos, encouraging messages and vibration'**
  String get effectsFullDesc;

  /// No description provided for @effectsInfoTitle.
  ///
  /// In en, this message translates to:
  /// **'Effect levels'**
  String get effectsInfoTitle;

  /// No description provided for @effectsInfoCumulative.
  ///
  /// In en, this message translates to:
  /// **'Each level includes everything from the one above it.'**
  String get effectsInfoCumulative;

  /// No description provided for @comboSemantics.
  ///
  /// In en, this message translates to:
  /// **'{count} correct in a row'**
  String comboSemantics(int count);

  /// No description provided for @encourageCombo1.
  ///
  /// In en, this message translates to:
  /// **'{count} in a row!'**
  String encourageCombo1(int count);

  /// No description provided for @encourageCombo2.
  ///
  /// In en, this message translates to:
  /// **'On fire! {count} correct in a row'**
  String encourageCombo2(int count);

  /// No description provided for @encourageCombo3.
  ///
  /// In en, this message translates to:
  /// **'Combo x{count}, keep it going!'**
  String encourageCombo3(int count);

  /// No description provided for @encourageCombo4.
  ///
  /// In en, this message translates to:
  /// **'Unstoppable: {count} straight!'**
  String encourageCombo4(int count);

  /// No description provided for @encourageComeback1.
  ///
  /// In en, this message translates to:
  /// **'Nice recovery!'**
  String get encourageComeback1;

  /// No description provided for @encourageComeback2.
  ///
  /// In en, this message translates to:
  /// **'Back on track!'**
  String get encourageComeback2;

  /// No description provided for @encourageComeback3.
  ///
  /// In en, this message translates to:
  /// **'That\'s the spirit!'**
  String get encourageComeback3;

  /// No description provided for @encourageHalfway1.
  ///
  /// In en, this message translates to:
  /// **'Halfway there!'**
  String get encourageHalfway1;

  /// No description provided for @encourageHalfway2.
  ///
  /// In en, this message translates to:
  /// **'Half done, you\'ve got this!'**
  String get encourageHalfway2;

  /// No description provided for @encourageSteady1.
  ///
  /// In en, this message translates to:
  /// **'{count} done, keep going!'**
  String encourageSteady1(int count);

  /// No description provided for @encourageSteady2.
  ///
  /// In en, this message translates to:
  /// **'{count} answered. Great focus!'**
  String encourageSteady2(int count);

  /// No description provided for @encourageOneMore1.
  ///
  /// In en, this message translates to:
  /// **'One more to go!'**
  String get encourageOneMore1;

  /// No description provided for @encourageOneMore2.
  ///
  /// In en, this message translates to:
  /// **'Last one coming up!'**
  String get encourageOneMore2;

  /// No description provided for @sessionHighlightsTitle.
  ///
  /// In en, this message translates to:
  /// **'Highlights'**
  String get sessionHighlightsTitle;

  /// No description provided for @highlightPerfect.
  ///
  /// In en, this message translates to:
  /// **'No mistakes'**
  String get highlightPerfect;

  /// No description provided for @highlightCombo.
  ///
  /// In en, this message translates to:
  /// **'Combo x{count}'**
  String highlightCombo(int count);

  /// No description provided for @highlightNewLearned.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 new card learned} other{{count} new cards learned}}'**
  String highlightNewLearned(int count);

  /// No description provided for @highlightPromoted.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 card promoted} other{{count} cards promoted}}'**
  String highlightPromoted(int count);

  /// No description provided for @highlightRestingLong.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 card resting for a month or more} other{{count} cards resting for a month or more}}'**
  String highlightRestingLong(int count);

  /// No description provided for @highlightComeback.
  ///
  /// In en, this message translates to:
  /// **'Comeback'**
  String get highlightComeback;

  /// No description provided for @highlightSpeedy.
  ///
  /// In en, this message translates to:
  /// **'Quick thinker'**
  String get highlightSpeedy;

  /// No description provided for @highlightMarathon.
  ///
  /// In en, this message translates to:
  /// **'Marathon: {count} answers'**
  String highlightMarathon(int count);

  /// No description provided for @funFactFastest.
  ///
  /// In en, this message translates to:
  /// **'Your fastest answer took {seconds} s'**
  String funFactFastest(String seconds);

  /// No description provided for @funFactAllTime.
  ///
  /// In en, this message translates to:
  /// **'That makes {count} answers all time'**
  String funFactAllTime(String count);

  /// No description provided for @funFactAboveAverage.
  ///
  /// In en, this message translates to:
  /// **'{mine}% correct, above your recent average of {average}%'**
  String funFactAboveAverage(int mine, int average);

  /// No description provided for @funFactStudyTime.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{You studied for 1 minute} other{You studied for {count} minutes}}'**
  String funFactStudyTime(int count);
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'nl'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'nl':
      return AppLocalizationsNl();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
