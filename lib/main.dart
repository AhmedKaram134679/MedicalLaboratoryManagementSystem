import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:window_manager/window_manager.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:provider/provider.dart';
import 'core/theme/app_theme.dart';
import 'providers/app_provider.dart';
import 'services/automation_service.dart';
import 'services/database_service.dart';
import 'services/app_log.dart';
import 'services/audit_service.dart';
import 'services/password_hasher.dart';
import 'utils/service_localization.dart';
import 'ui/screens/login_screen.dart';
import 'ui/screens/main_layout.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'core/localization/app_localizations.dart';

final GlobalKey<NavigatorState> appNavigatorKey = GlobalKey<NavigatorState>();
final GlobalKey<ScaffoldMessengerState> appMessengerKey = GlobalKey<ScaffoldMessengerState>();

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  AuditService.navigatorKey = appNavigatorKey;
  AuditService.messengerKey = appMessengerKey;
  AutomationService.navigatorKey = appNavigatorKey;
  AutomationService.messengerKey = appMessengerKey;

  // Route all unhandled Flutter framework assertions directly to AppLog.error without suppression returns
  setupFlutterErrorHandling();

  // Initialize window manager
  await windowManager.ensureInitialized();

  if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
    // Initialize FFI for SQFlite on Desktop
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;

    WindowOptions windowOptions = const WindowOptions(
      size: Size(1280, 800),
      minimumSize: Size(800, 500),
      center: true,
      backgroundColor: Colors.transparent,
      skipTaskbar: false,
      titleBarStyle: TitleBarStyle.normal,
      title: "LabManagementSystem",
    );

    await windowManager.waitUntilReadyToShow(windowOptions, () async {
      await windowManager.setMinimumSize(const Size(800, 500));
      await windowManager.show();
      await windowManager.focus();
    });
  }
 
  // Pre-warm database in background
  DatabaseService().preWarm();

  // Setup database migration user confirmation dialog handler
  DatabaseService.setMigrationConfirmationHandler(promptMigrationConfirmation);

  // Read initial theme preference before runApp to eliminate first-frame theme flash
  final initialThemeMode = await AppProvider.loadInitialThemeMode();

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(
          create: (_) => AppProvider(initialThemeMode: initialThemeMode),
        ),
      ],
      child: const MyApp(),
    ),
  );

  // Defer non-critical startup tasks until after the immediate UI is ready
  WidgetsBinding.instance.addPostFrameCallback((_) {
    unawaited(
      PasswordHasher.initializeCalibratedIterations().catchError((Object e, StackTrace stack) {
        AppLog.warning('[Startup] PBKDF2 iteration calibration skipped due to error: $e');
        return PasswordHasher.hashIterations;
      }),
    );
  });

  Future.delayed(const Duration(milliseconds: 500), () {
    AutomationService().start();
    if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
      windowManager.maximize();
    }
  });
}

/// Awaits a mounted UI [BuildContext] via [Completer] + [WidgetsBinding.instance.addPostFrameCallback]
/// when the navigator is not yet ready, prompts the user for database migration confirmation
/// without auto-approving or auto-rejecting, and records the decision in [AppLog] and [AuditService].
Future<bool> promptMigrationConfirmation(
  int oldVersion,
  int newVersion, {
  GlobalKey<NavigatorState>? navigatorKey,
}) async {
  final navKey = navigatorKey ?? appNavigatorKey;

  BuildContext? navContext = navKey.currentContext;
  if (navContext == null || !navContext.mounted) {
    final completer = Completer<BuildContext>();

    void checkReady(Duration _) {
      if (completer.isCompleted) return;
      final ctx = navKey.currentContext;
      if (ctx != null && ctx.mounted) {
        completer.complete(ctx);
      } else {
        WidgetsBinding.instance.addPostFrameCallback(checkReady);
      }
    }

    WidgetsBinding.instance.addPostFrameCallback(checkReady);
    navContext = await completer.future;
  }

  if (!navContext.mounted) {
    AppLog.warning(
      '[DatabaseMigration] Navigator context unmounted before migration dialog (v$oldVersion -> v$newVersion).',
    );
    return false;
  }

  final l10n = AppLocalizations.of(navContext);
  final bool? confirmed = await showDialog<bool>(
    context: navContext,
    barrierDismissible: false,
    builder: (ctx) => AlertDialog(
      title: Row(
        children: [
          Icon(Icons.system_update_alt, color: Theme.of(ctx).colorScheme.primary),
          const SizedBox(width: 8),
          Text(l10n?.databaseUpgradeRequired ?? 'Database Upgrade Required'),
        ],
      ),
      content: Text(
        l10n?.databaseUpgradePrompt(oldVersion, newVersion) ??
            'A newer application version requires upgrading the database schema from v$oldVersion to v$newVersion.\n'
            'An automatic backup will be created before proceeding.\n\n'
            'Do you want to proceed and upgrade the database now?',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: Text(l10n?.cancel ?? 'Cancel'),
        ),
        ElevatedButton(
          onPressed: () => Navigator.of(ctx).pop(true),
          child: Text(l10n?.continueUpgrade ?? 'Continue Upgrade'),
        ),
      ],
    ),
  );

  final bool decision = confirmed ?? false;
  final String decisionText = decision ? 'APPROVED' : 'REJECTED';
  AppLog.info(
    '[DatabaseMigration] User migration confirmation decision (v$oldVersion -> v$newVersion): $decisionText',
  );

  // Schedule audit log entry asynchronously so it never deadlocks an in-progress onUpgrade transaction
  unawaited(
    Future<void>.delayed(const Duration(milliseconds: 300), () async {
      try {
        await AuditService().logAction(
          action: AuditActionCode.dbMigrationDecision,
          actionCode: AuditActionCode.dbMigrationDecision,
          params: {
            'oldVersion': oldVersion,
            'newVersion': newVersion,
            'decision': decisionText,
          },
          dataType: 'DatabaseMigration',
          userName: 'System',
        );
      } catch (e) {
        AppLog.warning('[DatabaseMigration] Deferred audit log for migration decision failed: $e');
      }
    }),
  );

  return decision;
}

/// Installs the global Flutter framework error handler, routing all assertion
/// and framework exceptions directly to [AppLog.error] without string suppression returns.
void setupFlutterErrorHandling() {
  final originalOnError = FlutterError.onError;
  FlutterError.onError = (FlutterErrorDetails details) {
    AppLog.error('[FlutterError]: ${details.exceptionAsString()}', details.exception, details.stack);
    if (originalOnError != null) {
      originalOnError(details);
    } else {
      FlutterError.presentError(details);
    }
  };
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = Provider.of<AppProvider>(context);

    return MaterialApp(
      scaffoldMessengerKey: appMessengerKey,
      navigatorKey: appNavigatorKey,
      title: 'LabManagementSystem',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: provider.themeMode,
      locale: provider.locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: provider.currentUser != null
          ? const MainLayout()
          : const LoginScreen(),
    );
  }
}
