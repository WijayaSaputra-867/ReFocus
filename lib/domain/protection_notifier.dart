import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/platform_service.dart';
import 'protection_state.dart';

/// Single source of truth for protection engine, rules, and protected apps.
/// Uses SharedPreferences for persistence (PRD FR-01 through FR-10).
class ProtectionNotifier extends ChangeNotifier {
  ProtectionNotifier._();

  static Future<ProtectionNotifier> create() async {
    final n = ProtectionNotifier._();
    await n._load();
    if (n._snap.protectionEnabled) {
      n._startForegroundWatcher();
      PlatformService.startForegroundService();
    }
    return n;
  }

  late SharedPreferences _prefs;
  Timer? _ticker;
  Timer? _watcher;

  ProtectionSettings _settings = const ProtectionSettings();
  ProtectionSettings get settings => _settings;

  ProtectionSnapshot _snap = const ProtectionSnapshot();
  ProtectionSnapshot get snap => _snap;

  Set<String> _protectedApps = {
    'TikTok',
    'Instagram',
    'YouTube',
    'Mobile Legends',
  };
  Set<String> get protectedApps => Set.unmodifiable(_protectedApps);

  bool _onboardingCompleted = false;
  bool get onboardingCompleted => _onboardingCompleted;

  // ── Persistence keys ──────────────────────────────────────────────────────
  static const _kTrigger = 'trigger_seconds';
  static const _kLimit = 'daily_session_limit';
  static const _kCooldown = 'cooldown_seconds';
  static const _kSessions = 'sessions_today';
  static const _kDate = 'sessions_date';
  static const _kEnabled = 'protection_enabled';
  static const _kApps = 'protected_apps';
  static const _kElapsed = 'elapsed_seconds';
  static const _kCooldownRemaining = 'cooldown_remaining';
  static const _kStatus = 'protection_status';
  static const _kOnboardingCompleted = 'onboarding_completed';
  static const _kTotalDistraction = 'total_distraction_seconds';
  static const _kResisted = 'resisted_today';
  static const _kWeeklyLog = 'weekly_stats_log';

  Future<void> _load() async {
    _prefs = await SharedPreferences.getInstance();
    _rolloverIfNewDay();

    _settings = ProtectionSettings(
      triggerSeconds: _prefs.getInt(_kTrigger) ?? 5 * 60,
      dailySessionLimit: _prefs.getInt(_kLimit) ?? 5,
      cooldownSeconds: _prefs.getInt(_kCooldown) ?? 15 * 60,
    );

    // Seed the default apps only on first run. A saved-but-empty list means the
    // user removed every protected app and must stay empty after a restart.
    final savedApps = _prefs.getStringList(_kApps);
    if (savedApps != null) {
      _protectedApps = savedApps.toSet();
    } else {
      _prefs.setStringList(_kApps, _protectedApps.toList());
    }

    if (!_prefs.containsKey(_kTrigger)) {
      _prefs.setInt(_kTrigger, _settings.triggerSeconds);
      _prefs.setInt(_kLimit, _settings.dailySessionLimit);
      _prefs.setInt(_kCooldown, _settings.cooldownSeconds);
      _prefs.setBool(_kEnabled, false);
    }

    final savedStatusName = _prefs.getString(_kStatus);
    var savedStatus = (savedStatusName == 'daily_locked')
        ? ProtectionStatus.dailyLocked
        : ProtectionStatus.values.firstWhere(
            (e) => e.name == savedStatusName,
            orElse: () => ProtectionStatus.idle,
          );

    var savedCooldown = _prefs.getInt(_kCooldownRemaining) ?? 0;
    final savedElapsed = _prefs.getInt(_kElapsed) ?? 0;
    final rawSessions = _prefs.getInt(_kSessions) ?? 0;
    var sessions = rawSessions.clamp(0, _settings.dailySessionLimit);
    final resolved = _resolveExpiredCooldown(savedStatus, savedCooldown, sessions);
    savedStatus = resolved.$1;
    savedCooldown = resolved.$2;
    sessions = resolved.$3;

    final enabled = _prefs.getBool(_kEnabled) ?? false;
    final totalDistraction = _prefs.getInt(_kTotalDistraction) ?? 0;
    final resisted = _prefs.getInt(_kResisted) ?? 0;

    final isLocked = sessions >= _settings.dailySessionLimit;
    _snap = ProtectionSnapshot(
      status: isLocked ? ProtectionStatus.dailyLocked : savedStatus,
      elapsedSeconds: isLocked ? 0 : savedElapsed,
      sessionsToday: sessions,
      cooldownRemainingSeconds: isLocked ? 0 : savedCooldown,
      protectionEnabled: enabled,
      totalDistractionSecondsToday: totalDistraction,
      resistedToday: resisted,
    );

    _onboardingCompleted = _prefs.getBool(_kOnboardingCompleted) ?? false;
  }

