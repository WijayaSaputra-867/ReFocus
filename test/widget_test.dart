import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:refocus/domain/focus_notifier.dart';
import 'package:refocus/domain/protection_notifier.dart';
import 'package:refocus/main.dart';
import 'package:refocus/screens/apps_screen.dart';
import 'package:refocus/screens/onboarding_screen.dart';
import 'package:refocus/services/advanced_features_service.dart';
import 'package:refocus/services/translation_service.dart';
import 'package:refocus/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('com.example.refocus/platform');

  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  testWidgets(
    'RefocusApp first launch shows onboarding and navigates to home',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});
      final notifier = await ProtectionNotifier.create();
      final focusNotifier = await FocusNotifier.create();
      final translation = await TranslationService.create();
      final advanced = await AdvancedFeaturesService.create();

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: notifier),
            ChangeNotifierProvider.value(value: focusNotifier),
            ChangeNotifierProvider.value(value: translation),
            ChangeNotifierProvider.value(value: advanced),
          ],
          child: const RefocusApp(),
        ),
      );

      expect(find.text('Take back your attention.'), findsOneWidget);
      expect(find.text('Skip'), findsOneWidget);

      await tester.tap(find.text('Skip'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Refocus'), findsOneWidget);
      expect(find.text('PROTECTION OFF'), findsOneWidget);

      notifier.dispose();
      focusNotifier.dispose();
    },
  );

  testWidgets(
    'onboarding next button advances pages',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});
      final notifier = await ProtectionNotifier.create();
      final translation = await TranslationService.create();

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: notifier),
            ChangeNotifierProvider.value(value: translation),
          ],
          child: MaterialApp(
            theme: buildTheme(),
            home: const OnboardingScreen(),
          ),
        ),
      );

      expect(find.text('Take back your attention.'), findsOneWidget);
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      expect(find.text('Your data stays on your device.'), findsOneWidget);

      notifier.dispose();
    },
  );

  testWidgets(
    'manually added protected app stays visible and can be toggled off',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            switch (call.method) {
              case 'getInstalledApps':
                return [
                  {
                    'packageName': 'com.zhiliaoapp.musically',
                    'appName': 'TikTok',
                  },
                  {
                    'packageName': 'com.instagram.android',
                    'appName': 'Instagram',
                  },
                  {
                    'packageName': 'com.google.android.youtube',
                    'appName': 'YouTube',
                  },
                  {
                    'packageName': 'com.mobile.legends',
                    'appName': 'Mobile Legends',
                  },
                ];
              default:
                return null;
            }
          });

      final notifier = await ProtectionNotifier.create();
      final translation = await TranslationService.create();
      notifier.toggleApp('CustomDistractor');
      expect(notifier.isAppProtected('CustomDistractor'), isTrue);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: notifier),
            ChangeNotifierProvider.value(value: translation),
          ],
          child: MaterialApp(
            theme: buildTheme(),
            home: const AppsScreen(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('CustomDistractor'), findsOneWidget);
      expect(find.text('Manually added'), findsOneWidget);

      await tester.tap(find.byType(Switch).last);
      await tester.pumpAndSettle();

      expect(notifier.isAppProtected('CustomDistractor'), isFalse);

      notifier.dispose();
    },
  );
}
