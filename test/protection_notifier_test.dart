import 'package:flutter_test/flutter_test.dart';
import 'package:refocus/domain/protection_notifier.dart';
import 'package:refocus/domain/protection_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test(
    'protection notifier initializes with default settings and protected apps',
    () async {
      final notifier = await ProtectionNotifier.create();

      expect(notifier.settings.triggerSeconds, 300);
      expect(notifier.settings.dailySessionLimit, 5);
      expect(notifier.snap.status, ProtectionStatus.idle);
      // Display names
      expect(notifier.isAppProtected('TikTok'), isTrue);
      expect(notifier.isAppProtected('YouTube'), isTrue);
      // Package names
      expect(notifier.isAppProtected('com.zhiliaoapp.musically'), isTrue);
      expect(notifier.isAppProtected('com.ss.android.ugc.trill'), isTrue);
      expect(notifier.isAppProtected('com.google.android.youtube'), isTrue);
      expect(notifier.isAppProtected('com.instagram.android'), isTrue);
      // Non-protected and system
      expect(notifier.isAppProtected('com.example.refocus'), isFalse);
      expect(notifier.isAppProtected('com.android.launcher'), isFalse);
      expect(notifier.isAppProtected('NonExistentApp'), isFalse);
    },
  );

  test('toggleApp adds and removes apps and persists', () async {
    final notifier = await ProtectionNotifier.create();

    notifier.toggleApp('Netflix');
    expect(notifier.isAppProtected('Netflix'), isTrue);

    notifier.toggleApp('Netflix');
    expect(notifier.isAppProtected('Netflix'), isFalse);
  });

  test('setAppProtected can explicitly return an app to normal state', () async {
    final notifier = await ProtectionNotifier.create();

    notifier.setAppProtected(
      'com.zhiliaoapp.musically',
      false,
      displayName: 'TikTok',
    );

    expect(notifier.isAppProtected('TikTok'), isFalse);
    expect(notifier.isAppProtected('com.zhiliaoapp.musically'), isFalse);

    notifier.setAppProtected(
      'com.zhiliaoapp.musically',
      true,
      displayName: 'TikTok',
    );

    expect(notifier.isAppProtected('TikTok'), isTrue);
    expect(notifier.isAppProtected('com.zhiliaoapp.musically'), isTrue);
  });

  group('un-protecting apps (FR-01 regression)', () {
    test('app stored by display name can be unprotected by package name', () async {
      final notifier = await ProtectionNotifier.create();
      expect(notifier.isAppProtected('TikTok'), isTrue);

      // The Apps screen toggles installed apps by package name.
      notifier.toggleApp('com.zhiliaoapp.musically');

      expect(notifier.isAppProtected('TikTok'), isFalse);
      expect(notifier.isAppProtected('com.zhiliaoapp.musically'), isFalse);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getStringList('protected_apps'), isNot(contains('TikTok')));
    });

    test('manually added display name is removed by package name', () async {
      final notifier = await ProtectionNotifier.create();
      notifier.toggleApp('Netflix');
      expect(notifier.isAppProtected('com.netflix.mediaclient'), isTrue);

      notifier.toggleApp('com.netflix.mediaclient', displayName: 'Netflix');

      expect(notifier.isAppProtected('Netflix'), isFalse);
      expect(notifier.isAppProtected('com.netflix.mediaclient'), isFalse);
    });

    test('every default app can be turned back into a normal app', () async {
      final notifier = await ProtectionNotifier.create();
      for (final name in ['TikTok', 'Instagram', 'YouTube', 'Mobile Legends']) {
        expect(notifier.isAppProtected(name), isTrue);
        notifier.toggleApp(name);
        expect(notifier.isAppProtected(name), isFalse);
      }
      expect(notifier.protectedApps, isEmpty);
    });

    test('an empty protected list survives an app restart', () async {
      final notifier = await ProtectionNotifier.create();
      for (final app in notifier.protectedApps.toList()) {
        notifier.toggleApp(app);
      }
      expect(notifier.protectedApps, isEmpty);

      // Simulates the app being killed and started again.
      final reloaded = await ProtectionNotifier.create();
      expect(reloaded.protectedApps, isEmpty);
      expect(reloaded.isAppProtected('TikTok'), isFalse);
    });

    test('toggling off does not touch unrelated protected apps', () async {
      final notifier = await ProtectionNotifier.create();
      notifier.toggleApp('com.instagram.android');

      expect(notifier.isAppProtected('Instagram'), isFalse);
      expect(notifier.isAppProtected('TikTok'), isTrue);
      expect(notifier.isAppProtected('YouTube'), isTrue);
    });

    test('re-toggling a normal app protects it again', () async {
      final notifier = await ProtectionNotifier.create();
      notifier.toggleApp('com.zhiliaoapp.musically');
      expect(notifier.isAppProtected('TikTok'), isFalse);

      notifier.toggleApp('com.zhiliaoapp.musically', displayName: 'TikTok');

      expect(notifier.isAppProtected('TikTok'), isTrue);
      expect(notifier.isAppProtected('com.zhiliaoapp.musically'), isTrue);
    });
  });

  test('updateSettings updates rules and persists', () async {
    final notifier = await ProtectionNotifier.create();

    notifier.updateSettings(
      const ProtectionSettings(
        triggerSeconds: 120,
        dailySessionLimit: 3,
        cooldownSeconds: 600,
      ),
    );

    expect(notifier.settings.triggerSeconds, 120);
    expect(notifier.settings.dailySessionLimit, 3);
    expect(notifier.settings.cooldownSeconds, 600);
  });

  test('app foreground and background state transitions', () async {
    final notifier = await ProtectionNotifier.create();
    notifier.toggleProtection(); // Turn protection ON for test
    expect(notifier.snap.protectionEnabled, isTrue);

    // Foreground non-protected app: remains idle
    notifier.onAppForegrounded('Calculator');
    expect(notifier.snap.status, ProtectionStatus.idle);

    // Foreground protected app: enters distracting
    notifier.onAppForegrounded('TikTok');
    expect(notifier.snap.status, ProtectionStatus.distracting);

    // If the protected app is still active, swiping the Refocus app away should not pause tracking.
    notifier.onAppBackgrounded();
    expect(notifier.snap.status, ProtectionStatus.distracting);

    // Once the protected app is no longer active, the timer can pause.
    notifier.toggleApp('TikTok');
    notifier.onAppBackgrounded();
    expect(notifier.snap.status, ProtectionStatus.idle);
  });

  test(
    'protected app is blocked during cooldown and cannot enter distracting',
    () async {
      final notifier = await ProtectionNotifier.create();
      notifier.toggleProtection();

      // Force snapshot to cooldown
      notifier.applySnapshot(
        notifier.snap.copyWith(
          status: ProtectionStatus.cooldown,
          cooldownRemainingSeconds: 300,
        ),
      );
      expect(notifier.snap.status, ProtectionStatus.cooldown);

      // Attempting to foreground a protected app while in cooldown
      notifier.onAppForegrounded('TikTok');

      // Must still remain in cooldown, not transitioning to distracting
      expect(notifier.snap.status, ProtectionStatus.cooldown);
    },
  );

  test(
    'swiping app away should not pause distraction tracking while protected app remains active',
    () async {
      final notifier = await ProtectionNotifier.create();
      notifier.toggleProtection();

      notifier.onAppForegrounded('TikTok');
      expect(notifier.snap.status, ProtectionStatus.distracting);

      // Simulate the app being swiped away from recents while a protected app was still active.
      // The app itself should not be mistaken for leaving the protected app.
      notifier.onAppBackgrounded();
      expect(notifier.snap.status, ProtectionStatus.distracting);
    },
  );

  test('expired cooldown is resolved on _load()', () async {
    final now = DateTime.now();
    final today =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    SharedPreferences.setMockInitialValues({
      'sessions_date': today,
      'protection_status': 'cooldown',
      'cooldown_remaining': 120,
      'cooldown_until_epoch_ms': now.millisecondsSinceEpoch - 5000,
      'sessions_today': 1,
      'daily_session_limit': 5,
    });

    final notifier = await ProtectionNotifier.create();
    expect(notifier.snap.status, ProtectionStatus.idle);
    expect(notifier.snap.cooldownRemainingSeconds, 0);
    expect(notifier.snap.sessionsToday, 2);
  });

  test('toggleProtection does not bypass active cooldown', () async {
    final notifier = await ProtectionNotifier.create();
    notifier.toggleProtection();
    notifier.applySnapshot(
      notifier.snap.copyWith(
        status: ProtectionStatus.cooldown,
        cooldownRemainingSeconds: 300,
      ),
    );

    notifier.toggleProtection();
    notifier.toggleProtection();
    expect(notifier.snap.status, ProtectionStatus.cooldown);
    expect(notifier.snap.cooldownRemainingSeconds, 300);
  });

  test('short substrings do not false-positive match unrelated packages', () async {
    final notifier = await ProtectionNotifier.create();
    notifier.toggleApp('Twitter');
    expect(notifier.isAppProtected('com.twitter.android'), isTrue);
    expect(notifier.isAppProtected('com.example.xapp'), isFalse);

    notifier.toggleApp('app');
    expect(notifier.isAppProtected('com.whatsapp'), isFalse);
  });
}
