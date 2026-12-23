import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:isekaidrop/app.dart';
import 'package:isekaidrop/engine/core/engine.dart';
import 'package:isekaidrop/engine/core/identity.dart';
import 'package:isekaidrop/engine/core/trust_store.dart';
import 'package:isekaidrop/engine/pick_result.dart';
import 'package:isekaidrop/engine/transfer_engine.dart';
import 'package:isekaidrop/settings/settings_controller.dart';
import 'package:isekaidrop/ui/app_scope.dart';
import 'package:isekaidrop/ui/screens/about_screen.dart';
import 'package:isekaidrop/ui/screens/history_screen.dart'
    show historyRevealFolderLabel;
import 'package:isekaidrop/ui/screens/home_screen.dart';
import 'package:isekaidrop/ui/theme/app_theme.dart';
import 'package:isekaidrop/ui/ui_env.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

Future<IsekaiEngine> _makeEngine(Directory dir, String name) async {
  final trust = TrustStore(File(p.join(dir.path, '$name-trusted.json')));
  await trust.load();
  final history = HistoryStore(File(p.join(dir.path, '$name-history.json')));
  await history.load();
  final inbox = Directory(p.join(dir.path, '$name-inbox'));
  final e = IsekaiEngine(
    identity: Identity.generate(),
    trust: trust,
    deviceName: () => name,
    platformName: 'android',
    tempDir: inbox,
    finalizer: directoryFinalizer(inbox),
    port: 0,
    bindAddress: InternetAddress.loopbackIPv4,
    enableDiscovery: false,
    history: history,
  );
  await e.start();
  return e;
}

