import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:leerlus/l10n/app_localizations.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:leerlus/data/database/app_database.dart';
import 'package:leerlus/models/user_question_data.dart';
import 'package:leerlus/screens/home_screen.dart';
import 'package:leerlus/services/favorites_service.dart' show FavoritesService;
import 'package:leerlus/services/notification_service.dart';
import 'package:leerlus/services/question_service.dart' show QuestionService;
import 'package:leerlus/services/settings_service.dart';
import 'package:leerlus/services/srs_service.dart' show SrsService;
import 'package:leerlus/services/statistics_service.dart';
import 'package:leerlus/services/streak_service.dart';
import 'package:leerlus/utils/app_backup.dart';
import 'package:leerlus/utils/app_storage.dart';
import 'package:leerlus/utils/hive_safe_open.dart';
import 'package:leerlus/utils/image_storage.dart';
import 'package:leerlus/utils/media_migration.dart';
import 'package:leerlus/utils/app_theme.dart';
import 'package:media_kit/media_kit.dart';
import 'package:path/path.dart' as p;

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // The layouts are built for portrait only; no-op on desktop.
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  // Sets up the native audio/video backend used by attachment playback.
  MediaKit.ensureInitialized();

  final storageDir = await getAppStorageDir();
  // A restore chosen in Settings swaps the files in before anything opens them.
  AppBackup.storagePath = storageDir.path;
  await AppBackup.applyPendingRestore();
  Hive.init(storageDir.path);
  hiveHomePath = storageDir.path;
  Hive.registerAdapter(UserQuestionDataAdapter());

  final db = AppDatabase();

  // Resolve the content folder before anything renders: imageProviderFor is
  // synchronous, and QuestionService loads media references immediately below.
  await initContentDir();
  await MediaMigration.run(db);
  // Nothing may sit under a folder that no longer exists, or it is unreachable.
  await db.rescueOrphans();

  final srsService = SrsService();
  final questionService = QuestionService();
  final favoritesService = FavoritesService();
  final settingsService = SettingsService();
  final notificationService = NotificationService();
  final streakService = StreakService();

  // Settings first: SRS enrollment reads the new-question limit. Every install
  // that ever launched has a settings box, so its absence means a first run.
  await settingsService.init(
      firstRun: !File(p.join(storageDir.path, 'settings.hive')).existsSync());
  await srsService.init();
  await questionService.init(db);
  // Back-fill SRS enrollment for questions added to already-enabled quizzes.
  await srsService.reconcileQuizEnrollment();
  // Daily top-up of the new-question queue.
  await srsService.releaseNewCards();
  await favoritesService.init();
  await notificationService.init();
  await streakService.init();
  await StatisticsService().init();

  // Reconcile the streak from real practice history on launch: self-heals the
  // stored count and flags a one-time notice if the streak has just lapsed.
  await streakService.reconcileOnOpen(StatisticsService().getActiveDays());

  // Restore scheduled reminder after app restart.
  await streakService.refreshReminder();

  runApp(Leerlus(db: db));
}

class Leerlus extends StatefulWidget {
  final AppDatabase db;
  const Leerlus({super.key, required this.db});

  @override
  State<Leerlus> createState() => _LeerlusState();
}

class _LeerlusState extends State<Leerlus> {
  final SettingsService _settings = SettingsService();
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();
  // Built once so a rebuild (locale or theme change) does not recreate them.
  final ThemeData _lightTheme = buildLightTheme();
  final ThemeData _darkTheme = buildDarkTheme();

  @override
  void initState() {
    super.initState();
    _settings.localeNotifier.addListener(_onLocaleChanged);
    _settings.themeModeNotifier.addListener(_onThemeModeChanged);
    HardwareKeyboard.instance.addHandler(_handleKeyEvent);
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybeShowStreakLapse());
  }

  /// Shows a one-time notice when the streak lapsed while the app was closed,
  /// so the user learns their streak ended on open rather than mid-quiz.
  void _maybeShowStreakLapse() {
    final ended = StreakService().pendingLapseNotice;
    if (ended == null) return;
    StreakService().pendingLapseNotice = null;
    final ctx = _navigatorKey.currentContext;
    if (ctx == null) return;
    final l10n = AppLocalizations.of(ctx);
    showDialog(
      context: ctx,
      builder: (dialogCtx) => AlertDialog(
        title: Text(l10n.streakLostTitle),
        content: Text(l10n.streakLostBody(ended)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(),
            child: Text(l10n.streakLostDismiss),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _settings.localeNotifier.removeListener(_onLocaleChanged);
    _settings.themeModeNotifier.removeListener(_onThemeModeChanged);
    HardwareKeyboard.instance.removeHandler(_handleKeyEvent);
    super.dispose();
  }

  bool _handleKeyEvent(KeyEvent event) {
    if (event is KeyDownEvent &&
        event.logicalKey == LogicalKeyboardKey.escape) {
      _navigatorKey.currentState?.maybePop();
    }
    return false;
  }

  void _onLocaleChanged() => setState(() {});

  void _onThemeModeChanged() => setState(() {});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: _navigatorKey,
      debugShowCheckedModeBanner: false,
      title: 'Leerlus',
      locale: _settings.localeNotifier.value,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      theme: _lightTheme,
      darkTheme: _darkTheme,
      themeMode: _settings.themeModeNotifier.value,
      home: HomeScreen(db: widget.db),
    );
  }
}
