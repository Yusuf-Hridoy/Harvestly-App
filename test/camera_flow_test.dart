import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:harvestly/camera/camera_permission.dart';
import 'package:harvestly/camera/camera_service.dart';
import 'package:harvestly/data/demo_accounts.dart';
import 'package:harvestly/features/camera/camera_explainer_sheet.dart';
import 'package:harvestly/features/camera/camera_off_screen.dart';
import 'package:harvestly/features/camera/camera_screen.dart';
import 'package:harvestly/features/camera/sample_photos_sheet.dart';
import 'package:harvestly/shared/logic/app_clock.dart';
import 'package:harvestly/shared/testing/test_ids.dart';

import 'helpers/pump_harvestly_app.dart';

/// Today for every test here: Wednesday 25 November 2026.
final DateTime _today = DateTime(2026, 11, 25, 9);

/// Opens Tomato in Field 2, where Leaf check lives.
Future<TestAppParts> openTomato(
  WidgetTester tester, {
  bool cameraAllowed = true,
  bool cameraAskedBefore = false,
}) async {
  final TestAppParts parts = await pumpHarvestlyApp(
    tester,
    startAccount: DemoAccounts.farmer,
    cameraAllowed: cameraAllowed,
    cameraAskedBefore: cameraAskedBefore,
  );
  await tester.tap(byTestId(TestIds.tabFieldsButton));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Field 2 · South bed'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Tomato'));
  await tester.pumpAndSettle();
  return parts;
}

