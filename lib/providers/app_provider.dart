import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/user_model.dart';
import '../services/app_log.dart';
import '../services/database_service.dart';
import '../services/user_service.dart';

class AppProvider extends ChangeNotifier {
  ThemeMode _themeMode;
  Locale _locale;
  UserModel? _currentUser;
  bool _hasUnsavedChanges = false;
  final Completer<void> _sessionRestoreCompleter = Completer<void>();

  ThemeMode get themeMode => _themeMode;
  Locale get locale => _locale;
  UserModel? get currentUser => _currentUser;
  bool get isAdmin => _currentUser?.role == 'admin';
  bool get hasUnsavedChanges => _hasUnsavedChanges;
  Future<void> get sessionReady => _sessionRestoreCompleter.future;
  bool get isSessionRestored => _sessionRestoreCompleter.isCompleted;

  /// Reads the persisted theme preference prior to `runApp` to prevent a first-frame light-theme flash.
  static Future<ThemeMode> loadInitialThemeMode() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final isDark = prefs.getBool('isDark') ?? false;
      return isDark ? ThemeMode.dark : ThemeMode.light;
    } catch (e) {
      AppLog.debug('[AppProvider.loadInitialThemeMode] Falling back to light theme: $e');
      return ThemeMode.light;
    }
  }

  void setHasUnsavedChanges(bool value) {
    if (_hasUnsavedChanges != value) {
      _hasUnsavedChanges = value;
      notifyListeners();
    }
  }

  AppProvider({
    ThemeMode initialThemeMode = ThemeMode.light,
    Locale initialLocale = const Locale('ar'),
  })  : _themeMode = initialThemeMode,
        _locale = initialLocale {
    UserService.registerSessionRestorer(() => _sessionRestoreCompleter.future);
    _loadSettings();
  }

  void login(UserModel user) {
    _currentUser = user;
    UserService.setActiveSessionUserId(user.id);
    if (!_sessionRestoreCompleter.isCompleted) {
      _sessionRestoreCompleter.complete();
    }
    _saveSettings();
    notifyListeners();
  }

  void logout() {
    _currentUser = null;
    UserService.setActiveSessionUserId(null);
    if (!_sessionRestoreCompleter.isCompleted) {
      _sessionRestoreCompleter.complete();
    }
    _saveSettings();
    notifyListeners();
  }

  void toggleTheme() {
    _themeMode = _themeMode == ThemeMode.light
        ? ThemeMode.dark
        : ThemeMode.light;
    _saveSettings();
    notifyListeners();
  }

  void setLocale(Locale newLocale) {
    _locale = newLocale;
    _saveSettings();
    notifyListeners();
  }

  Future<void> _loadSettings() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final isDark = prefs.getBool('isDark') ?? false;
      final langCode = prefs.getString('lang') ?? 'ar';
      final userJson = prefs.getString('user');

      _themeMode = isDark ? ThemeMode.dark : ThemeMode.light;
      _locale = Locale(langCode);
      if (userJson != null) {
        try {
          final cachedUser = UserModel.fromMap(json.decode(userJson));
          if (cachedUser.id != null) {
            // Strictly verify user and fetch latest role directly from SQLite users table
            final db = await DatabaseService().database;
            final userRows = await db.query(
              'users',
              where: 'id = ?',
              whereArgs: [cachedUser.id],
            );
            if (userRows.isNotEmpty) {
              _currentUser = UserModel.fromMap(userRows.first);
              UserService.setActiveSessionUserId(_currentUser?.id);
            } else {
              // User deleted or invalid in database: clear session to prevent privilege escalation
              _currentUser = null;
              UserService.setActiveSessionUserId(null);
              await prefs.remove('user');
            }
          } else {
            _currentUser = null;
            UserService.setActiveSessionUserId(null);
            await prefs.remove('user');
          }
        } catch (e) {
          AppLog.warning('[AppProvider._loadSettings] Failed to restore cached user session; clearing session: $e');
          _currentUser = null;
          UserService.setActiveSessionUserId(null);
          await prefs.remove('user');
        }
      }
      notifyListeners();
    } finally {
      if (!_sessionRestoreCompleter.isCompleted) {
        _sessionRestoreCompleter.complete();
      }
    }
  }

  Future<void> _saveSettings() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('isDark', _themeMode == ThemeMode.dark);
    await prefs.setString('lang', _locale.languageCode);
    if (_currentUser != null) {
      final userMap = _currentUser!.toMap();
      userMap['password'] = ''; // Never store plaintext password in preferences
      await prefs.setString('user', json.encode(userMap));
    } else {
      await prefs.remove('user');
    }
  }
}