  (ProtectionStatus, int, int) _resolveExpiredCooldown(
    ProtectionStatus status,
    int cooldownRemaining,
    int sessions,
  ) {
    final savedCooldownUntil = _prefs.getInt('cooldown_until_epoch_ms') ?? 0;
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    var nextStatus = status;
    var nextCooldown = cooldownRemaining;
    var nextSessions = sessions;

    if (nextStatus == ProtectionStatus.cooldown && savedCooldownUntil > 0) {
      if (nowMs >= savedCooldownUntil) {
        nextSessions = (nextSessions + 1).clamp(0, _settings.dailySessionLimit);
        nextStatus = (nextSessions >= _settings.dailySessionLimit)
            ? ProtectionStatus.dailyLocked
            : ProtectionStatus.idle;
        nextCooldown = 0;
        _prefs.setInt('cooldown_until_epoch_ms', 0);
        _prefs.setInt(_kCooldownRemaining, 0);
        _prefs.setString(_kStatus, nextStatus.name);
        _prefs.setInt(_kSessions, nextSessions);
      } else {
        nextCooldown = ((savedCooldownUntil - nowMs) / 1000).ceil();
      }
    }
    return (nextStatus, nextCooldown, nextSessions);
  }

  void _rolloverIfNewDay() {
    final today = _todayKey();
    if (_prefs.getString(_kDate) != today) {
      // Save yesterday's totals to weekly log before resetting
      _appendToWeeklyLog(
        date: _prefs.getString(_kDate) ?? today,
        distractionSeconds: _prefs.getInt(_kTotalDistraction) ?? 0,
        sessions: _prefs.getInt(_kSessions) ?? 0,
        resisted: _prefs.getInt(_kResisted) ?? 0,
      );
      _prefs.setString(_kDate, today);
      _prefs.setInt(_kSessions, 0);
      _prefs.setInt(_kElapsed, 0);
      _prefs.setInt(_kCooldownRemaining, 0);
      _prefs.setString(_kStatus, ProtectionStatus.idle.name);
      _prefs.setInt(_kTotalDistraction, 0);
      _prefs.setInt(_kResisted, 0);
    }
  }

  String _todayKey() {
    final n = DateTime.now();
    return '${n.year}-${n.month.toString().padLeft(2, '0')}-${n.day.toString().padLeft(2, '0')}';
  }

  void _saveSnap() {
    _prefs.setString(_kStatus, _snap.status.name);
    final storedElapsed = _prefs.getInt(_kElapsed) ?? 0;
    if (_snap.status == ProtectionStatus.idle && _snap.elapsedSeconds == 0) {
      _prefs.setInt(_kElapsed, 0);
    } else if (_snap.elapsedSeconds >= storedElapsed) {
      _prefs.setInt(_kElapsed, _snap.elapsedSeconds);
    }
    _prefs.setInt(_kCooldownRemaining, _snap.cooldownRemainingSeconds);
    if (_snap.status == ProtectionStatus.cooldown &&
        _snap.cooldownRemainingSeconds > 0) {
      final existingUntil = _prefs.getInt('cooldown_until_epoch_ms') ?? 0;
      if (existingUntil <= DateTime.now().millisecondsSinceEpoch) {
        final until =
            DateTime.now().millisecondsSinceEpoch +
            (_snap.cooldownRemainingSeconds * 1000);
        _prefs.setInt('cooldown_until_epoch_ms', until);
      }
    } else if (_snap.status != ProtectionStatus.cooldown) {
      _prefs.setInt('cooldown_until_epoch_ms', 0);
    }
    _prefs.setInt(_kSessions, _snap.sessionsToday);
    _prefs.setInt(_kTotalDistraction, _snap.totalDistractionSecondsToday);
    _prefs.setInt(_kResisted, _snap.resistedToday);
  }

