// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Dutch Flemish (`nl`).
class AppLocalizationsNl extends AppLocalizations {
  AppLocalizationsNl([String locale = 'nl']) : super(locale);

  @override
  String get appTitle => 'Leerlus';

  @override
  String get settingsTooltip => 'Instellingen';

  @override
  String get navBrowse => 'Bladeren';

  @override
  String get navBrowseSubtitle => 'Verken quizzen & categorieën';

  @override
  String get navSpacedRepetition => 'Gespreide Herhaling';

  @override
  String get navSpacedRepetitionSubtitle => 'Bekijk je te herhalen kaarten';

  @override
  String get navFavorites => 'Favorieten';

  @override
  String get navFavoritesSubtitle => 'Je opgeslagen quizzen';

  @override
  String get navManageContent => 'Inhoud beheren';

  @override
  String get navManageContentSubtitle => 'Vragen aanmaken en bewerken';

  @override
  String get settingsTitle => 'Instellingen';

  @override
  String get settingsResetSrs => 'Alle SRS-gegevens resetten';

  @override
  String get settingsResetSrsDialogTitle => 'SRS-gegevens resetten';

  @override
  String get settingsResetSrsDialogContent =>
      'Weet je zeker dat je alle SRS-gegevens wilt resetten? Dit kan niet ongedaan worden gemaakt.';

  @override
  String get settingsResetSrsSuccess => 'Alle SRS-gegevens gereset';

  @override
  String settingsVersion(String version) {
    return 'Versie $version';
  }

  @override
  String get settingsLanguage => 'Taal';

  @override
  String get settingsLanguageSystem => 'Systeemstandaard';

  @override
  String get settingsLanguageEnglish => 'Engels';

  @override
  String get settingsLanguageDutch => 'Nederlands';

  @override
  String get settingsTheme => 'Thema';

  @override
  String get settingsThemeSystem => 'Systeemstandaard';

  @override
  String get settingsThemeLight => 'Licht';

  @override
  String get settingsThemeDark => 'Donker';

  @override
  String get srsAlgoSectionTitle => 'SRS-algoritme';

  @override
  String get srsAlgoSectionSubtitle => 'Planningsgedrag aanpassen';

  @override
  String get srsAlgoLapseMultiplier => 'Verval factor';

  @override
  String get srsAlgoLapseDesc =>
      'Bij \"Opnieuw\" wordt dit deel van het interval bewaard. Na het opnieuw leren gaat de kaart daar verder.';

  @override
  String get srsAlgoAgainPenalty => 'Opnieuw - gemakspenalty';

  @override
  String get srsAlgoAgainDesc =>
      'Hoeveel de gemaksfactor daalt bij elke herhaling.';

  @override
  String get srsAlgoHardPenalty => 'Moeilijk - gemakspenalty';

  @override
  String get srsAlgoHardDesc =>
      'Hoeveel de gemaksfactor daalt bij \"Moeilijk\".';

  @override
  String get srsAlgoGoodAdjust => 'Goed - gemaksaanpassing';

  @override
  String get srsAlgoGoodDesc =>
      'Hoeveel de gemaksfactor verschuift bij \"Goed\". Standaard 0 blijft neutraal.';

  @override
  String get srsAlgoEasyBonus => 'Makkelijk - gemaksbonus';

  @override
  String get srsAlgoEasyDesc =>
      'Hoeveel de gemaksfactor stijgt bij \"Makkelijk\".';

  @override
  String get srsAlgoHardStart => 'Moeilijk - startinterval';

  @override
  String get srsAlgoHardStartDesc =>
      'Hoe snel een kaart die je nog aan het leren bent terugkomt bij \"Moeilijk\". Ook het kortste interval dat Moeilijk kan geven.';

  @override
  String get srsAlgoGoodStart => 'Goed - startinterval';

  @override
  String get srsAlgoGoodStartDesc =>
      'Interval wanneer een nieuwe kaart voor het eerst met \"Goed\" wordt beantwoord. Ook het kortste interval dat Goed kan geven.';

  @override
  String get srsAlgoEasyStart => 'Makkelijk - startinterval';

  @override
  String get srsAlgoEasyStartDesc =>
      'Interval wanneer een nieuwe kaart voor het eerst met \"Makkelijk\" wordt beantwoord. Ook het kortste interval dat Makkelijk kan geven.';

  @override
  String get srsAlgoHardMultiplier => 'Moeilijk - intervalfactor';

  @override
  String get srsAlgoHardMultiplierDesc =>
      'Bij \"Moeilijk\" wordt het interval hiermee vermenigvuldigd, zodat de kaart eerder terugkomt dan de vorige keer.';

  @override
  String get srsAlgoEasyMultiplier => 'Makkelijk - intervalfactor';

  @override
  String get srsAlgoEasyMultiplierDesc =>
      'Bij \"Makkelijk\" groeit het interval hiermee extra, bovenop de gemaksfactor.';

  @override
  String get srsAlgoInitialEase => 'Beginfactor gemak';

  @override
  String get srsAlgoInitialEaseDesc =>
      'Startfactor voor nieuw toegevoegde kaarten.';

  @override
  String get srsAlgoMaxInterval => 'Max. interval';

  @override
  String get srsAlgoMaxIntervalDesc =>
      'Langste interval waarvoor een kaart ingepland kan worden.';

  @override
  String srsAlgoMonths(int count) {
    return '$count mnd';
  }

  @override
  String srsAlgoYears(int count) {
    return '$count jr';
  }

  @override
  String get srsAlgoResetDefaults => 'Terugzetten naar standaard';

  @override
  String get cancel => 'Annuleren';

  @override
  String get confirm => 'Bevestigen';

  @override
  String get delete => 'Verwijderen';

  @override
  String get save => 'Opslaan';

  @override
  String get reset => 'Resetten';

  @override
  String get edit => 'Bewerken';

  @override
  String get duplicate => 'Dupliceren';

  @override
  String get required => 'Verplicht';

  @override
  String get start => 'Starten';

  @override
  String get retry => 'Opnieuw';

  @override
  String get back => 'Terug';

  @override
  String get home => 'Home';

  @override
  String get remove => 'Verwijderen';

  @override
  String get saveChanges => 'Wijzigingen opslaan';

  @override
  String get foldersSection => 'Mappen';

  @override
  String get quizzesSection => 'Quizzen';

  @override
  String get questionsSection => 'Vragen';

  @override
  String get emptyFolder => 'Hier is nog niets.';

  @override
  String get searchTooltip => 'Zoeken';

  @override
  String get searchHint => 'Zoek mappen, quizzen & vragen…';

  @override
  String get searchBrowseHint => 'Zoek mappen & quizzen…';

  @override
  String get searchNoResults => 'Geen resultaten gevonden.';

  @override
  String get searchQuestionsHint => 'Zoek vragen…';

  @override
  String get streakSectionTitle => 'Streaks';

  @override
  String get streakEnabledToggle => 'Streak bijhouden';

  @override
  String get streakEnabledSubtitle =>
      'Verdien een streakdag voor elke dag dat je studeert';

  @override
  String get streakNotifsToggle => 'Dagelijkse herinnering';

  @override
  String get streakNotifsSubtitle =>
      'Ontvang een melding om je streak te bewaren';

  @override
  String get streakNotifsTime => 'Herinneringstijd';

  @override
  String get streakNotifsPermissionDenied =>
      'Meldingsrechten zijn vereist voor herinneringen.';

  @override
  String get streakNotifsBlockedTitle => 'Meldingen zijn geblokkeerd';

  @override
  String get streakNotifsBlockedBody =>
      'Meldingsrechten voor Leerlus staan uit in je systeeminstellingen. Open de instellingen om dagelijkse herinneringen toe te staan.';

  @override
  String get streakNotifsBlockedWarning =>
      'Herinneringen staan aan, maar meldingen zijn geblokkeerd in je systeeminstellingen. Klik om op te lossen.';

  @override
  String get streakNotifsOpenSettings => 'Instellingen openen';

  @override
  String get streakNotifsOptions => 'Meldingsopties';

  @override
  String get streakNotifsTest => 'Testmelding sturen';

  @override
  String get streakNotifsTestSubtitle =>
      'Toont er nu één en nog één over ongeveer een minuut';

  @override
  String get streakNotifsTestBody => 'Dit is een testherinnering van Leerlus.';

  @override
  String get streakNotifsTestSent =>
      'Verstuurd. Over ongeveer een minuut volgt er nog één.';

  @override
  String streakNotifsTestFailed(String error) {
    return 'Melding mislukt: $error';
  }

  @override
  String get streakNotifsSound => 'Geluid';

  @override
  String get streakNotifsSoundSubtitle =>
      'Speel een geluid af bij de herinnering';

  @override
  String get streakNotifsVibration => 'Trillen';

  @override
  String get streakNotifsVibrationSubtitle =>
      'Laat de telefoon trillen bij de herinnering';

  @override
  String get streakResetButton => 'Streak resetten';

