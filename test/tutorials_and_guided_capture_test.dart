import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:bluedot_app/core/constants/app_assets.dart';
import 'package:bluedot_app/core/tutorials/spotlight_tutorial.dart';
import 'package:bluedot_app/core/tutorials/tutorial_service.dart';
import 'package:bluedot_app/features/onboarding/pages/onboarding_page.dart';
import 'package:bluedot_app/features/scanner/pages/guided_capture_page.dart';
import 'package:bluedot_app/features/scanner/widgets/green_lens_tutorial_sheet.dart';

// 1x1 transparent PNG bytes so Image.file renders cleanly in widget tests.
final _tinyPngBytes = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('TutorialService persistence', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    test('existing users are NOT forced into onboarding on update', () async {
      final service = TutorialService();
      await service.preloadUserState('existing-user-1');

      expect(service.isOnboardingPendingSync('existing-user-1'), isFalse);
      expect(await service.shouldShowOnboarding('existing-user-1'), isFalse);
      expect(
        await service.shouldAutoStartFeatureWalkthrough('existing-user-1'),
        isFalse,
      );
    });

    test('new user completing profile becomes eligible and persists completion per user', () async {
      final service = TutorialService();

      await service.markEligibleForFirstTimeOnboarding('user-a');
      expect(service.isOnboardingPendingSync('user-a'), isTrue);
      expect(await service.shouldShowOnboarding('user-a'), isTrue);

      // Different user stays unaffected.
      expect(service.isOnboardingPendingSync('user-b'), isFalse);
      expect(await service.shouldShowOnboarding('user-b'), isFalse);

      await service.markCompleted(TutorialKeys.appOnboarding, 'user-a');
      await service.clearPendingOnboarding('user-a');
      await service.markFeatureWalkthroughEligible('user-a');

      // Re-instantiate to simulate app restart / logout+login.
      final freshService = TutorialService();
      await freshService.preloadUserState('user-a');
      expect(freshService.isOnboardingPendingSync('user-a'), isFalse);
      expect(await freshService.isCompleted(TutorialKeys.appOnboarding, 'user-a'), isTrue);
      expect(await freshService.shouldAutoStartFeatureWalkthrough('user-a'), isTrue);

      await freshService.markCompleted(TutorialKeys.featureWalkthrough, 'user-a');
      await freshService.clearPendingFeatureWalkthrough('user-a');
      expect(await freshService.shouldAutoStartFeatureWalkthrough('user-a'), isFalse);

      // User B still hasn't completed Green Lens or Feature Walkthrough.
      expect(await freshService.isCompleted(TutorialKeys.greenLensTutorial, 'user-a'), isFalse);
      expect(await freshService.isCompleted(TutorialKeys.appOnboarding, 'user-b'), isFalse);
    });
  });

  group('Green Lens Neem tutorial assets', () {
    test('all five Neem WebP reference assets exist and are valid WebP files', () async {
      const assets = [
        AppAssets.tutorialFullTree,
        AppAssets.tutorialLeaves,
        AppAssets.tutorialTrunkBark,
        AppAssets.tutorialFlowersFruits,
        AppAssets.tutorialAdditionalAngle,
      ];

      for (final path in assets) {
        final data = await rootBundle.load(path);
        final bytes = data.buffer.asUint8List();
        expect(bytes.lengthInBytes, greaterThan(10000), reason: '$path should be non-trivial');
        // Verify RIFF....WEBP magic header
        final header = ascii.decode(bytes.sublist(0, 4), allowInvalid: true);
        final webpTag = ascii.decode(bytes.sublist(8, 12), allowInvalid: true);
        expect(header, 'RIFF', reason: '$path should have RIFF container');
        expect(webpTag, 'WEBP', reason: '$path should be WebP encoded');
      }
    });
  });

  group('OnboardingPage widget', () {
    testWidgets('supports Next, Back, and replay close without mutating state', (tester) async {
      SharedPreferences.setMockInitialValues({});
      var popped = false;

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: ElevatedButton(
                    onPressed: () async {
                      await Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const OnboardingPage(replayOnly: true),
                        ),
                      );
                      popped = true;
                    },
                    child: const Text('Open'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      expect(find.text('Welcome to BlueDot'), findsOneWidget);

      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      expect(find.text('The Green Lens'), findsOneWidget);

      await tester.tap(find.text('Back'));
      await tester.pumpAndSettle();
      expect(find.text('Welcome to BlueDot'), findsOneWidget);

      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      expect(find.text('Eco Garden'), findsOneWidget);

      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      expect(find.text('Action Hub'), findsOneWidget);

      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      expect(find.text('Your Green Impact'), findsOneWidget);
      expect(find.text('Done'), findsOneWidget);

      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
      expect(popped, isTrue);

      // Replay must not alter saved completion state.
      final service = TutorialService();
      expect(await service.isCompleted(TutorialKeys.appOnboarding, 'user-1'), isFalse);
    });
  });

  group('GreenLensTutorialSheet widget', () {
    testWidgets('walks through 4 conceptual steps and returns true on start', (tester) async {
      bool? sheetResult;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () async {
                  sheetResult = await GreenLensTutorialSheet.show(context);
                },
                child: const Text('Launch Tutorial'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Launch Tutorial'));
      await tester.pumpAndSettle();

      expect(find.text('Capture Clear Photos'), findsOneWidget);
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      expect(find.text('AI Tree Identification'), findsOneWidget);

      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      expect(find.text('Walk Up to the Trunk'), findsOneWidget);

      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      expect(find.text('Save to Eco Garden'), findsOneWidget);
      expect(find.text("Let's Scan a Tree"), findsOneWidget);

      await tester.tap(find.text("Let's Scan a Tree"));
      await tester.pumpAndSettle();
      expect(sheetResult, isTrue);
    });
  });

  group('GuidedCapturePage widget', () {
    late Directory tempDir;
    late List<File> sampleFiles;

    setUp(() {
      tempDir = Directory.systemTemp.createTempSync('guided_capture_test_');
      sampleFiles = List.generate(5, (i) {
        final f = File('${tempDir.path}/sample_$i.png');
        f.writeAsBytesSync(_tinyPngBytes);
        return f;
      });
    });

    tearDown(() {
      try {
        if (tempDir.existsSync()) {
          tempDir.deleteSync(recursive: true);
        }
      } catch (_) {}
    });

    testWidgets('simple camera-only 1-5 capture, no category cards, no Gallery, retake/remove, max 5 limit, Quality Guide preserved', (tester) async {
      List<File>? submitted;
      var callIdx = 0;

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: ElevatedButton(
                onPressed: () async {
                  submitted = await Navigator.of(context).push<List<File>>(
                    MaterialPageRoute(
                      builder: (_) => GuidedCapturePage(
                        onCameraBatchCapture: (maxRemaining) async {
                          final take = maxRemaining == 5 ? 1 : 2;
                          final out = <File>[];
                          for (var i = 0; i < take && i < maxRemaining; i++) {
                            out.add(sampleFiles[(callIdx++) % sampleFiles.length]);
                          }
                          return out;
                        },
                        onCameraRetake: (idx) async => sampleFiles[idx % sampleFiles.length],
                      ),
                    ),
                  );
                },
                child: const Text('Start Capture'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Start Capture'));
      await tester.pumpAndSettle();

      // Clean simplified screen: no Gallery, no 5 separate category cards
      expect(find.text('0 of 5 photos'), findsOneWidget);
      expect(find.text('Gallery'), findsNothing);
      expect(find.text('Flowers or Fruits'), findsNothing);
      expect(find.textContaining('Live camera only'), findsOneWidget);

      // Capture 1 photo
      await tester.tap(find.text('Capture Photos'));
      await tester.pumpAndSettle();
      expect(find.text('1 of 5 photos'), findsOneWidget);
      expect(find.text('Photo 1'), findsOneWidget);

      // Capture 2 more -> 3 of 5 (Strong Coverage)
      await tester.tap(find.text('Add Photo (1/5)'));
      await tester.pumpAndSettle();
      expect(find.text('3 of 5 photos'), findsOneWidget);
      expect(find.text('Strong Coverage'), findsOneWidget);

      // Retake Photo 1 (scroll grid into view on compact 800x600 test surface)
      await tester.drag(find.byType(ListView), const Offset(0, -240));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.camera_alt_outlined).first);
      await tester.pumpAndSettle();
      await tester.drag(find.byType(ListView), const Offset(0, 240));
      await tester.pumpAndSettle();
      expect(find.text('3 of 5 photos'), findsOneWidget);

      // Open Quality Guide and close -> photos stay intact
      await tester.tap(find.text('Quality Guide'));
      await tester.pumpAndSettle();
      expect(find.text('Tree Photography Guide'), findsOneWidget);
      await tester.tap(find.text('Got It'));
      await tester.pumpAndSettle();
      expect(find.text('3 of 5 photos'), findsOneWidget);

      // Remove 1 photo -> drops to 2 of 5 (Good)
      await tester.tap(find.byIcon(Icons.close_rounded).first);
      await tester.pumpAndSettle();
      expect(find.text('2 of 5 photos'), findsOneWidget);
      expect(find.text('Good'), findsOneWidget);

      // Capture to 5 -> capped & disabled
      await tester.tap(find.text('Add Photo (2/5)'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add Photo (4/5)'));
      await tester.pumpAndSettle();
      expect(find.text('5 of 5 photos'), findsOneWidget);
      expect(find.text('Maximum 5 photos reached'), findsOneWidget);

      // Submit 5 photos
      await tester.tap(find.text('Identify Tree (5/5 photos)'));
      await tester.pumpAndSettle();
      expect(submitted, isNotNull);
      expect(submitted!.length, 5);
    });
  });

  group('SpotlightTutorial widget', () {
    testWidgets('highlights targets dynamically and navigates Next / Back / Finish', (tester) async {
      final keyOne = GlobalKey();
      final keyTwo = GlobalKey();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  ElevatedButton(
                    key: keyOne,
                    onPressed: () {
                      SpotlightTutorial.show(
                        context,
                        steps: [
                          SpotlightStep(
                            targetKey: keyOne,
                            icon: Icons.camera_alt_rounded,
                            title: 'First Target',
                            description: 'Tap here to open scanner.',
                          ),
                          SpotlightStep(
                            targetKey: keyTwo,
                            icon: Icons.map_rounded,
                            title: 'Second Target',
                            description: 'Tap here for the map.',
                          ),
                        ],
                      );
                    },
                    child: const Text('Target One'),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 32),
                    child: ElevatedButton(
                      key: keyTwo,
                      onPressed: () {},
                      child: const Text('Target Two'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Target One'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      expect(find.text('Step 1 of 2'), findsOneWidget);
      expect(find.text('First Target'), findsOneWidget);

      await tester.tap(find.text('Next'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      expect(find.text('Step 2 of 2'), findsOneWidget);
      expect(find.text('Second Target'), findsOneWidget);

      await tester.tap(find.text('Back'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.text('First Target'), findsOneWidget);

      await tester.tap(find.text('Next'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      await tester.tap(find.text('Finish'));
      await tester.pumpAndSettle();

      expect(find.text('Second Target'), findsNothing);
    });
  });
}