  // ── Onboarding ────────────────────────────────────────────────────────────

  void completeOnboarding() {
    _onboardingCompleted = true;
    _prefs.setBool(_kOnboardingCompleted, true);
    notifyListeners();
  }

  void resetOnboarding() {
    _onboardingCompleted = false;
    _prefs.setBool(_kOnboardingCompleted, false);
    notifyListeners();
  }

  // ── App Management (FR-01) ────────────────────────────────────────────────

  static const Map<String, List<String>> _knownAppAliases = {
    'tiktok': [
      'com.zhiliaoapp.musically',
      'com.ss.android.ugc.trill',
      'com.zhiliaoapp.musically.go',
      'tiktok',
    ],
    'instagram': ['com.instagram.android', 'instagram'],
    'youtube': ['com.google.android.youtube', 'youtube'],
    'mobile legends': ['com.mobile.legends', 'mobile legends', 'mobilelegends'],
    'facebook': ['com.facebook.katana', 'com.facebook.lite', 'facebook'],
    'twitter': ['com.twitter.android', 'twitter'],
  };

  /// Sets whether [appOrPkg] should be treated as a protected/distraction app.
  /// [displayName] helps match entries regardless of whether they were stored
  /// as package names or user-facing names.
  void setAppProtected(
    String appOrPkg,
    bool shouldProtect, {
    String? displayName,
  }) {
    final targets = <String>{
      appOrPkg.trim(),
      if (displayName != null) displayName.trim(),
    }..removeWhere((t) => t.isEmpty);
    if (targets.isEmpty) return;

    if (shouldProtect) {
      final alreadyProtected = targets.any(isAppProtected);
      if (!alreadyProtected) {
        _protectedApps.add(targets.first);
      }
    } else {
      _protectedApps.removeWhere(
        (entry) => targets.any((t) => _isSameApp(entry, t)),
      );
    }

    _prefs.setStringList(_kApps, _protectedApps.toList());
    notifyListeners();
  }

  /// Backward-compatible toggle helper.
  void toggleApp(String appOrPkg, {String? displayName}) {
    setAppProtected(
      appOrPkg,
      !isAppProtected(appOrPkg) &&
          (displayName == null || !isAppProtected(displayName)),
      displayName: displayName,
    );
  }

  /// True when stored protected entry [entry] and [target] (a package name or a
  /// display name) refer to the same app.
  bool _isSameApp(String entry, String target) {
    final e = entry.toLowerCase().trim();
    final t = target.toLowerCase().trim();
    if (e.isEmpty || t.isEmpty) return false;
    if (e == t) return true;

    for (final aliases in _knownAppAliases.values) {
      if (aliases.contains(e) && aliases.contains(t)) return true;
    }

    // Display name stored, package name queried ("Netflix" vs
    // "com.netflix.mediaclient") or the other way around: match only against
    // dot-separated package segments so short substrings never false-positive.
    final eIsPkg = e.contains('.');
    final tIsPkg = t.contains('.');
    if (eIsPkg != tIsPkg) {
      final pkg = eIsPkg ? e : t;
      final name = (eIsPkg ? t : e).replaceAll(' ', '');
      if (name.length >= 4 && pkg.split('.').contains(name)) return true;
    }

    return false;
  }

  bool isAppProtected(String appOrPkg) {
    if (_protectedApps.contains(appOrPkg)) return true;
    final lower = appOrPkg.toLowerCase().trim();
    if (lower.isEmpty) return false;
    if (lower == 'com.refocus.app' || lower == 'com.example.refocus') {
      return false;
    }

    return _protectedApps.any((p) => _isSameApp(p, appOrPkg));
  }

  bool refersToSameApp(String a, String b) => _isSameApp(a, b);

  // ── Settings (FR-02, FR-03, FR-10) ────────────────────────────────────────

  void updateSettings(ProtectionSettings s) {
    _settings = s;
    _prefs.setInt(_kTrigger, s.triggerSeconds);
    _prefs.setInt(_kLimit, s.dailySessionLimit);
    _prefs.setInt(_kCooldown, s.cooldownSeconds);
    if (_snap.sessionsToday >= s.dailySessionLimit &&
        _snap.status != ProtectionStatus.dailyLocked) {
      _stopTicker();
      _snap = _snap.copyWith(
        status: ProtectionStatus.dailyLocked,
        elapsedSeconds: 0,
        cooldownRemainingSeconds: 0,
      );
      _saveSnap();
    }
    notifyListeners();
  }

