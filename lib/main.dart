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
  // Native audio/video backend.
  MediaKit.ensureInitialized();

  final storageDir = await getAppStorageDir();
  // Must run before the database or any Hive box opens.
  AppBackup.storagePath = storageDir.path;
  await AppBackup.applyPendingRestore();
  Hive.init(storageDir.path);
  hiveHomePath = storageDir.path;
  Hive.registerAdapter(UserQuestionDataAdapter());

  final db = AppDatabase();

  // Before anything renders: imageProviderFor is synchronous.
  await initContentDir();
  await MediaMigration.run(db);
  // Items under a missing folder would be unreachable.
  await db.rescueOrphans();

  final srsService = SrsService();
  final questionService = QuestionService();
  final favoritesService = FavoritesService();
  final settingsService = SettingsService();
  final notificationService = NotificationService();
  final streakService = StreakService();

  // Before SRS, whose enrollment reads the new-question limit. No settings box
  // on disk means a first run.
  await settingsService.init(
      firstRun: !File(p.join(storageDir.path, 'settings.hive')).existsSync());
  await srsService.init();
  await questionService.init(db);
  await srsService.reconcileQuizEnrollment();
  await srsService.releaseNewCards();
  await favoritesService.init();
  await notificationService.init();
  await streakService.init();
  await StatisticsService().init();

  await streakService.reconcileOnOpen(StatisticsService().getActiveDays());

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
  // Built once, so a locale or theme change does not recreate them.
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