void main() {
  group('LocalSend-simple 3-tab flow', () {
    late Directory tmp;
    late IsekaiEngine engine;
    late SettingsController settings;

    setUp(() async {
      tmp = await Directory.systemTemp.createTemp('isekai_redesign_');
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      await SettingsController.migrate(prefs);
      settings = SettingsController(prefs);
      engine = await _makeEngine(tmp, 'MyPhone');
    });

    tearDown(() async {
      await engine.stop();
      if (tmp.existsSync()) tmp.deleteSync(recursive: true);
    });

    testWidgets('shows only Send, History, Settings and zero removed clutter', (
      t,
    ) async {
      t.view.physicalSize = const Size(390, 844);
      t.view.devicePixelRatio = 1.0;
      addTearDown(t.view.reset);

      await t.pumpWidget(
        IsekaiDropApp(
          engine: engine,
          settings: settings,
          showOnboarding: false,
          animations: false,
          readPlatform: false,
        ),
      );
      await t.pumpAndSettle();

      expect(find.byType(NavigationBar), findsOneWidget);
      expect(find.text('Send'), findsOneWidget);
      expect(find.text('History'), findsOneWidget);
      expect(find.text('Settings'), findsOneWidget);
      expect(find.text('Devices'), findsNothing);
      expect(find.text('Nearby'), findsNothing);
      expect(find.text('YOU'), findsNothing);
      expect(find.byKey(const ValueKey('speed-mode-pill')), findsNothing);
      expect(find.byKey(const Key('home-version')), findsNothing);

      // Quick Pick row is present
      expect(find.byKey(const ValueKey('pick-files')), findsOneWidget);
      expect(find.byKey(const ValueKey('pick-photos')), findsOneWidget);
      expect(find.byKey(const ValueKey('pick-text')), findsOneWidget);
      expect(find.byKey(const ValueKey('pick-paste')), findsOneWidget);
      expect(find.byKey(const ValueKey('cant-see-device')), findsOneWidget);
    });

    testWidgets(
      'first-time pairing shows clean Decline / Accept without code check by default',
      (t) async {
        t.view.physicalSize = const Size(390, 844);
        t.view.devicePixelRatio = 1.0;
        addTearDown(t.view.reset);

        expect(settings.requireCodeCheck, isFalse);

        await t.pumpWidget(
          IsekaiDropApp(
            engine: engine,
            settings: settings,
            showOnboarding: false,
            animations: false,
            readPlatform: false,
          ),
        );
        await t.pumpAndSettle();

        final req = PendingRequest(
          id: 'r1',
          kind: RequestKind.pairing,
          peerName: 'Pixel 9',
          peerPlatform: 'android',
          fileNames: const ['trip.jpg'],
          totalBytes: 4096,
          offerCount: 1,
          code: '1234 5678 9012 3456',
        );
        bool? answer;
        final fut = engine.debugAsk(req).then((v) => answer = v);
        await t.pumpAndSettle();

        expect(find.text('Pixel 9'), findsOneWidget);
        expect(find.text('trip.jpg'), findsOneWidget);
        expect(find.text('1234 5678 9012 3456'), findsNothing);
        expect(find.byKey(const ValueKey('pair-codes-match')), findsNothing);

        final decline = find.text('Decline');
        final accept = find.text('Accept');
        expect(t.getSize(decline).height, lessThan(30));
        expect(t.getSize(accept).height, lessThan(30));

        await t.tap(find.byKey(const ValueKey('request-accept')));
        await t.pumpAndSettle();
        await fut;
        expect(answer, isTrue);
        expect(req.codeWasChecked, isFalse);
        await t.pump(const Duration(seconds: 11));
      },
    );

    testWidgets(
      'Require code check switch enables 16-digit code prompt on pairing',
      (t) async {
        await settings.setRequireCodeCheck(true);
        await t.pumpWidget(
          IsekaiDropApp(
            engine: engine,
            settings: settings,
            showOnboarding: false,
            animations: false,
            readPlatform: false,
          ),
        );
        await t.pumpAndSettle();

        final req = PendingRequest(
          id: 'r2',
          kind: RequestKind.pairing,
          peerName: 'MacBook',
          peerPlatform: 'macos',
          fileNames: const ['report.pdf'],
          totalBytes: 2048,
          offerCount: 1,
          code: '9999 8888 7777 6666',
        );
        bool? answer;
        final fut = engine.debugAsk(req).then((v) => answer = v);
        await t.pumpAndSettle();

        expect(find.text('9999 8888 7777 6666'), findsOneWidget);
        expect(find.byKey(const ValueKey('pair-codes-match')), findsOneWidget);
        await t.tap(find.byKey(const ValueKey('pair-codes-match')));
        await t.pump();
        await t.tap(find.byKey(const ValueKey('request-accept')));
        await t.pumpAndSettle();
        await fut;
        expect(answer, isTrue);
        expect(req.codeWasChecked, isTrue);
        await t.pump(const Duration(seconds: 11));
      },
    );

    testWidgets('Settings has Auto-accept and Require code check switches', (
      t,
    ) async {
      await t.pumpWidget(
        IsekaiDropApp(
          engine: engine,
          settings: settings,
          showOnboarding: false,
          animations: false,
          readPlatform: false,
        ),
      );
      await t.pumpAndSettle();

      await t.tap(find.text('Settings').last);
      await t.pumpAndSettle();

      expect(find.text('Auto-accept from trusted devices'), findsOneWidget);
      expect(find.text('Require code check for new devices'), findsOneWidget);
      expect(find.text('Trusted devices'), findsOneWidget);
      expect(find.text('Transfer speed mode'), findsNothing);
    });

    testWidgets('About screen shows no raw key dump or repo leaks', (t) async {
      await t.pumpWidget(
        UiEnv(
          animations: false,
          readPlatform: false,
          child: AppScope(
            engine: engine,
            settings: settings,
            child: MaterialApp(
              theme: AppTheme.light(),
              home: AboutScreen(buildNumber: () async => '17'),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(find.textContaining(engine.myFingerprint), findsNothing);
      expect(find.textContaining('github'), findsNothing);
      expect(find.textContaining('iSujaykumar'), findsNothing);
      expect(find.textContaining('CAPPY7'), findsNothing);
      expect(find.text('View licences'), findsOneWidget);
    });

    testWidgets('Can pick files into the compact selected tray', (t) async {
      final f = File(p.join(tmp.path, 'notes.txt'))..writeAsStringSync('hello');
      await t.pumpWidget(
        UiEnv(
          animations: false,
          readPlatform: false,
          child: AppScope(
            engine: engine,
            settings: settings,
            child: MaterialApp(
              theme: AppTheme.dark(),
              home: Scaffold(
                body: HomeScreen(
                  pickFiles: () async => PickResult([FileSendSource(f)]),
                ),
              ),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(find.byKey(const ValueKey('selected-tray')), findsNothing);
      await t.tap(find.byKey(const ValueKey('pick-files')));
      await t.pumpAndSettle();
      expect(find.byKey(const ValueKey('selected-tray')), findsOneWidget);
      expect(find.text('notes.txt'), findsOneWidget);
    });

    test(
      'auto-selects 8 streams + 4 MiB buffers at >= 50 MB, 4 streams below',
      () {
        const below = kAutoMaxSpeedThresholdBytes - 1;
        const atThreshold = kAutoMaxSpeedThresholdBytes;

        final smallProfile = TransferSpeedProfile.forTransferBytes(below);
        expect(smallProfile.laneStreams, 4);
        expect(smallProfile.isMaxSpeed, isFalse);

        final bigProfile = TransferSpeedProfile.forTransferBytes(atThreshold);
        expect(bigProfile.laneStreams, 8);
        expect(bigProfile.laneWriteBlock, 4 * 1024 * 1024);
        expect(bigProfile.socketBufferBytes, 4 * 1024 * 1024);
        expect(bigProfile.isMaxSpeed, isTrue);

        expect(engine.profileForBytes(below).laneStreams, 4);
        expect(engine.profileForBytes(atThreshold).laneStreams, 8);
      },
    );

    test('History context menu label matches each desktop OS', () {
      expect(historyRevealFolderLabel('macos'), 'Reveal in Finder');
      expect(historyRevealFolderLabel('windows'), 'Show in File Explorer');
      expect(historyRevealFolderLabel('linux'), 'Show in Folder');
    });
  });
}