  void toggleProtection() {
    final enabled = !_snap.protectionEnabled;
    _prefs.setBool(_kEnabled, enabled);
    _stopTicker();
    final keepLockState = _snap.status == ProtectionStatus.cooldown ||
        _snap.status == ProtectionStatus.dailyLocked;
    _snap = _snap.copyWith(
      protectionEnabled: enabled,
      status: keepLockState ? _snap.status : ProtectionStatus.idle,
      elapsedSeconds: 0,
      cooldownRemainingSeconds:
          keepLockState ? _snap.cooldownRemainingSeconds : 0,
    );
    _saveSnap();
    if (enabled) {
      _startForegroundWatcher();
      PlatformService.startForegroundService();
    } else {
      _watcher?.cancel();
      _watcher = null;
      PlatformService.stopForegroundService();
    }
    notifyListeners();
  }

  String _currentForegroundApp = '';
  DateTime? _lastProtectedAppSeenAt;
  DateTime? _lastBlockerShownAt;

  void _triggerOverlayBlocker({bool? isDailyLock}) {
    final now = DateTime.now();
    if (_lastBlockerShownAt != null &&
        now.difference(_lastBlockerShownAt!).inSeconds < 4) {
      return;
    }
    _lastBlockerShownAt = now;

    final isLock =
        isDailyLock ?? (_snap.status == ProtectionStatus.dailyLocked);

    // Native Android owns blocker copy because it can run after Flutter's UI
    // process is removed. It reads the persisted active locale directly.
    PlatformService.showOverlayBlocker(isDailyLock: isLock, seconds: 5);
  }

  // ── Sync with Native Storage ──────────────────────────────────────────────

  Future<void> reloadFromStorage() async {
    try {
      final nativeState = await PlatformService.getProtectionState();
      if (nativeState != null) {
        final savedStatusName = nativeState['status'] as String? ?? 'idle';
        var savedStatus = (savedStatusName == 'daily_locked')
            ? ProtectionStatus.dailyLocked
            : ProtectionStatus.values.firstWhere(
                (e) => e.name == savedStatusName,
                orElse: () => ProtectionStatus.idle,
              );
        final savedElapsed = (nativeState['elapsedSeconds'] as int?) ?? 0;
        final savedCooldown = (nativeState['cooldownRemaining'] as int?) ?? 0;
        final sessions = ((nativeState['sessionsToday'] as int?) ?? 0).clamp(
          0,
          _settings.dailySessionLimit,
        );
        final totalDistraction =
            (nativeState['totalDistractionSeconds'] as int?) ?? 0;
        final resisted = (nativeState['resistedToday'] as int?) ?? 0;
        final enabled =
            (nativeState['protectionEnabled'] as bool?) ?? _snap.protectionEnabled;

        final isLocked = sessions >= _settings.dailySessionLimit;
        final newSnap = ProtectionSnapshot(
          status: isLocked ? ProtectionStatus.dailyLocked : savedStatus,
          elapsedSeconds: isLocked ? 0 : savedElapsed,
          sessionsToday: sessions,
          cooldownRemainingSeconds: isLocked ? 0 : savedCooldown,
          protectionEnabled: enabled,
          totalDistractionSecondsToday: totalDistraction,
          resistedToday: resisted,
        );
        if (_snap != newSnap) {
          _snap = newSnap;
          notifyListeners();
        }
        return;
      }
    } catch (_) {}

    try {
      await _prefs.reload();
      final savedStatusName = _prefs.getString(_kStatus);
      var savedStatus = (savedStatusName == 'daily_locked')
          ? ProtectionStatus.dailyLocked
          : ProtectionStatus.values.firstWhere(
              (e) => e.name == savedStatusName,
              orElse: () => ProtectionStatus.idle,
            );

      final rawSessions = _prefs.getInt(_kSessions) ?? 0;
      var sessions = rawSessions.clamp(0, _settings.dailySessionLimit);

      final resolved = _resolveExpiredCooldown(
        savedStatus,
        _prefs.getInt(_kCooldownRemaining) ?? 0,
        sessions,
      );
      savedStatus = resolved.$1;
      final savedCooldown = resolved.$2;
      sessions = resolved.$3;

      final savedElapsed = _prefs.getInt(_kElapsed) ?? 0;
      final enabled = _prefs.getBool(_kEnabled) ?? false;
      final totalDistraction = _prefs.getInt(_kTotalDistraction) ?? 0;
      final resisted = _prefs.getInt(_kResisted) ?? 0;

      final isLocked = sessions >= _settings.dailySessionLimit;
      final newSnap = ProtectionSnapshot(
        status: isLocked ? ProtectionStatus.dailyLocked : savedStatus,
        elapsedSeconds: isLocked ? 0 : savedElapsed,
        sessionsToday: sessions,
        cooldownRemainingSeconds: isLocked ? 0 : savedCooldown,
        protectionEnabled: enabled,
        totalDistractionSecondsToday: totalDistraction,
        resistedToday: resisted,
      );
      if (_snap != newSnap) {
        _snap = newSnap;
        notifyListeners();
      }
    } catch (_) {}
  }