Future<void> tapLeafCheck(WidgetTester tester) async {
  await tester.tap(byTestId(TestIds.cropDetailLeafCheckButton));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => AppClock.useFixed(_today));
  tearDown(AppClock.useRealClock);

  group('the permission flow', () {
    testWidgets('allowed already: the camera opens with no sheet', (
      WidgetTester tester,
    ) async {
      final TestAppParts parts = await openTomato(tester);
      await tapLeafCheck(tester);

      expect(byTestId(TestIds.cameraExplainerSheet), findsNothing);
      expect(byTestId(TestIds.cameraScreen), findsOneWidget);
      expect(byTestId(TestIds.cameraPreview), findsOneWidget);
      expect(parts.camera.starts, 1);
    });

    testWidgets('never asked: the explainer comes first', (
      WidgetTester tester,
    ) async {
      final TestAppParts parts = await openTomato(tester, cameraAllowed: false);
      await tapLeafCheck(tester);

      expect(byTestId(TestIds.cameraExplainerSheet), findsOneWidget);
      expect(find.text(CameraExplainerSheet.title), findsOneWidget);
      // Nothing is opened until the user says to carry on.
      expect(parts.camera.starts, 0);
    });

    testWidgets('Not now opens nothing and asks nothing', (
      WidgetTester tester,
    ) async {
      final TestAppParts parts = await openTomato(tester, cameraAllowed: false);
      await tapLeafCheck(tester);
      await tester.tap(byTestId(TestIds.cameraExplainerNotNowButton));
      await tester.pumpAndSettle();

      expect(byTestId(TestIds.cameraScreen), findsNothing);
      expect(byTestId(TestIds.cropDetailScreen), findsOneWidget);
      expect(parts.camera.starts, 0);
      // The sheet shows again next time, because Android was never asked.
      expect(parts.prefs.getBool(CameraPermissionGate.askedKey), isNot(true));
    });

    testWidgets('Continue then Allow starts the preview', (
      WidgetTester tester,
    ) async {
      final TestAppParts parts = await openTomato(tester, cameraAllowed: false);
      parts.camera.answer = CameraStart.ready;
      await tapLeafCheck(tester);
      await tester.tap(byTestId(TestIds.cameraExplainerContinueButton));
      await tester.pumpAndSettle();

      expect(byTestId(TestIds.cameraPreview), findsOneWidget);
      expect(byTestId(TestIds.cameraOffScreen), findsNothing);
      // Asking is remembered, so Android is never asked twice.
      expect(parts.prefs.getBool(CameraPermissionGate.askedKey), isTrue);
    });

    testWidgets("Continue then Don't allow shows the Camera off screen", (
      WidgetTester tester,
    ) async {
      final TestAppParts parts = await openTomato(tester, cameraAllowed: false);
      parts.camera.answer = CameraStart.denied;
      await tapLeafCheck(tester);
      await tester.tap(byTestId(TestIds.cameraExplainerContinueButton));
      await tester.pumpAndSettle();

      expect(byTestId(TestIds.cameraOffScreen), findsOneWidget);
      expect(
        textOfTestId(tester, TestIds.cameraOffTitleText),
        CameraOffScreen.refusedTitle,
      );
      expect(byTestId(TestIds.cameraPreview), findsNothing);
    });

    testWidgets('asked before and refused: no sheet, straight to Camera off', (
      WidgetTester tester,
    ) async {
      final TestAppParts parts = await openTomato(
        tester,
        cameraAllowed: false,
        cameraAskedBefore: true,
      );
      parts.camera.answer = CameraStart.denied;
      await tapLeafCheck(tester);

      expect(byTestId(TestIds.cameraExplainerSheet), findsNothing);
      expect(byTestId(TestIds.cameraOffScreen), findsOneWidget);
    });

    testWidgets('asked before but now allowed: straight to the preview', (
      WidgetTester tester,
    ) async {
      await openTomato(tester, cameraAskedBefore: true);
      await tapLeafCheck(tester);

      expect(byTestId(TestIds.cameraExplainerSheet), findsNothing);
      expect(byTestId(TestIds.cameraPreview), findsOneWidget);
    });

    testWidgets('a camera that breaks says so, and keeps the way out', (
      WidgetTester tester,
    ) async {
      final TestAppParts parts = await openTomato(tester);
      parts.camera.answer = CameraStart.failed;
      await tapLeafCheck(tester);

      expect(
        textOfTestId(tester, TestIds.cameraOffTitleText),
        CameraOffScreen.brokenTitle,
      );
      expect(byTestId(TestIds.cameraOffGalleryButton), findsOneWidget);
      expect(byTestId(TestIds.cameraOffSampleButton), findsOneWidget);
    });
  });

  group('the Camera off screen', () {
    Future<TestAppParts> openOff(WidgetTester tester) async {
      final TestAppParts parts = await openTomato(tester);
      parts.camera.answer = CameraStart.denied;
      await tapLeafCheck(tester);
      return parts;
    }

    testWidgets('Open Android settings asks Android for the page', (
      WidgetTester tester,
    ) async {
      final TestAppParts parts = await openOff(tester);
      await tester.tap(byTestId(TestIds.cameraOffSettingsButton));
      await tester.pumpAndSettle();

      expect(parts.cameraSettings.settingsOpened, 1);
    });

    testWidgets('Close goes back to the crop', (WidgetTester tester) async {
      await openOff(tester);
      await tester.tap(byTestId(TestIds.cameraOffCloseButton));
      await tester.pumpAndSettle();

      expect(byTestId(TestIds.cropDetailScreen), findsOneWidget);
    });

    testWidgets('Sample still works and leads to a result', (
      WidgetTester tester,
    ) async {
      await openOff(tester);
      await tester.tap(byTestId(TestIds.cameraOffSampleButton));
      await tester.pumpAndSettle();
      expect(byTestId(TestIds.samplePhotosSheet), findsOneWidget);

      await tester.tap(byTestId(TestIds.samplePhotoSpotOption));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 1600));
      await tester.pumpAndSettle();

      expect(textOfTestId(tester, TestIds.leafResultTitleText), 'Leaf spot');
    });

    testWidgets('Gallery opens the picker, and backing out says nothing', (
      WidgetTester tester,
    ) async {
      final TestAppParts parts = await openOff(tester);
      // An empty list is the picker being closed without choosing.
      parts.picker.files = <File>[];

      await tester.tap(byTestId(TestIds.cameraOffGalleryButton));
      await tester.pumpAndSettle();

      expect(parts.picker.picks, 1);
      // Nothing opened, nothing said, nothing saved.
      expect(byTestId(TestIds.leafResultScreen), findsNothing);
      expect(byTestId(TestIds.appSnackbarText), findsNothing);
      expect(byTestId(TestIds.cameraOffScreen), findsOneWidget);
    });
  });

  group('the camera screen', () {
    testWidgets('leaf check shows the guide box and the crop name', (
      WidgetTester tester,
    ) async {
      await openTomato(tester);
      await tapLeafCheck(tester);

      expect(byTestId(TestIds.cameraGuideBox), findsOneWidget);
      expect(
        textOfTestId(tester, TestIds.cameraModeText),
        'Leaf check · Tomato',
      );
      expect(find.text(CameraScreen.fillTheBox), findsOneWidget);
    });

    testWidgets('a diary photo has no guide box', (WidgetTester tester) async {
      await openTomato(tester);
      await tester.tap(byTestId(TestIds.cropDetailAddDiaryButton));
      await tester.pumpAndSettle();
      await tester.tap(byTestId(TestIds.diaryFormCameraButton));
      await tester.pumpAndSettle();

      expect(byTestId(TestIds.cameraGuideBox), findsNothing);
      expect(textOfTestId(tester, TestIds.cameraModeText), 'Diary photo');
      // Sample is still there, which is how a test gets a known photo.
      expect(byTestId(TestIds.cameraSampleButton), findsOneWidget);
    });

    testWidgets('the flash button says which way it is set', (
      WidgetTester tester,
    ) async {
      final TestAppParts parts = await openTomato(tester);
      await tapLeafCheck(tester);

      expect(find.byTooltip('Flash off'), findsOneWidget);

      await tester.tap(byTestId(TestIds.cameraFlashButton));
      await tester.pumpAndSettle();

      expect(find.byTooltip('Flash on'), findsOneWidget);
      expect(parts.camera.flashOn, isTrue);

      await tester.tap(byTestId(TestIds.cameraFlashButton));
      await tester.pumpAndSettle();

      expect(find.byTooltip('Flash off'), findsOneWidget);
      expect(parts.camera.flashOn, isFalse);
    });

    testWidgets('Close goes back with nothing', (WidgetTester tester) async {
      await openTomato(tester);
      await tapLeafCheck(tester);
      await tester.tap(byTestId(TestIds.cameraCloseButton));
      await tester.pumpAndSettle();

      expect(byTestId(TestIds.cropDetailScreen), findsOneWidget);
    });

    testWidgets('the camera is let go when the screen closes', (
      WidgetTester tester,
    ) async {
      final TestAppParts parts = await openTomato(tester);
      await tapLeafCheck(tester);
      await tester.tap(byTestId(TestIds.cameraCloseButton));
      await tester.pumpAndSettle();

      expect(parts.camera.stops, greaterThan(0));
    });
  });

  group('the sample sheet', () {
    testWidgets('it lists all four, with their names', (
      WidgetTester tester,
    ) async {
      await openTomato(tester);
      await tapLeafCheck(tester);
      await tester.tap(byTestId(TestIds.cameraSampleButton));
      await tester.pumpAndSettle();

      expect(byTestId(TestIds.samplePhotosSheet), findsOneWidget);
      expect(find.text(SamplePhotosSheet.subtitle), findsOneWidget);
      expect(byTestId(TestIds.samplePhotoHealthyOption), findsOneWidget);
      expect(byTestId(TestIds.samplePhotoSpotOption), findsOneWidget);
      expect(byTestId(TestIds.samplePhotoYellowOption), findsOneWidget);
      expect(byTestId(TestIds.samplePhotoPestsOption), findsOneWidget);
      expect(find.text('Healthy leaf'), findsOneWidget);
      expect(find.text('Leaf with holes'), findsOneWidget);
    });

    testWidgets('each sample gives the answer the brief says', (
      WidgetTester tester,
    ) async {
      const List<(String, String, String)> wanted = <(String, String, String)>[
        (TestIds.samplePhotoHealthyOption, 'Healthy', '96%'),
        (TestIds.samplePhotoSpotOption, 'Leaf spot', '82%'),
        (TestIds.samplePhotoYellowOption, 'Yellow leaves', '74%'),
        (TestIds.samplePhotoPestsOption, 'Pests', '88%'),
      ];

      // One app, and Check another leaf comes back to the camera between
      // samples. Pumping a fresh app inside one test does not work.
      await openTomato(tester);
      await tapLeafCheck(tester);

      for (final (String id, String title, String percent) in wanted) {
        await tester.tap(byTestId(TestIds.cameraSampleButton));
        await tester.pumpAndSettle();
        await tester.tap(byTestId(id));
        // One frame only: pumpAndSettle would run straight through the
        // 1.5 second wait and the spinner would never be seen.
        await tester.pump();
        await tester.pump();

        expect(byTestId(TestIds.leafResultCheckingIndicator), findsOneWidget);
        expect(byTestId(TestIds.leafResultSaveButton), findsNothing);

        await tester.pump(const Duration(milliseconds: 1600));
        await tester.pumpAndSettle();

        expect(textOfTestId(tester, TestIds.leafResultTitleText), title);
        expect(textOfTestId(tester, TestIds.leafResultConfidenceText), percent);
        expect(byTestId(TestIds.leafResultAdvice(1)), findsOneWidget);
        expect(byTestId(TestIds.leafResultAdvice(3)), findsOneWidget);
        expect(byTestId(TestIds.leafResultDisclaimerText), findsOneWidget);

        await tester.tap(byTestId(TestIds.leafResultAgainButton));
        await tester.pumpAndSettle();
        expect(byTestId(TestIds.cameraScreen), findsOneWidget);
      }
    });

    testWidgets('a sample in diary mode goes back to the form', (
      WidgetTester tester,
    ) async {
      await openTomato(tester);
      await tester.tap(byTestId(TestIds.cropDetailAddDiaryButton));
      await tester.pumpAndSettle();
      await tester.tap(byTestId(TestIds.diaryFormCameraButton));
      await tester.pumpAndSettle();
      await tester.tap(byTestId(TestIds.cameraSampleButton));
      await tester.pumpAndSettle();
      await tester.tap(byTestId(TestIds.samplePhotoHealthyOption));
      await tester.pumpAndSettle();

      expect(byTestId(TestIds.diaryFormScreen), findsOneWidget);
      expect(byTestId(TestIds.diaryFormPhoto(1)), findsOneWidget);
      expect(
        textOfTestId(tester, TestIds.diaryFormPhotosCountText),
        'Photos · 1 of 3',
      );
    });
  });
}