  @override
  String get streakResetDialogTitle => 'Streak resetten?';

  @override
  String get streakResetDialogContent => 'Je huidige streak gaat verloren.';

  @override
  String streakCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count dagen streak',
      one: '1 dag streak',
    );
    return '$_temp0';
  }

  @override
  String streakFreezesRemaining(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count streak freezes over deze week',
      one: '1 streak freezes over deze week',
      zero: 'Geen streak freezes meer deze week',
    );
    return '$_temp0';
  }

  @override
  String get streakContinued => 'Streak voortgezet!';

  @override
  String streakContinuedBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Je hebt een streak van $count dagen!',
      one: 'Je hebt een streak van 1 dag!',
    );
    return '$_temp0';
  }

  @override
  String get streakFreezeUsed => 'Streak freeze gebruikt!';

  @override
  String streakFreezeUsedBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count streak freezes over deze week',
      one: '1 streak freeze over deze week',
      zero: 'Geen streak freezes meer deze week',
    );
    return '$_temp0';
  }

  @override
  String get streakReset => 'Streak gereset';

  @override
  String get streakResetBody =>
      'Geen streak freezes meer, opnieuw beginnen bij 1 dag.';

  @override
  String get streakInfoTitle => 'Streak';

  @override
  String get streakLostTitle => 'Reeks beëindigd';

  @override
  String streakLostBody(int count) {
    return 'Je hebt te veel dagen gemist en had geen bevriezingen meer, dus je reeks van $count dagen is beëindigd. Begin vandaag een nieuwe!';
  }

  @override
  String get streakLostDismiss => 'OK';

  @override
  String streakBest(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count dagen',
      one: '1 dag',
    );
    return 'Beste: $_temp0';
  }

  @override
  String streakFreezesRestockOn(String date) {
    return 'Wordt bijgevuld op $date';
  }

  @override
  String get streakCalendarButton => 'Kalender';

  @override
  String get streakCalendarLegendStudied => 'Gestudeerd';

  @override
  String get streakCalendarLegendFreeze => 'Bevriezing';

  @override
  String get favoritesTitle => 'Favorieten';

  @override
  String get favoritesEmpty => 'Nog geen favoriete quizzen.';

  @override
  String get srsTitle => 'Gespreide Herhaling';

  @override
  String get srsNoQuestions => 'Geen spaced repetition-vragen beschikbaar';

  @override
  String srsDue(int count) {
    return '$count te herhalen';
  }

  @override
  String srsCards(int count) {
    return '$count kaarten';
  }

  @override
  String srsOldestOverdue(String time) {
    return 'oudste $time verlopen';
  }

  @override
  String srsNextIn(String time) {
    return 'volgende in $time';
  }

  @override
  String get srsStartNormalQuiz => 'Normale quiz starten';

  @override
  String get srsNoSrsScheduling => 'Geen SRS-planning';

  @override
  String get srsRemoveFromSrs => 'Uit SRS verwijderen';

  @override
  String get srsRemoveDialogTitle => 'Uit spaced repetition verwijderen?';

  @override
  String srsRemoveDialogContent(String quizTitle) {
    return 'Alle SRS-voortgang voor \"$quizTitle\" gaat verloren. Dit kan niet ongedaan worden gemaakt.';
  }

  @override
  String get srsNoQuestionsDue => 'Geen vragen te herhalen';

  @override
  String get srsSessionComplete => 'Sessie voltooid';

  @override
  String srsQuestionsReviewed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count vragen herhaald',
      one: '1 vraag herhaald',
    );
    return '$_temp0';
  }

  @override
  String get srsAllCaughtUp => 'Alles bijgewerkt!';

  @override
  String get srsNoMoreDue => 'Geen vragen meer te herhalen.';

  @override
  String get srsStillDue => 'Nog te herhalen';

  @override
  String srsQuestionsDue(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count vragen te herhalen',
      one: '1 vraag te herhalen',
    );
    return '$_temp0';
  }

  @override
  String get srsBackToSpacedRepetition => 'Terug naar Spaced Repetition';

  @override
  String get srsReviewAll => 'Alles herhalen';

  @override
  String get srsAllDueTitle => 'Alle te herhalen vragen';

  @override
  String srsQuickReviewLabel(int count) {
    return 'Korte sessie $count';
  }

  @override
  String srsQuickReviewTooltip(int count) {
    return 'Korte sessie $count langst openstaand';
  }

  @override
  String srsReviewAllTooltip(int count) {
    return 'Alle $count herhalen';
  }

  @override
  String srsContinueStillDue(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Doorgaan · nog $count te doen',
      one: 'Doorgaan · nog 1 te doen',
    );
    return '$_temp0';
  }

  @override
  String srsQuestionCount(int count) {
    return '$count vragen';
  }

  @override
  String get srsViewListView => 'Lijstweergave';

  @override
  String get srsViewFolderView => 'Mapweergave';

  @override
  String get srsHowWellKnew => 'Hoe goed kende je dit?';

  @override
  String get srsAgain => 'Opnieuw';

  @override
  String get srsHard => 'Moeilijk';

  @override
  String get srsGood => 'Goed';

  @override
  String get srsEasy => 'Makkelijk';

  @override
  String get srsMapNoBorders => 'Zonder grenzen';

  @override
  String get srsMapNoBordersTooltip => 'Volgende keer: zoeken zonder grenzen';

  @override
  String get durationNow => 'nu';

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
    return '${n}u';
  }

  @override
  String durationMinutes(int n) {
    return '${n}m';
  }

  @override
  String get quizCompleted => 'Quiz voltooid';

  @override
  String get noQuestions => 'Geen vragen';

  @override
  String get manageContentTitle => 'Inhoud beheren';

  @override
  String get addFolder => 'Map toevoegen';

  @override
  String get addQuiz => 'Quiz toevoegen';

  @override
  String get addQuestion => 'Vraag toevoegen';

  @override
  String get importExportTooltip => 'Importeren en exporteren';

  @override
  String get importLusMenu => 'Leerlus-pakket importeren (.lus)';

  @override
  String get importAnkiMenu => 'Importeren uit Anki (.apkg, .colpkg)';

  @override
  String get importTextMenu => 'Tekstbestand importeren (.txt, .csv)';

  @override
  String get exportLusMenu => 'Alles exporteren als Leerlus-pakket (.lus)';

  @override
  String get exportAnkiMenu => 'Alles exporteren als Anki-deck (.apkg)';

  @override
  String get exportFolderTooltip => 'Map exporteren (.lus)';

  @override
  String get exportQuizTooltip => 'Quiz exporteren (.lus)';

  @override
  String get exportFolderAnki => 'Map exporteren naar Anki';

  @override
  String get exportQuizAnki => 'Quiz exporteren naar Anki';

  @override
  String get exportFormatLus => 'Leerlus-pakket (.lus)';

  @override
  String get exportFormatAnki => 'Anki-deck (.apkg)';

  @override
  String get flashcardFallbackTitle => 'Flashcard';

  @override
  String get importTextAnswerType => 'Regels worden';

  @override
  String get importTextAsFlashcards => 'Flashcards';

  @override
  String get importTextAsTyped => 'Vragen met getypt antwoord';

  @override
  String importSkippedCards(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count kaarten konden niet worden omgezet',
      one: '1 kaart kon niet worden omgezet',
    );
    return '$_temp0';
  }

  @override
  String get ankiSkippedTitle => 'Niet alle vragen gaan mee';

  @override
  String get ankiSkippedBody =>
      'Anki heeft niets vergelijkbaars voor deze vragen, dus ze blijven buiten de export:';

  @override
  String get ankiNothingToExport => 'Niets te exporteren';

  @override
  String get ankiNothingToExportBody =>
      'Geen van deze vragen kan naar Anki worden geëxporteerd:';

  @override
  String get ankiExportAnyway => 'De rest exporteren';

  @override
  String ankiSkippedMap(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count kaartvragen',
      one: '1 kaartvraag',
    );
    return '$_temp0';
  }

  @override
  String ankiSkippedImageClick(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count klik-op-afbeeldingvragen',
      one: '1 klik-op-afbeeldingvraag',
    );
    return '$_temp0';
  }

  @override
  String ankiSkippedExternal(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count externe quizzen',
      one: '1 externe quiz',
    );
    return '$_temp0';
  }

  @override
  String ankiSkippedOcclusion(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count vragen met afgedekte afbeelding',
      one: '1 vraag met afgedekte afbeelding',
    );
    return '$_temp0';
  }

  @override
  String ankiSkippedOther(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count andere vragen',
      one: '1 andere vraag',
    );
    return '$_temp0';
  }

  @override
  String get moveTooltip => 'Verplaatsen';

  @override
  String get moveToFolderTitle => 'Verplaats naar map';

  @override
  String get moveHereButton => 'Hierheen verplaatsen';

  @override
  String get rootFolderCrumb => 'Alle inhoud';

  @override
  String get noSubfolders => 'Geen submappen';

  @override
  String get exportSelectionTooltip => 'Selectie exporteren';

  @override
  String get exportSelectionShareSubject => 'Leerlus-selectie-export';

  @override
  String get deleteNItemsContent =>
      'Geselecteerde mappen worden verwijderd met alles wat erin staat.';

  @override
  String moveNItemsDone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items verplaatst',
      one: '1 item verplaatst',
    );
    return '$_temp0';
  }

  @override
  String deleteNItemsTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items verwijderen?',
      one: '1 item verwijderen?',
    );
    return '$_temp0';
  }

  @override
  String get moveToQuizMenu => 'Verplaats naar quiz';

  @override
  String get moveToQuizTitle => 'Verplaats naar quiz';

  @override
  String get moveToQuizSearchHint => 'Zoek quizzes…';

  @override
  String get moveNoOtherQuizzes => 'Geen andere quizzes beschikbaar';

  @override
  String get moveQuestionDone => 'Vraag verplaatst';

  @override
  String get selectItems => 'Selecteren';

  @override
  String get selectAll => 'Alles selecteren';

  @override
  String nSelected(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count geselecteerd',
      one: '1 geselecteerd',
    );
    return '$_temp0';
  }

  @override
  String deleteNQuestionsTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count vragen verwijderen?',
      one: '1 vraag verwijderen?',
    );
    return '$_temp0';
  }

  @override
  String deleteNQuestionsDone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count vragen verwijderd',
      one: '1 vraag verwijderd',
    );
    return '$_temp0';
  }

  @override
  String moveNQuestionsDone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count vragen verplaatst',
      one: '1 vraag verplaatst',
    );
    return '$_temp0';
  }

  @override
  String duplicateNQuestionsDone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count vragen gedupliceerd',
      one: '1 vraag gedupliceerd',
    );
    return '$_temp0';
  }

  @override
  String get moveToQuizNoFolder => 'Geen map';

  @override
  String get importAction => 'Importeren';

  @override
  String importedItemsCount(int count) {
    return '$count nieuwe items geïmporteerd';
  }

  @override
  String get importAlreadyUpToDate => 'Al up-to-date';

  @override
  String importUpdatedCount(int count) {
    return '$count bestaande items bijgewerkt';
  }

  @override
  String importInsertedAndUpdatedCount(int inserted, int updated) {
    return '$inserted nieuwe items geïmporteerd, $updated bijgewerkt';
  }

  @override
  String get importOptionsTitle => 'Importeren';

  @override
  String get importUpdateExisting => 'Bestaande items bijwerken';

  @override
  String get importUpdateExistingSubtitle =>
      'Overschrijf items die al in je bibliotheek staan met de versie uit dit bestand. Je voortgang en mapindeling blijven behouden.';

  @override
  String get importInProgress => 'Bezig met importeren…';

  @override
  String get deleteInProgress => 'Bezig met verwijderen…';

  @override
  String get importCancelled => 'Import geannuleerd';

  @override
  String importProgressFile(int current, int total, String name) {
    return 'Bezig met importeren $current van $total: $name…';
  }

  @override
  String importSomeFilesFailed(int count, String names) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count bestanden konden niet worden geïmporteerd',
      one: '1 bestand kon niet worden geïmporteerd',
    );
    return '$_temp0: $names';
  }

  @override
  String importFailed(Object error) {
    return 'Importeren mislukt: $error';
  }

  @override
  String exportFailed(Object error) {
    return 'Exporteren mislukt: $error';
  }

  @override
  String get exportInProgress => 'Bezig met exporteren…';

  @override
  String get exportSaveDialogTitle => 'Export opslaan';

  @override
  String get exportCancelled => 'Export geannuleerd';

  @override
  String exportedTo(Object path) {
    return 'Geëxporteerd naar $path';
  }

  @override
  String get folderContents => 'Mapinhoud';

  @override
  String get emptyFolderManage =>
      'Leeg. Klik op + om een map of quiz toe te voegen.';

  @override
  String get deleteFolderTitle => 'Map verwijderen?';

  @override
  String deleteFolderContent(String name) {
    return 'Dit verwijdert \"$name\" en alles daarin.';
  }

  @override
  String get deleteQuizTitle => 'Quiz verwijderen?';

  @override
  String deleteQuizContent(String name) {
    return 'Dit verwijdert \"$name\" en alle bijbehorende vragen.';
  }

  @override
  String get questionsSubtitle => 'Vragen';

  @override
  String get noQuestionsYet => 'Nog geen vragen. Voeg er een toe.';

  @override
  String get deleteQuestionTitle => 'Vraag verwijderen?';

  @override
  String get answerTypeMultipleChoiceChip => 'Meerkeuze';

  @override
  String get answerTypeTypedChip => 'Typen';

  @override
  String get answerTypeImageClickChip => 'Afbeelding klikken';

  @override
  String get editFolderAppBarTitle => 'Map bewerken';

  @override
  String get addFolderAppBarTitle => 'Map toevoegen';

  @override
  String get folderNameLabel => 'Mapnaam';

  @override
  String get folderImageOptional => 'Mapafbeelding (optioneel)';

  @override
  String get editQuizAppBarTitle => 'Quiz bewerken';

  @override
  String get addQuizAppBarTitle => 'Quiz toevoegen';

  @override
  String get titleLabel => 'Titel';

  @override
  String get quizImageOptional => 'Quizafbeelding (optioneel)';

  @override
  String get languageCodeLabel => 'Taalcode';

  @override
  String get languageCodeHint => 'bijv. en, nl, de, fr';

  @override
  String get editQuestionAppBarTitle => 'Vraag bewerken';

  @override
  String get addQuestionAppBarTitle => 'Vraag toevoegen';

  @override
  String get questionLabel => 'Vraag';

  @override
  String get answerTypeLabel => 'Antwoordtype';

  @override
  String get optionsLabel => 'Opties';

  @override
  String optionN(int n) {
    return 'Optie $n';
  }

  @override
  String get radioCorrectHint => 'Radioknop = juist antwoord';

  @override
  String get checkboxCorrectHint => 'Vink alle juiste antwoorden aan';

  @override
  String get addOption => 'Optie toevoegen';

  @override
  String get multipleCorrectAnswers => 'Meerdere juiste antwoorden';

  @override
  String get showCorrectCount => 'Aantal antwoorden tonen';

  @override
  String get showCorrectCountSubtitle =>
      'Vertel studenten hoeveel antwoorden ze moeten selecteren';

  @override
  String get checkAnswer => 'Controleren';

  @override
  String get selectAllThatApply => 'Selecteer alles wat van toepassing is';

  @override
  String selectNCorrectAnswers(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Selecteer $count juiste antwoorden',
      one: 'Selecteer 1 juist antwoord',
    );
    return '$_temp0';
  }

  @override
  String get selectAtLeastOneCorrect => 'Markeer minimaal één optie als juist';

  @override
  String get duplicateOption => 'Opties moeten uniek zijn';

  @override
  String get acceptedAnswersLabel => 'Geaccepteerde antwoorden';

  @override
  String acceptedAnswerN(int n) {
    return 'Geaccepteerd antwoord $n';
  }

  @override
  String get atLeastOneRequired => 'Minimaal één vereist';

  @override
  String get addVariant => 'Variant toevoegen';

  @override
  String get clickAreaImageLabel => 'Klikgebiedafbeelding';

  @override
  String get defineClickAreas => 'Klikgebieden definiëren';

  @override
  String editClickAreas(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count gebieden',
      one: '1 gebied',
    );
    return 'Klikgebieden bewerken ($_temp0)';
  }

  @override
  String areasDefinedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count gebieden',
      one: '1 gebied',
    );
    return '$_temp0 gedefinieerd ✓';
  }

  @override
  String get pleaseDefineClickArea => 'Definieer minstens één klikgebied';

  @override
  String get flashcardSwapSides => 'Voor- en achterkant omwisselen';

  @override
  String get flashcardFrontSide => 'Voorkant';

  @override
  String get flashcardBackSide => 'Achterkant';

  @override
  String get flashcardFrontTextOptional => 'Voorkant tekst (optioneel)';

  @override
  String get flashcardBackTextOptional => 'Achterkant tekst (optioneel)';

  @override
  String get flashcardFrontRequired =>
      'Voorkant heeft minimaal tekst of een afbeelding nodig';

  @override
  String get flashcardBackRequired =>
      'Achterkant heeft minimaal tekst of een afbeelding nodig';

  @override
  String get flashcardSaveAndAddReversed =>
      'Opslaan & omgekeerde kopie toevoegen';

  @override
  String get explanationOptional => 'Uitleg (optioneel)';

  @override
  String get explanationTitle => 'Uitleg';

  @override
  String get showExplanation => 'Uitleg tonen';

  @override
  String get closeExplanation => 'Uitleg sluiten';

  @override
  String get closeImage => 'Afbeelding sluiten';

  @override
  String get explanationMarkdownHint =>
      'Ondersteunt Markdown: ***vet cursief***, * lijsten, ### kopjes';

  @override
  String get saveQuestion => 'Vraag opslaan';

  @override
  String get answerTypeMCLabel => 'Meerkeuze';

  @override
  String get answerTypeTypedLabel => 'Typen';

  @override
  String get answerTypeImageClickLabel => 'Afbeelding klikken';

  @override
  String get answerTypeFlashcardLabel => 'Flashcard';

  @override
  String get answerTypeSortingLabel => 'Sorteren';

  @override
  String get answerTypeSortingChip => 'Sorteren';

  @override
  String get answerTypeSetLabel => 'Set';

  @override
  String get answerTypeSetChip => 'Set';

  @override
  String get answerTypeExternalLabel => 'Externe quiz';

  @override
  String get answerTypeExternalChip => 'Extern';

  @override
  String get answerTypeMapRegionLabel => 'Kaart';

  @override
  String get answerTypeMapRegionChip => 'Kaart';

  @override
  String get mapRegionNoMap =>
      'De kaart van deze vraag ontbreekt. Importeer het pakket opnieuw, of synchroniseer met een apparaat dat hem heeft.';

  @override
  String mapRegionMissingRegion(String id) {
    return 'Gebied $id staat niet op deze kaart.';
  }

  @override
  String mapRegionYouTapped(String name) {
    return 'Je tikte op $name';
  }

  @override
  String get mapRegionPickHint =>
      'Tik op het gebied waar deze vraag naar vraagt.';

  @override
  String get mapEditNotice =>
      'Kaartvragen kun je nog niet volledig in de app bewerken. Hier kun je de tekst aanpassen en een ander gebied kiezen. Om kaartvragen te maken of de kaart zelf te wijzigen, moet je extern een .lusbestand maken en die importeren.';

  @override
  String mapRegionSelected(String name) {
    return 'Gekozen: $name';
  }

  @override
  String get externalOpenWebsite => 'Website openen';

  @override
  String get externalOpenFailed => 'Kon de website niet openen.';

  @override
  String get externalInAppTitle => 'In de app';

  @override
  String get externalNotAvailableTitle => 'Niet beschikbaar op dit platform';

  @override
  String externalNotAvailableBody(String platforms) {
    return 'Deze quiz oefen je in een app op $platforms.';
  }

  @override
  String get externalPractiseAnyway => 'Toch oefenen';

  @override
  String get externalSkipForNow => 'Nu overslaan';

  @override
  String get externalScorePrompt => 'Hoeveel had je goed?';

  @override
  String get externalCorrectLabel => 'Goed';

  @override
  String get externalTotalLabel => 'Totaal';

  @override
  String get externalSubmit => 'Invoeren';

  @override
  String get externalScoreInvalid =>
      'Vul een score in van 0 tot en met het totaal.';

  @override
  String get externalHistoryTitle => 'Recente rondes';

  @override
  String get externalHistoryEmpty => 'Nog geen rondes vastgelegd.';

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
    return 'Scoreverloop over de laatste $count rondes';
  }

  @override
  String get externalUrlLabel => 'Website (optioneel)';

  @override
  String get externalAppLabel => 'App-instructies (optioneel)';

  @override
  String get externalAppHint => 'Wat je in welke app oefent';

  @override
  String get externalAppPlatformsLabel => 'App beschikbaar op';

  @override
  String get externalItemCountLabel => 'Items per ronde';

  @override
  String get externalSectionHelp =>
      'Oefen deze quiz op de website of in de app en vul daarna je score in. De score bepaalt wanneer hij terugkomt.';

  @override
  String externalGradingInfo(int easy, int good, int hard) {
    return '$easy% of meer is Makkelijk, $good% Goed, $hard% Moeilijk, lager is Opnieuw.';
  }

  @override
  String get externalNeedsSource => 'Voeg een website of app-instructies toe.';

  @override
  String get externalInvalidUrl => 'Vul een geldig http- of https-adres in.';

  @override
  String get externalNeedsPlatform => 'Kies minstens één platform voor de app.';

  @override
  String get externalItemCountInvalid =>
      'Items per ronde moet minstens 1 zijn.';

  @override
  String get setAnswersLabel => 'Correcte antwoorden';

  @override
  String get setAnswersHelp =>
      'De eerste is het juiste antwoord; voeg alternatieven toe, gescheiden door komma\'s.';

  @override
  String setAnswerN(int n) {
    return 'Antwoord $n';
  }

  @override
  String get setAddAnswer => 'Antwoord toevoegen';

  @override
  String get setAtLeastTwo => 'Minimaal 2 antwoorden vereist';

  @override
  String get setHint => 'Typ een antwoord…';

  @override
  String get setAdd => 'Toevoegen';

  @override
  String get setMissed => 'Gemist';

  @override
  String get sortingItemsLabel => 'Items (juiste volgorde, boven → onder)';

  @override
  String get sortingItemsHelp =>
      'De eerste is het juiste item; voeg alternatieven toe, gescheiden door komma\'s.';

  @override
  String sortingItemN(int n) {
    return 'Item $n';
  }

  @override
  String get sortingManualAddItems => 'Laat studenten items zelf toevoegen';

  @override
  String get sortingManualAddItemsSubtitle =>
      'Verberg het aantal items; studenten voegen en ordenen elk item zelf';

  @override
  String get sortingAtLeastTwo => 'Minstens 2 items vereist';

  @override
  String get sortingEntryHint => 'Typ een item…';

  @override
  String get addItem => 'Item toevoegen';

  @override
  String get showPreFilled => 'Items vooraf tonen';

  @override
  String get showPreFilledSubtitle =>
      'Studenten slepen items op volgorde; uitschakelen om ze elk item te laten typen';

  @override
  String sortingCorrectAnswer(String answer) {
    return 'Juist: $answer';
  }

  @override
  String get sortingIncorrectHint =>
      'Dit is de juiste volgorde, groen is wat jij goed had';

  @override
  String get unsavedChangesQuestion => 'Je vraagwijzigingen gaan verloren.';

  @override
  String get discardChangesTitle => 'Wijzigingen verwerpen?';

  @override
  String get discardChangesDefault =>
      'Je hebt niet-opgeslagen wijzigingen die verloren gaan.';

  @override
  String get keepEditing => 'Blijf bewerken';

  @override
  String get discard => 'Verwerpen';

  @override
  String get navSync => 'Synchroniseren';

  @override
  String get navSyncSubtitle =>
      'Alle inhoud synchroniseren tussen twee apparaten';

  @override
  String get syncTitle => 'Synchroniseren';

  @override
  String get syncInfo =>
      'Open dit scherm op beide apparaten en zorg ervoor dat ze op hetzelfde Wi-Fi-netwerk zijn.';

  @override
  String get syncNearbyDevices => 'Apparaten in de buurt';

  @override
  String get syncDiscovering => 'Zoeken naar apparaten in je netwerk…';

  @override
  String get syncRefresh => 'Vernieuwen';

  @override
  String get syncWaitingForIncoming => 'Wachten op inkomende sync';

  @override
  String get syncWaitingSubtitle =>
      'Een ander apparaat kan een sync met jou starten';

  @override
  String get syncRequestSent => 'Wachten tot het andere apparaat accepteert…';

  @override
  String syncConfirmMessage(String deviceName) {
    return 'Synchroniseren met $deviceName?';
  }

  @override
  String get syncAcceptTitle => 'Inkomend synchronisatieverzoek';

  @override
  String syncAcceptMessage(String deviceName) {
    return '$deviceName wil synchroniseren met jou.';
  }

  @override
  String syncAcceptHardSyncWarning(String deviceName) {
    return '$deviceName wil dit apparaat overschrijven. Inhoud hier die $deviceName niet heeft, wordt permanent verwijderd, en je studievoortgang, statistieken en instellingen worden vervangen door die van $deviceName.';
  }

  @override
  String get syncAccept => 'Accepteren';

  @override
  String get syncReject => 'Weigeren';

  @override
  String get syncInProgress => 'Synchroniseren…';

  @override
  String get syncComplete => 'Synchronisatie voltooid';

  @override
  String get syncAlreadyUpToDate => 'Alles is al up-to-date.';

  @override
  String get syncFailed => 'Synchronisatie mislukt';

  @override
  String get syncSyncAgain => 'Opnieuw synchroniseren';

  @override
  String syncResultFolders(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count mappen toegevoegd',
      one: '1 map toegevoegd',
    );
    return '$_temp0';
  }

  @override
  String syncResultQuizzes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count quizzen toegevoegd',
      one: '1 quiz toegevoegd',
    );
    return '$_temp0';
  }

  @override
  String syncResultQuestions(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count vragen toegevoegd',
      one: '1 vraag toegevoegd',
    );
    return '$_temp0';
  }

  @override
  String syncResultFoldersUpdated(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count mappen bijgewerkt',
      one: '1 map bijgewerkt',
    );
    return '$_temp0';
  }

  @override
  String syncResultQuizzesUpdated(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count quizzen bijgewerkt',
      one: '1 quiz bijgewerkt',
    );
    return '$_temp0';
  }

  @override
  String syncResultQuestionsUpdated(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count vragen bijgewerkt',
      one: '1 vraag bijgewerkt',
    );
    return '$_temp0';
  }

  @override
  String syncResultSrs(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count SRS-invoeren bijgewerkt',
      one: '1 SRS-invoer bijgewerkt',
    );
    return '$_temp0';
  }

  @override
  String get syncPermissionTitle => 'Netwerktoestemming vereist';

  @override
  String get syncPermissionRationale =>
      'Om apparaten op je netwerk te ontdekken heeft Leerlus de toestemming \'Nabijgelegen Wi-Fi-apparaten\' nodig.';

  @override
  String get syncPermissionGrantButton => 'Toestemming geven';

  @override
  String get syncPermissionPermanentlyDenied =>
      'Toestemming is permanent geweigerd. Schakel deze in via de app-instellingen.';

  @override
  String get syncOpenSettings => 'Instellingen openen';

  @override
  String get syncTroubleshootingTitle => 'Problemen?';

  @override
  String get syncFirewallHint =>
      'De Windows-firewall blokkeert mogelijk het netwerkverkeer. Sta Leerlus toe via de firewall wanneer hierom gevraagd wordt, of ga naar Windows Beveiliging → Firewall- en netwerkbeveiliging → Een app toestaan via de firewall.';

  @override
  String get syncSetupFailed => 'Kon synchronisatie niet starten';

  @override
  String get syncHardSyncLabel => 'Ander apparaat overschrijven';

  @override
  String get syncHardSyncWarning =>
      'Inhoud op het andere apparaat die niet op dit apparaat staat, wordt permanent verwijderd.';

  @override
  String syncOverrideTitle(String deviceName) {
    return '$deviceName overschrijven?';
  }

  @override
  String syncOverrideConfirm(String deviceName) {
    return 'Alle inhoud op $deviceName die niet op dit apparaat staat, wordt permanent verwijderd. Dit kan niet ongedaan worden gemaakt.';
  }

  @override
  String get syncOverride => 'Overschrijven';

  @override
  String syncHardSyncComplete(String deviceName) {
    return 'Harde sync voltooid, $deviceName is overschreven.';
  }

  @override
  String syncResultFoldersDeleted(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count mappen verwijderd',
      one: '1 map verwijderd',
    );
    return '$_temp0';
  }

  @override
  String syncResultQuizzesDeleted(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count quizzen verwijderd',
      one: '1 quiz verwijderd',
    );
    return '$_temp0';
  }

  @override
  String syncResultQuestionsDeleted(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count vragen verwijderd',
      one: '1 vraag verwijderd',
    );
    return '$_temp0';
  }

  @override
  String syncResultFavoritesRemoved(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count favorieten verwijderd',
      one: '1 favoriet verwijderd',
    );
    return '$_temp0';
  }

  @override
  String syncResultImagesFailed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count afbeeldingen konden niet worden gesynchroniseerd',
      one: '1 afbeelding kon niet worden gesynchroniseerd',
    );
    return '$_temp0';
  }

  @override
  String get settingsQuickReviewSize => 'Grootte korte sessie';

  @override
  String get settingsQuickReviewSizeDesc =>
      'Hoeveel vragen een korte sessie bevat.';

  @override
  String get settingsQuickReviewSizeUnlimited => 'Onbeperkt';

  @override
  String get settingsNewCardLimitToggle => 'Nieuwe vragen beperken';

  @override
  String get settingsNewCardLimitToggleDesc =>
      'Nieuwe vragen wachten in een wachtrij';

  @override
  String get settingsNewCardLimit => 'Nieuwe vragen per dag';

  @override
  String get settingsNewCardLimitDesc =>
      'Maximaal aantal nieuwe vragen per dag en ongeoefend tegelijk.';

  @override
  String srsNewQueued(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count nieuwe vragen in de wachtrij',
      one: '1 nieuwe vraag in de wachtrij',
    );
    return '$_temp0';
  }

  @override
  String srsReleaseBatch(int count) {
    return '$count vrijgeven';
  }

  @override
  String srsQueuedTag(int count) {
    return '$count in wachtrij';
  }

  @override
  String get settingsSessionProgress => 'Sessievoortgang';

  @override
  String get settingsSessionProgressSubtitle =>
      'Hoe voortgang door een sessie wordt getoond';

  @override
  String get settingsSessionProgressBar => 'Balk';

  @override
  String get settingsSessionProgressNumber => 'Cijfer';

  @override
  String get settingsSessionProgressNone => 'Geen';

  @override
  String get settingsDefaultQuizLanguage => 'Standaard quiztaal';

  @override
  String get settingsDefaultQuizLanguageNone => 'Geen (niet instellen)';

  @override
  String get syncThisDevice => 'Dit apparaat';

  @override
  String syncDiscoverableAs(String name) {
    return 'Zichtbaar als: $name';
  }

  @override
  String get occlusionSectionTitle => 'Afbeelding Verbergen';

  @override
  String get occlusionFirstVariantOnly =>
      'Verbergen geldt alleen voor de eerste afbeelding van een kant. Wordt een van de andere afbeeldingen gekozen, dan wordt die zonder verborgen gebieden getoond.';

  @override
  String get defineOcclusionAreas => 'Gebieden definiëren';

  @override
  String get editOcclusionAreas => 'Gebieden bewerken';

  @override
  String occlusionSummary(int hidden, int highlight) {
    return '$hidden verborgen, $highlight gemarkeerd ✓';
  }

  @override
  String get occlusionHideMode => 'Verbergen';

  @override
  String get occlusionHighlightMode => 'Markeren';

  @override
  String get occlusionClear => 'Verwijderen';

  @override
  String get occlusionClearAll => 'Alles wissen';

  @override
  String occlusionImagesCount(int setCount, int totalCount) {
    return '$setCount/$totalCount afbeeldingen hebben occlusie';
  }

  @override
  String get occlusionTypeChangeTitle => 'Occlusiedata gaat verloren';

  @override
  String occlusionTypeChangeContent(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count afbeeldingen hebben occlusiegebieden die',
      one: '1 afbeelding heeft occlusiegebieden die',
    );
    return '$_temp0 worden verwijderd bij het wisselen van vraagtype.';
  }

  @override
  String get occlusionTypeChangeContinue => 'Toch wisselen';

  @override
  String get contentLibraryTitle => 'Contentbibliotheek';

  @override
  String get contentLibrarySubtitle =>
      'Beheer afbeeldingen, audio en video op dit apparaat';

  @override
  String get contentLibraryEmpty => 'Geen content gevonden';

  @override
  String get contentNotUsed => 'Niet gebruikt';

  @override
  String get contentDeleteUnused => 'Verwijder ongebruikte';

  @override
  String contentDeleteUnusedConfirm(int count) {
    return 'Verwijder $count ongebruikt(e) bestand(en)? Dit kan niet ongedaan worden gemaakt.';
  }

  @override
  String contentDeleteUnusedSuccess(int count) {
    return '$count bestand(en) verwijderd';
  }

  @override
  String get contentUpload => 'Bestand toevoegen';

  @override
  String get contentUploadSuccess => 'Toegevoegd aan bibliotheek';

  @override
  String get contentUsedByTitle => 'Contentgebruik';

  @override
  String get contentSearchHint => 'Zoek bestanden…';

  @override
  String get contentFilterImages => 'Afbeeldingen';

  @override
  String get contentFilterAudio => 'Audio';

  @override
  String get contentFilterVideo => 'Video';

  @override
  String deleteOrphanImages(int count) {
    return 'Verwijder ook $count ongebruikte afbeelding(en)';
  }

  @override
  String get saveOrphanImagesTitle => 'Ongebruikte afbeeldingen verwijderen?';

  @override
  String get saveOrphanImagesContent =>
      'De opgeslagen wijzigingen hebben afbeeldingen verwijderd die nergens anders worden gebruikt.';

  @override
  String get statsTitle => 'Statistieken';

  @override
  String get statsToday => 'Vandaag';

  @override
  String get statsAllTime => 'Totaal';

  @override
  String get statsTotalAnswered => 'Vragen beantwoord';

  @override
  String get statsTotalSessions => 'Sessies voltooid';

  @override
  String get statsAccuracy => 'Nauwkeurigheid';

  @override
  String get statsBestDay => 'Beste dag';

  @override
  String get statsActivity => 'Activiteit';

  @override
  String get statsLibrary => 'Bibliotheek';

  @override
  String get statsEnrolledQuestions => 'Vragen in SRS';

  @override
  String get statsTotalQuestions => 'Totaal aantal vragen';

  @override
  String get statsRange7Days => '7 dagen';

  @override
  String get statsRange3Months => '3 maanden';

  @override
  String get statsRange1Year => '1 jaar';

  @override
  String get statsRangeAllTime => 'Alles';

  @override
  String get statsAnswerTypes => 'Per antwoordtype';

  @override
  String get statsSrs => 'SRS kwaliteit';

  @override
  String get statsFunFacts => 'Weetjes';

  @override
  String get statsMostActiveDay => 'Meest actieve dag';

  @override
  String get statsUniqueQuestions => 'Unieke vragen geoefend';

  @override
  String get statsPerfectSessions => 'Perfecte sessies';

  @override
  String get statsNoData =>
      'Nog geen activiteit. Start een quiz om je statistieken te zien!';

  @override
  String get syncResultSettingsUpdated => 'Instellingen gesynchroniseerd';

  @override
  String get syncResultStatisticsUpdated => 'Statistieken gesynchroniseerd';

  @override
  String get attachmentsTooltip => 'Media toevoegen';

  @override
  String get attachmentsAddImage => 'Afbeelding toevoegen';

  @override
  String get attachmentsAddAudio => 'Audiofragment toevoegen';

  @override
  String get attachmentsAddVideo => 'Video toevoegen';

  @override
  String get attachmentsReplaceImage => 'Vervangen door afbeelding';

  @override
  String get attachmentsReplaceAudio => 'Vervangen door audiofragment';

  @override
  String get attachmentsReplaceVideo => 'Vervangen door video';

  @override
  String get attachmentsNewImage => 'Nieuwe afbeelding…';

  @override
  String get attachmentsExistingImage => 'Bestaande afbeelding…';

  @override
  String get attachmentsNewAudio => 'Nieuw audiofragment…';

  @override
  String get attachmentsExistingAudio => 'Bestaand audiofragment…';

  @override
  String get attachmentsNewVideo => 'Nieuwe video…';

  @override
  String get attachmentsExistingVideo => 'Bestaande video…';

  @override
  String attachmentsManage(int count) {
    return 'Bijlagen beheren ($count)';
  }

  @override
  String get attachmentsView => 'Bekijken';

  @override
  String get attachmentsRemove => 'Verwijderen';

  @override
  String get attachmentsRemoveTooltip => 'Bijlage verwijderen';

  @override
  String get attachmentsRandomizedHint =>
      'Elke keer dat deze vraag verschijnt wordt er willekeurig één bijlage gekozen. Voeg er meerdere van hetzelfde onderwerp toe, zodat studenten het concept leren en niet één specifieke afbeelding of fragment.';

  @override
  String get attachmentsLargeFileTitle => 'Groot bestand';

  @override
  String attachmentsLargeFileContent(String name, String size) {
    return '\"$name\" is $size MB. Grote bijlagen vertragen het synchroniseren en maken .lus-exports veel groter. Toch toevoegen?';
  }

  @override
  String get attachmentsAttachAnyway => 'Toch toevoegen';

  @override
  String get mediaPlay => 'Afspelen';

  @override
  String get mediaPause => 'Pauzeren';

  @override
  String get mediaReplay => 'Opnieuw afspelen';

  @override
  String get close => 'Sluiten';

  @override
  String get flashcardFront => 'Voorkant';

  @override
  String get flashcardBack => 'Achterkant';

  @override
  String get flashcardCorrect => 'Goed';

  @override
  String get flashcardIncorrect => 'Fout';

  @override
  String get flashcardFlip => 'Kaart omdraaien';

  @override
  String get imageClickNoImage => 'Deze vraag heeft geen afbeelding';

  @override
  String get imagePickerNew => 'Nieuwe afbeelding';

  @override
  String get imagePickerExisting => 'Bestaande afbeelding';

  @override
  String get typedAnswerLabel => 'Jouw antwoord';

  @override
  String typedCorrectAnswer(String answers) {
    return 'Juiste antwoord: $answers';
  }

  @override
  String quizQuestionCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count vragen',
      one: '1 vraag',
    );
    return '$_temp0';
  }

  @override
  String folderSubfolderCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count mappen',
      one: '1 map',
    );
    return '$_temp0';
  }

  @override
  String folderQuizCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count quizzen',
      one: '1 quiz',
    );
    return '$_temp0';
  }

  @override
  String get folderEmpty => 'Leeg';

  @override
  String mediaBrowserTitle(String kind) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'audio': 'Bestaand audiofragment kiezen',
      'video': 'Bestaande video kiezen',
      'other': 'Bestaande afbeelding kiezen',
    });
    return '$_temp0';
  }

  @override
  String mediaBrowserSearchHint(String kind) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'audio': 'Audiofragmenten zoeken...',
      'video': 'Video\'s zoeken...',
      'other': 'Afbeeldingen zoeken...',
    });
    return '$_temp0';
  }

  @override
  String mediaBrowserEmpty(String kind) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'audio': 'Geen audiofragmenten gevonden',
      'video': 'Geen video\'s gevonden',
      'other': 'Geen afbeeldingen gevonden',
    });
    return '$_temp0';
  }

  @override
  String mediaBrowserNoResults(String query) {
    return 'Geen resultaten voor \"$query\"';
  }

  @override
  String get selectorTapFirstCorner => 'Klik om de eerste hoek te plaatsen';

  @override
  String get selectorTapOppositeCorner =>
      'Klik om de tegenoverliggende hoek te plaatsen';

  @override
  String selectorKeepAddingPoints(int count) {
    return 'Blijf klikken om punten toe te voegen ($count/3, minimaal 3 om te sluiten)';
  }

  @override
  String get selectorClosePolygon =>
      'Klik  bij ● om de veelhoek te sluiten, of voeg meer punten toe';

  @override
  String get selectorPolygon => 'Veelhoek';

  @override
  String get selectorRectangle => 'Rechthoek';

  @override
  String get selectorComplete => 'Voltooien';

  @override
  String get areaSelectorTitle => 'Klikgebieden selecteren';

  @override
  String get areaSelectorStartPolygon =>
      'Klik ergens om een veelhoek te beginnen';

  @override
  String get areaSelectorShapeSelected =>
      'Vorm geselecteerd. Klik op Verwijderen om hem te verwijderen, of klik ernaast om de selectie op te heffen';

  @override
  String get areaSelectorSelectOrStart =>
      'Klik op een vorm om hem te selecteren, of klik op een lege plek om een nieuwe veelhoek te beginnen';

  @override
  String get areaSelectorDiscardMessage =>
      'Je wijzigingen aan de klikgebieden gaan verloren.';

  @override
  String get occlusionTitle => 'Occlusiegebieden';

  @override
  String get occlusionStartHidden =>
      'Klik ergens om een verborgen gebied te beginnen';

  @override
  String get occlusionShapeSelected =>
      'Vorm geselecteerd. Klik op Verwijderen om hem te verwijderen';

  @override
  String get occlusionSelectOrDraw =>
      'Klik op een vorm om hem te selecteren, of klik op een lege plek om een nieuwe te tekenen';

  @override
  String get occlusionHighlightFirstCorner =>
      'Klik om de eerste hoek van een markering te plaatsen';

  @override
  String get occlusionClearDialogTitle => 'Alle occlusies wissen?';

  @override
  String occlusionClearDialogBodyNamed(String label) {
    return 'Alle verborgen gebieden en markeringen op \"$label\" worden verwijderd. Andere afbeeldingen blijven ongewijzigd.';
  }

  @override
  String get occlusionClearDialogBody =>
      'Alle verborgen gebieden en markeringen op deze afbeelding worden verwijderd.';

  @override
  String get occlusionClearConfirm => 'Wissen';

  @override
  String get occlusionClearTooltip =>
      'Alle occlusies op deze afbeelding wissen';

  @override
  String get occlusionDiscardMessage =>
      'Je wijzigingen aan de occlusiegebieden gaan verloren.';

  @override
  String get occlusionShapeRect => 'Rechthoek';

  @override
  String get occlusionShapeCircle => 'Cirkel';

  @override
  String get occlusionImageLabel => 'Afbeelding';

  @override
  String occlusionImageLabelNumbered(int number) {
    return 'Afbeelding $number';
  }

  @override
  String get streakReminderBody =>
      'Vergeet niet te studeren. Houd je streak in leven!';

  @override
  String get notificationChannelName => 'Dagelijkse herinnering';

  @override
  String get notificationChannelDescription =>
      'Dagelijkse herinnering om je studiestreak te bewaren';

  @override
  String get exportShareSubject => 'Leerlus-export';

  @override
  String get exportFolderShareSubject => 'Leerlus-mapexport';

  @override
  String get exportQuizShareSubject => 'Leerlus-quizexport';

  @override
  String syncProgressConnecting(String deviceName) {
    return 'Verbinden met $deviceName…';
  }

  @override
  String get syncProgressReadingInventory =>
      'Data van het andere apparaat lezen…';

  @override
  String get syncProgressSending => 'Lokale inhoud versturen…';

  @override
  String syncProgressRemoving(String deviceName) {
    return 'Inhoud verwijderen van $deviceName…';
  }

  @override
  String get syncProgressFetching => 'Inhoud van het andere apparaat ophalen…';

  @override
  String get syncProgressDownloadingImages => 'Afbeeldingen downloaden…';

  @override
  String get syncProgressImporting => 'Inhoud importeren…';

  @override
  String get syncProgressComplete => 'Synchronisatie voltooid!';

  @override
  String get syncErrorRejected => 'Synchronisatie geweigerd';

  @override
  String get syncErrorBusy =>
      'Het andere apparaat is al bezig met een synchronisatie. Probeer het zo opnieuw.';

  @override
  String syncErrorReadInventory(int statusCode) {
    return 'Kon de data van het andere apparaat niet lezen ($statusCode)';
  }

  @override
  String syncErrorRemoteImport(int statusCode) {
    return 'Het andere apparaat kon de inhoud niet importeren ($statusCode)';
  }

  @override
  String syncErrorHardDelete(int statusCode) {
    return 'Verwijderen op het andere apparaat mislukt ($statusCode)';
  }

  @override
  String syncErrorFetch(int statusCode) {
    return 'Kon inhoud van het andere apparaat niet ophalen ($statusCode)';
  }

  @override
  String get syncErrorTimeout =>
      'Verbinding verlopen. Zorg dat beide apparaten op hetzelfde netwerk zitten en probeer het opnieuw.';

  @override
  String get srsAlgoChoice => 'Planningsalgoritme';

  @override
  String get srsAlgoSm2 => 'SM-2';

  @override
  String get srsAlgoFsrs => 'FSRS';

  @override
  String get srsAlgoInfoTooltip => 'Over de algoritmes';

  @override
  String get srsAlgoInfoTitle => 'SM-2 of FSRS?';

  @override
  String get srsAlgoInfoFsrs =>
      'Een modern algoritme dat bijhoudt hoe goed je elke vraag kent (de stabiliteit en moeilijkheid) en de volgende herhaling plant op het moment dat je die bijna vergeet. In grote vergelijkingen heeft het merkbaar minder herhalingen nodig dan SM-2 voor dezelfde kennis, en het gaat goed om met herhalingen die te laat of te vroeg zijn. Je stuurt het met één zinvolle knop: de gewenste retentie.\n\nNadelen: de intervallen zijn lastiger zelf te voorspellen, en het afstemmen op je eigen geheugen vraagt een lange herhalingsgeschiedenis plus het optimalisatiescript.';

  @override
  String get srsAlgoInfoSm2 =>
      'Het klassieke algoritme uit 1987, de basis van oudere Anki-versies. Elke vraag heeft een gemaksfactor die met je antwoorden groeit of krimpt, en elke regel is een schuifregelaar die je kunt begrijpen.\n\nNadelen: het leert weinig over elke afzonderlijke vraag, een paar foute antwoorden kunnen een vraag vastzetten op korte intervallen, en het vraagt meestal meer herhalingen voor dezelfde kennis.';

  @override
  String get srsAlgoInfoVerdict =>
      'Voor de meeste mensen is FSRS de betere keuze. SM-2 blijft beschikbaar voor wie liever eenvoudige, voorspelbare intervallen heeft. Overstappen op FSRS maakt eerst een back-up en houdt je huidige vervaldatums aan.';

  @override
  String get fsrsMaxIntervalNoLimit => 'Geen limiet';

  @override
  String get fsrsMaxIntervalDesc =>
      'Langste interval waarvoor een kaart ingepland kan worden. FSRS werkt het best zonder limiet: een limiet haalt vragen die je goed kent eerder terug dan nodig.';

  @override
  String get fsrsSwitchTitle => 'Overstappen op FSRS?';

  @override
  String get fsrsSwitchBody =>
      'Je voortgang blijft behouden: elke vraag houdt zijn datum, en FSRS neemt het over bij de volgende herhaling. Eerst wordt een back-up van je SRS-gegevens gemaakt, en je kunt altijd terug naar SM-2.';

  @override
  String get fsrsSwitchConfirm => 'Overstappen';

  @override
  String get fsrsRetention => 'Gewenste retentie';

  @override
  String get fsrsRetentionDesc =>
      'Hoe groot de kans moet zijn dat je een vraag nog weet als hij aan de beurt is. Hoger betekent meer herhalingen.';

  @override
  String get fsrsLearningSteps => 'Leerstappen (minuten)';

  @override
  String get fsrsLearningStepsDesc =>
      'Korte herhalingen voor een nieuwe vraag voordat die naar dagen gaat, bijvoorbeeld \"1, 10\".';

  @override
  String get fsrsRelearningSteps => 'Herleerstappen (minuten)';

  @override
  String get fsrsRelearningStepsDesc =>
      'Korte herhalingen nadat je een vraag vergeten bent.';

  @override
  String get fsrsStepsInvalid =>
      'Vul hele minuten in, gescheiden door komma\'s';

  @override
  String get fsrsParameters => 'Modelparameters';

  @override
  String get fsrsParametersDesc =>
      'Plak de 21 getallen uit de optimizer om FSRS af te stemmen op je eigen herhalingen. Laat leeg voor de standaardwaarden.';

  @override
  String get fsrsParametersDefault => 'Standaard';

  @override
  String get fsrsParametersCustom => 'Aangepast';

  @override
  String get fsrsParametersInvalid =>
      'Verwacht 21 getallen binnen het toegestane bereik';

  @override
  String get srsDataSectionTitle => 'Back-ups en herhaalgeschiedenis';

  @override
  String get srsDataSectionSubtitle =>
      'Maak een back-up van je bibliotheek en voortgang, of exporteer je antwoorden';

  @override
  String get srsBackupNow => 'Nu een back-up maken';

  @override
  String get srsBackupCreated => 'Back-up gemaakt';

  @override
  String srsBackupFailed(Object error) {
    return 'Back-up mislukt: $error';
  }

  @override
  String get srsBackupsEmpty => 'Nog geen back-ups';

  @override
  String get srsBackupReasonManual => 'Handmatige back-up';

  @override
  String get srsBackupReasonPreFsrs => 'Voor de overstap naar FSRS';

  @override
  String get srsBackupReasonPreRestore => 'Voor een herstel';

  @override
  String get srsBackupRestore => 'Herstellen';

  @override
  String get srsBackupRestoreTitle => 'Deze back-up herstellen?';

  @override
  String get srsBackupRestoreBody =>
      'Dit vervangt je mappen, quizzen, vragen, studievoortgang, statistieken en instellingen op dit apparaat door de back-up. Eerst wordt een back-up van de huidige stand gemaakt, zodat je terug kunt. Leerlus sluit om het herstellen af te ronden. Je andere apparaten synchroniseren hun nieuwere wijzigingen terug; wil je dat de herstelde stand wint, doe dan een harde sync vanaf dit apparaat.';

  @override
  String get srsBackupDeleteTitle => 'Deze back-up verwijderen?';

  @override
  String get backupSrsOnly => 'alleen SRS-gegevens';

  @override
  String backupContentsNote(int count) {
    return 'Een back-up bevat je mappen, quizzen, vragen, studievoortgang, herhaalgeschiedenis, statistieken en instellingen. Afbeeldingen en andere media zitten er niet in. De $count meest recente back-ups worden bewaard.';
  }

  @override
  String backupDetails(String reason, int count, String algorithm) {
    return '$reason · $count kaarten · $algorithm';
  }

  @override
  String get backupRestartTitle => 'Herstart om af te ronden';

  @override
  String get backupRestartBody =>
      'Leerlus sluit nu. Open de app opnieuw om het herstellen van de back-up af te ronden.';

  @override
  String get backupRestartClose => 'Leerlus sluiten';

  @override
  String get reviewHistoryExport => 'Herhaalgeschiedenis exporteren (CSV)';

  @override
  String reviewHistoryCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count antwoorden vastgelegd',
      one: '1 antwoord vastgelegd',
      zero: 'Nog geen antwoorden vastgelegd',
    );
    return '$_temp0';
  }

  @override
  String get reviewHistoryShareSubject => 'Leerlus herhaalgeschiedenis';

  @override
  String get statsMemory => 'Geheugen';

  @override
  String get statsTrueRetention => 'Onthouden bij herhalingen (30 dagen)';

  @override
  String get statsAvgRetrievability => 'Gemiddelde kans op onthouden nu';

  @override
  String get statsDueNextWeek => 'Aan de beurt in de komende 7 dagen';

  @override
  String statsDesiredRetention(String percent) {
    return 'Gewenste kennis: $percent';
  }

  @override
  String get settingsTypoTolerance => 'Typfouttolerantie';

  @override
  String get settingsTypoToleranceOff => 'Uit';

  @override
  String settingsTypoToleranceValue(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count tekens',
      one: '1 teken',
    );
    return '$_temp0';
  }

  @override
  String get settingsTypoToleranceDesc =>
      'Hoeveel tekens een getypt antwoord ernaast mag zitten. Je ziet de typfout en beslist zelf of hij goed telt.';

  @override
  String get typoDialogTitle => 'Typfout?';

  @override
  String get typoDialogBody => 'Je antwoord is goed, op een typfout na.';

  @override
  String get typoYouTyped => 'Jij typte';

  @override
  String get typoCorrection => 'Goed';

  @override
  String get typoMarkCorrect => 'Goed rekenen';

  @override
  String get typoMarkIncorrect => 'Fout rekenen';

  @override
  String get quizAllowTypos => 'Typfouten toestaan';

  @override
  String get quizAllowTyposDesc =>
      'Getypte antwoorden mogen afwijken volgens de typfouttolerantie in Instellingen. Zet uit voor antwoorden die exact moeten zijn.';

  @override
  String get mapBordersShow => 'Grenzen tonen';

  @override
  String get mapBordersHide => 'Grenzen verbergen';

  @override
  String get mapBackgroundOnline => 'Online kaart';

  @override
  String get mapBackgroundOffline => 'Offline kaart';

  @override
  String get settingsMapBackground => 'Kaartachtergrond';

  @override
  String get settingsMapBackgroundDesc =>
      'Online toont een gedetailleerde wegenkaart (OpenStreetMap); bekeken tegels blijven offline beschikbaar. Zonder verbinding wordt vanzelf de offline kaart getoond. Offline tekent de omtrekken met steden, wegen en rivieren.';

  @override
  String get mapOfflineNoConnection =>
      'Geen verbinding: de offline kaart wordt getoond';

  @override
  String get settingsMapBorders => 'Kaartgrenzen bij herhalen';

  @override
  String get settingsMapBordersDesc =>
      'Of kaartvragen bij gespreide herhaling de grenzen van gebieden tonen voordat je antwoordt.';

  @override
  String get mapBordersAlways => 'Altijd grenzen tonen';

  @override
  String get mapBordersNever => 'Nooit grenzen tonen';

  @override
  String get mapBordersMixed => 'Grenzen tot geleerd';

  @override
  String get mapBordersMixedDesc =>
      'Een kaartvraag leer je met grenzen. Zodra hij in herhaling is, begint hij opnieuw zonder.';

  @override
  String get settingsMapBorderMisses => 'Grenzen terug na';

  @override
  String settingsMapBorderMissesValue(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count fouten op rij',
      one: '1 fout',
    );
    return '$_temp0';
  }

  @override
  String get settingsMapBorderMissesDesc =>
      'Hoe vaak op rij Opnieuw zonder grenzen de grenzen van een kaartvraag terugbrengt.';

  @override
  String get undo => 'Ongedaan maken';

  @override
  String get srsUndo => 'Laatste antwoord ongedaan maken';

  @override
  String get srsSuspendCard => 'Kaart pauzeren';

  @override
  String get srsUnsuspendCard => 'Pauze opheffen';

  @override
  String get srsCardSuspended => 'Kaart gepauzeerd';

  @override
  String get srsEditQuestion => 'Vraag bewerken';

  @override
  String get srsResetLapses => 'Aantal keer vergeten wissen';

  @override
  String get srsProblemCardsTitle => 'Probleemkaarten';

  @override
  String get srsProblemCardsEmpty => 'Geen lastige of gepauzeerde kaarten.';

  @override
  String get srsLeechesSection => 'Lastige kaarten';

  @override
  String get srsLeechesHint =>
      'Kaarten die je steeds vergeet. Herformuleren of opsplitsen helpt meestal.';

  @override
  String get srsSuspendedSection => 'Gepauzeerd';

  @override
  String get srsSuspendedHint =>
      'Nooit aan de beurt tot je de pauze opheft. Hun planning blijft bewaard.';

  @override
  String get srsSuspendSelected => 'Pauzeren';

  @override
  String get srsUnsuspendSelected => 'Pauze opheffen';

  @override
  String srsNCardsSuspended(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count kaarten gepauzeerd',
      one: 'Kaart gepauzeerd',
    );
    return '$_temp0';
  }

  @override
  String srsNCardsUnsuspended(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Pauze van $count kaarten opgeheven',
      one: 'Pauze opgeheven',
    );
    return '$_temp0';
  }

  @override
  String srsNLapsesReset(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Aantal keer vergeten gewist voor $count kaarten',
      one: 'Aantal keer vergeten gewist',
    );
    return '$_temp0';
  }

  @override
  String get srsLeechTag => 'lastig';

  @override
  String srsLapseCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count keer vergeten',
      one: '1 keer vergeten',
    );
    return '$_temp0';
  }

  @override
  String srsLeechCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count lastige kaarten',
      one: '1 lastige kaart',
    );
    return '$_temp0';
  }

  @override
  String srsSuspendedCount(int count) {
    return '$count gepauzeerd';
  }

  @override
  String get settingsLeechThreshold => 'Lastig na';

  @override
  String get settingsLeechThresholdOff => 'Uit';

  @override
  String settingsLeechThresholdValue(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count keer vergeten',
      one: '1 keer vergeten',
    );
    return '$_temp0';
  }

  @override
  String get settingsLeechThresholdDesc =>
      'Een kaart die je na het leren zo vaak vergeet, verschijnt onder Probleemkaarten in het herhalingsoverzicht.';

  @override
  String get statsForecastTitle => 'Komende herhalingen';

  @override
  String statsForecastTomorrow(int count) {
    return 'Morgen: $count';
  }

  @override
  String statsForecastWeek(int count) {
    return 'Komende 7 dagen: $count';
  }

  @override
  String statsForecastMonth(int count) {
    return 'Komende 30 dagen: $count';
  }

  @override
  String get settingsEffects => 'Effecten';

  @override
  String get effectsOff => 'Uit';

  @override
  String get effectsSubtle => 'Subtiel';

  @override
  String get effectsLively => 'Levendig';

  @override
  String get effectsFull => 'Volledig';

  @override
  String get effectsOffDesc => 'Geen animaties; schermen wisselen direct';

  @override
  String get effectsSubtleDesc =>
      'Confetti bij een goed antwoord en vloeiende overgangen';

  @override
  String get effectsLivelyDesc =>
      'Voegt een combometer en hoogtepunten na een sessie toe';

  @override
  String get effectsFullDesc =>
      'Voegt bliksem bij grote combo\'s, aanmoedigingen en trillingen toe';

  @override
  String get effectsInfoTitle => 'Effectniveaus';

  @override
  String get effectsInfoCumulative =>
      'Elk niveau bevat alles van het niveau erboven.';

  @override
  String comboSemantics(int count) {
    return '$count goed op rij';
  }

  @override
  String encourageCombo1(int count) {
    return '$count op rij!';
  }

  @override
  String encourageCombo2(int count) {
    return 'Je bent on fire! $count goed op rij';
  }

  @override
  String encourageCombo3(int count) {
    return 'Combo x$count, ga zo door!';
  }

  @override
  String encourageCombo4(int count) {
    return 'Niet te stoppen: $count achter elkaar!';
  }

  @override
  String get encourageComeback1 => 'Mooi herstel!';

  @override
  String get encourageComeback2 => 'Weer op koers!';

  @override
  String get encourageComeback3 => 'Zo mag ik het zien!';

  @override
  String get encourageHalfway1 => 'Halverwege!';

  @override
  String get encourageHalfway2 => 'De helft zit erop, dit lukt je!';

  @override
  String encourageSteady1(int count) {
    return '$count gedaan, ga zo door!';
  }

  @override
  String encourageSteady2(int count) {
    return '$count beantwoord. Goed gefocust!';
  }

  @override
  String get encourageOneMore1 => 'Nog één te gaan!';

  @override
  String get encourageOneMore2 => 'Nog één vraag!';

  @override
  String get sessionHighlightsTitle => 'Hoogtepunten';

  @override
  String get highlightPerfect => 'Foutloos';

  @override
  String highlightCombo(int count) {
    return 'Combo x$count';
  }

  @override
  String highlightNewLearned(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count nieuwe kaarten geleerd',
      one: '1 nieuwe kaart geleerd',
    );
    return '$_temp0';
  }

  @override
  String highlightPromoted(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count kaarten gepromoveerd',
      one: '1 kaart gepromoveerd',
    );
    return '$_temp0';
  }

  @override
  String highlightRestingLong(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count kaarten een maand of langer met rust',
      one: '1 kaart een maand of langer met rust',
    );
    return '$_temp0';
  }

  @override
  String get highlightComeback => 'Comeback';

  @override
  String get highlightSpeedy => 'Snelle denker';

  @override
  String highlightMarathon(int count) {
    return 'Marathon: $count antwoorden';
  }

  @override
  String funFactFastest(String seconds) {
    return 'Je snelste antwoord duurde $seconds s';
  }

  @override
  String funFactAllTime(String count) {
    return 'Daarmee sta je op $count antwoorden in totaal';
  }

  @override
  String funFactAboveAverage(int mine, int average) {
    return '$mine% goed, boven je recente gemiddelde van $average%';
  }

  @override
  String funFactStudyTime(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Je hebt $count minuten gestudeerd',
      one: 'Je hebt 1 minuut gestudeerd',
    );
    return '$_temp0';
  }
}