  // ── Native Foreground Watcher (FR-04, FR-05, FR-06) ──────────────────────

  void _startForegroundWatcher() {
    _watcher?.cancel();
    // Android owns detection, counting, notifications, and blocking. Flutter
    // only mirrors its persisted state, so reopening the UI cannot pause or
    // overwrite a session that is running after its task was removed.
    _watcher = Timer.periodic(const Duration(seconds: 1), (_) async {
      if (_snap.protectionEnabled) await reloadFromStorage();
    });
  }

  // ── Distraction Engine (FR-04, FR-05, FR-06, FR-07, FR-08, FR-09) ─────────

  void onAppForegrounded(String appName) {
    if (!_snap.protectionEnabled) return;

    if (_snap.status == ProtectionStatus.distracting) {
      final now = DateTime.now();
      final hasRecentProtectedActivity =
          _lastProtectedAppSeenAt != null &&
          now.difference(_lastProtectedAppSeenAt!).inSeconds < 3;
      final protectedAppStillActive =
          _currentForegroundApp.isNotEmpty &&
          isAppProtected(_currentForegroundApp);

      if (!isAppProtected(appName) &&
          (hasRecentProtectedActivity || protectedAppStillActive)) {
        return;
      }
    }

    if (_snap.status == ProtectionStatus.dailyLocked ||
        _snap.sessionsToday >= _settings.dailySessionLimit ||
        _snap.status == ProtectionStatus.cooldown) {
      if (_snap.status != ProtectionStatus.dailyLocked &&
          _snap.sessionsToday >= _settings.dailySessionLimit) {
        _snap = _snap.copyWith(status: ProtectionStatus.dailyLocked);
        _saveSnap();
        notifyListeners();
      }
      _triggerOverlayBlocker();
      return;
    }

    if (isAppProtected(appName)) {
      _currentForegroundApp = appName;
      _lastProtectedAppSeenAt = DateTime.now();
      final storedElapsed = _prefs.getInt(_kElapsed) ?? 0;
      final currentElapsed = storedElapsed > _snap.elapsedSeconds
          ? storedElapsed
          : _snap.elapsedSeconds;
      _snap = _snap.copyWith(
        status: ProtectionStatus.distracting,
        elapsedSeconds: currentElapsed,
      );
      _saveSnap();
      notifyListeners();
    } else {
      onAppBackgrounded();
    }
  }

  void onAppBackgrounded() {
    if (_snap.status == ProtectionStatus.distracting) {
      final now = DateTime.now();
      final hasRecentProtectedActivity =
          _lastProtectedAppSeenAt != null &&
          now.difference(_lastProtectedAppSeenAt!).inSeconds < 3;

      if (_currentForegroundApp.isNotEmpty &&
          isAppProtected(_currentForegroundApp) &&
          hasRecentProtectedActivity) {
        return;
      }

      if (_currentForegroundApp.isNotEmpty &&
          isAppProtected(_currentForegroundApp) &&
          _lastProtectedAppSeenAt != null &&
          now.difference(_lastProtectedAppSeenAt!).inSeconds < 5) {
        return;
      }

      _stopTicker();
      _currentForegroundApp = '';
      _lastProtectedAppSeenAt = null;
      _snap = _snap.copyWith(status: ProtectionStatus.idle);
      // Keeps elapsedSeconds paused (not reset to 0)
      _saveSnap();
      notifyListeners();
    }
  }

  void _stopTicker() {
    _ticker?.cancel();
    _ticker = null;
  }

  void applySnapshot(ProtectionSnapshot snap) {
    _snap = snap;
    _saveSnap();
    notifyListeners();
  }

  // ── Weekly stats log ──────────────────────────────────────────────────────

  /// Returns up to 7 days of stats, newest last.
  List<Map<String, dynamic>> getWeeklyLog() {
    final raw = _prefs.getString(_kWeeklyLog);
    List<Map<String, dynamic>> log;
    if (raw == null || raw.isEmpty) {
      log = [];
    } else {
      try {
        final list = jsonDecode(raw) as List;
        log = list.cast<Map<String, dynamic>>();
      } catch (_) {
        log = [];
      }
    }

    // Keep today's stats visible in the weekly chart without waiting for a
    // rollover/background flush.
    final hasTodayData =
        _snap.totalDistractionSecondsToday > 0 ||
        _snap.sessionsToday > 0 ||
        _snap.resistedToday > 0;
    if (hasTodayData) {
      final today = _todayKey();
      log.removeWhere((e) => e['date'] == today);
      log.add({
        'date': today,
        'distractionSeconds': _snap.totalDistractionSecondsToday,
        'sessions': _snap.sessionsToday,
        'resisted': _snap.resistedToday,
      });
      if (log.length > 7) {
        log = log.sublist(log.length - 7);
      }
    }

    return log;
  }

  void _appendToWeeklyLog({
    required String date,
    required int distractionSeconds,
    required int sessions,
    required int resisted,
  }) {
    if (distractionSeconds == 0 && sessions == 0) return; // skip empty days
    final log = getWeeklyLog();
    // Remove existing entry for same date (idempotent)
    log.removeWhere((e) => e['date'] == date);
    log.add({
      'date': date,
      'distractionSeconds': distractionSeconds,
      'sessions': sessions,
      'resisted': resisted,
    });
    // Keep only last 7 days
    final trimmed = log.length > 7 ? log.sublist(log.length - 7) : log;
    _prefs.setString(_kWeeklyLog, jsonEncode(trimmed));
  }

  /// Save today's data into the weekly log (call when app goes to background).
  void flushTodayToLog() {
    _appendToWeeklyLog(
      date: _todayKey(),
      distractionSeconds: _snap.totalDistractionSecondsToday,
      sessions: _snap.sessionsToday,
      resisted: _snap.resistedToday,
    );
  }

  Future<void> reloadAllFromStorage() async {
    _stopTicker();
    _watcher?.cancel();
    _watcher = null;
    _currentForegroundApp = '';
    _lastProtectedAppSeenAt = null;

    await _load();

    if (_snap.protectionEnabled) {
      _startForegroundWatcher();
      PlatformService.startForegroundService();
    } else {
      PlatformService.stopForegroundService();
    }
    notifyListeners();
  }

  void debugAdvanceState() {
    final next = ProtectionStatus
        .values[(_snap.status.index + 1) % ProtectionStatus.values.length];
    _stopTicker();
    _snap = _snap.copyWith(
      status: next,
      elapsedSeconds: 0,
      cooldownRemainingSeconds: next == ProtectionStatus.cooldown
          ? _settings.cooldownSeconds
          : 0,
      sessionsToday: next == ProtectionStatus.cooldown
          ? (_snap.sessionsToday + 1).clamp(0, _settings.dailySessionLimit)
          : _snap.sessionsToday.clamp(0, _settings.dailySessionLimit),
    );
    if (next == ProtectionStatus.distracting) {
      _currentForegroundApp = 'TikTok';
    } else if (next == ProtectionStatus.cooldown) {
      _triggerOverlayBlocker(isDailyLock: false);
    } else if (next == ProtectionStatus.dailyLocked) {
      _triggerOverlayBlocker(isDailyLock: true);
    }
    _saveSnap();
    notifyListeners();
  }

  @override
  void dispose() {
    _stopTicker();
    _watcher?.cancel();
    super.dispose();
  }
}
