import 'package:flutter_test/flutter_test.dart';
import 'package:harvestly/data/demo_accounts.dart';
import 'package:harvestly/data/diary_models.dart';
import 'package:harvestly/features/diary/photo_viewer_screen.dart';
import 'package:harvestly/shared/logic/app_clock.dart';
import 'package:harvestly/shared/testing/test_ids.dart';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/pump_harvestly_app.dart';

/// Today for every test here: Wednesday 25 November 2026.
final DateTime _today = DateTime(2026, 11, 25, 9);

const DiaryOwner tomato = DiaryOwner.crop(fieldId: 'field-2', cropId: 'crop-4');

/// Opens Tomato's diary, which has an entry with three photos.
Future<TestAppParts> openDiary(WidgetTester tester) async {
  final TestAppParts parts = await pumpHarvestlyApp(
    tester,
    startAccount: DemoAccounts.farmer,
  );
  await tester.tap(byTestId(TestIds.tabFieldsButton));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Field 2 · South bed'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Tomato'));
  await tester.pumpAndSettle();
  await tester.tap(byTestId(TestIds.cropDetailDiarySeeAllLink));
  await tester.pumpAndSettle();
  return parts;
}

/// Opens the viewer on photo [at] of the three-photo entry.
Future<TestAppParts> openViewer(WidgetTester tester, {int at = 1}) async {
  final TestAppParts parts = await openDiary(tester);
  await tester.tap(byTestId(TestIds.diaryEntryPhoto(2, at)));
  await tester.pumpAndSettle();
  return parts;
}

/// The zoom a test can read off the photo that is showing.
String zoomOf(WidgetTester tester, int page) {
  // The test ID puts a Semantics of its own around the photo, so the one
  // carrying the zoom is whichever has a value on it.
  final Iterable<Semantics> all = tester.widgetList<Semantics>(
    find.descendant(
      of: byTestId(TestIds.photoViewerPage(page)),
      matching: find.byType(Semantics),
    ),
  );
  for (final Semantics one in all) {
    final String? value = one.properties.value;
    if (value != null && value.isNotEmpty) return value;
  }
  return '';
}

void main() {
  setUp(() => AppClock.useFixed(_today));
  tearDown(AppClock.useRealClock);

  group('getting there', () {
    testWidgets('a thumbnail opens the viewer on that photo', (
      WidgetTester tester,
    ) async {
      await openViewer(tester, at: 2);

      expect(byTestId(TestIds.photoViewerScreen), findsOneWidget);
      expect(textOfTestId(tester, TestIds.photoViewerCounterText), '2 of 3');
    });

    testWidgets('it names the day and what it belongs to', (
      WidgetTester tester,
    ) async {
      await openViewer(tester);

      expect(
        textOfTestId(tester, TestIds.photoViewerCaptionText),
        '12 Nov 2026 · Tomato',
      );
      expect(
        textOfTestId(tester, TestIds.photoViewerHintText),
        PhotoViewerScreen.hint,
      );
      expect(byTestId(TestIds.photoViewerDots), findsOneWidget);
    });

    testWidgets('Close goes back to the diary', (WidgetTester tester) async {
      await openViewer(tester);
      await tester.tap(byTestId(TestIds.photoViewerCloseButton));
      await tester.pumpAndSettle();

      expect(byTestId(TestIds.diaryScreen), findsOneWidget);
    });
  });

  group('swiping between photos', () {
    testWidgets('left goes to the next one', (WidgetTester tester) async {
      await openViewer(tester);
      expect(textOfTestId(tester, TestIds.photoViewerCounterText), '1 of 3');

      await tester.drag(
        byTestId(TestIds.photoViewerPage(1)),
        const Offset(-400, 0),
      );
      await tester.pumpAndSettle();

      expect(textOfTestId(tester, TestIds.photoViewerCounterText), '2 of 3');
    });

    testWidgets('right goes back', (WidgetTester tester) async {
      await openViewer(tester, at: 3);
      expect(textOfTestId(tester, TestIds.photoViewerCounterText), '3 of 3');

      await tester.drag(
        byTestId(TestIds.photoViewerPage(3)),
        const Offset(400, 0),
      );
      await tester.pumpAndSettle();

      expect(textOfTestId(tester, TestIds.photoViewerCounterText), '2 of 3');
    });
  });

  group('zoom', () {
    testWidgets('it starts at 1x and a test can read it', (
      WidgetTester tester,
    ) async {
      await openViewer(tester);
      expect(zoomOf(tester, 1), '1.0x');
    });

    testWidgets('double-tap zooms in, and again zooms out', (
      WidgetTester tester,
    ) async {
      await openViewer(tester);

      await tester.tap(byTestId(TestIds.photoViewerPage(1)));
      await tester.pump(kDoubleTapMinTime);
      await tester.tap(byTestId(TestIds.photoViewerPage(1)));
      await tester.pumpAndSettle();

      expect(zoomOf(tester, 1), '2.5x');

      await tester.tap(byTestId(TestIds.photoViewerPage(1)));
      await tester.pump(kDoubleTapMinTime);
      await tester.tap(byTestId(TestIds.photoViewerPage(1)));
      await tester.pumpAndSettle();

      expect(zoomOf(tester, 1), '1.0x');
    });

    testWidgets('a zoomed photo pans instead of changing the page', (
      WidgetTester tester,
    ) async {
      await openViewer(tester);

      await tester.tap(byTestId(TestIds.photoViewerPage(1)));
      await tester.pump(kDoubleTapMinTime);
      await tester.tap(byTestId(TestIds.photoViewerPage(1)));
      await tester.pumpAndSettle();
      expect(zoomOf(tester, 1), '2.5x');

      await tester.drag(
        byTestId(TestIds.photoViewerPage(1)),
        const Offset(-200, 0),
      );
      await tester.pumpAndSettle();

      // Still the same photo: the drag moved the picture, not the page.
      expect(textOfTestId(tester, TestIds.photoViewerCounterText), '1 of 3');
      expect(zoomOf(tester, 1), '2.5x');
    });

    testWidgets('changing the page puts the zoom back to 1x', (
      WidgetTester tester,
    ) async {
      await openViewer(tester);

      await tester.tap(byTestId(TestIds.photoViewerPage(1)));
      await tester.pump(kDoubleTapMinTime);
      await tester.tap(byTestId(TestIds.photoViewerPage(1)));
      await tester.pumpAndSettle();
      expect(zoomOf(tester, 1), '2.5x');

      // Zoom back out first, because a zoomed photo holds the drag.
      await tester.tap(byTestId(TestIds.photoViewerPage(1)));
      await tester.pump(kDoubleTapMinTime);
      await tester.tap(byTestId(TestIds.photoViewerPage(1)));
      await tester.pumpAndSettle();

      await tester.drag(
        byTestId(TestIds.photoViewerPage(1)),
        const Offset(-400, 0),
      );
      await tester.pumpAndSettle();

      expect(textOfTestId(tester, TestIds.photoViewerCounterText), '2 of 3');
      expect(zoomOf(tester, 2), '1.0x');
    });
  });

  group('swipe down', () {
    testWidgets('at 1x it closes the viewer', (WidgetTester tester) async {
      await openViewer(tester);

      await tester.fling(
        byTestId(TestIds.photoViewerPage(1)),
        const Offset(0, 300),
        1200,
      );
      await tester.pumpAndSettle();

      expect(byTestId(TestIds.photoViewerScreen), findsNothing);
      expect(byTestId(TestIds.diaryScreen), findsOneWidget);
    });

    testWidgets('zoomed in it does not close', (WidgetTester tester) async {
      await openViewer(tester);

      await tester.tap(byTestId(TestIds.photoViewerPage(1)));
      await tester.pump(kDoubleTapMinTime);
      await tester.tap(byTestId(TestIds.photoViewerPage(1)));
      await tester.pumpAndSettle();

      await tester.fling(
        byTestId(TestIds.photoViewerPage(1)),
        const Offset(0, 300),
        1200,
      );
      await tester.pumpAndSettle();

      expect(byTestId(TestIds.photoViewerScreen), findsOneWidget);
    });

    testWidgets('the close button always works', (WidgetTester tester) async {
      await openViewer(tester);

      await tester.tap(byTestId(TestIds.photoViewerPage(1)));
      await tester.pump(kDoubleTapMinTime);
      await tester.tap(byTestId(TestIds.photoViewerPage(1)));
      await tester.pumpAndSettle();

      await tester.tap(byTestId(TestIds.photoViewerCloseButton));
      await tester.pumpAndSettle();

      expect(byTestId(TestIds.photoViewerScreen), findsNothing);
    });
  });

  group('deleting a photo', () {
    testWidgets('one of three goes, and the viewer stays open', (
      WidgetTester tester,
    ) async {
      final TestAppParts parts = await openViewer(tester);
      await tester.tap(byTestId(TestIds.photoViewerDeleteButton));
      await tester.pumpAndSettle();

      expect(byTestId(TestIds.deletePhotoDialog), findsOneWidget);
      expect(
        textOfTestId(tester, TestIds.deletePhotoDialogMessageText),
        "It will be removed from this entry. You can't undo this.",
      );

      await tester.tap(byTestId(TestIds.deletePhotoDialogConfirmButton));
      await tester.pumpAndSettle();

      expect(byTestId(TestIds.photoViewerScreen), findsOneWidget);
      expect(textOfTestId(tester, TestIds.photoViewerCounterText), '1 of 2');
      expect(parts.farm.diaryEntryById('diary-2')?.photos, hasLength(2));
    });

    testWidgets('Cancel changes nothing', (WidgetTester tester) async {
      final TestAppParts parts = await openViewer(tester);
      await tester.tap(byTestId(TestIds.photoViewerDeleteButton));
      await tester.pumpAndSettle();
      await tester.tap(byTestId(TestIds.deletePhotoDialogCancelButton));
      await tester.pumpAndSettle();

      expect(textOfTestId(tester, TestIds.photoViewerCounterText), '1 of 3');
      expect(parts.farm.diaryEntryById('diary-2')?.photos, hasLength(3));
    });

    testWidgets('deleting the last one steps back a photo', (
      WidgetTester tester,
    ) async {
      await openViewer(tester, at: 3);
      await tester.tap(byTestId(TestIds.photoViewerDeleteButton));
      await tester.pumpAndSettle();
      await tester.tap(byTestId(TestIds.deletePhotoDialogConfirmButton));
      await tester.pumpAndSettle();

      expect(textOfTestId(tester, TestIds.photoViewerCounterText), '2 of 2');
    });

    testWidgets('the only photo of an entry with no note takes the entry', (
      WidgetTester tester,
    ) async {
      final TestAppParts parts = await openDiary(tester);
      // An entry with one photo and nothing written on it.
      await parts.farm.addDiaryEntry(
        owner: tomato,
        date: AppClock.today(),
        note: '',
        photos: const <PhotoRef>[PhotoRef.sample('leaf_healthy.png')],
      );
      await tester.pumpAndSettle();

      await tester.tap(byTestId(TestIds.diaryEntryPhoto(1, 1)));
      await tester.pumpAndSettle();
      await tester.tap(byTestId(TestIds.photoViewerDeleteButton));
      await tester.pumpAndSettle();

      expect(
        textOfTestId(tester, TestIds.deletePhotoDialogMessageText),
        'This is the last photo, and the entry has no note, so the whole '
        'entry will be removed.',
      );

      await tester.tap(byTestId(TestIds.deletePhotoDialogConfirmButton));
      await tester.pumpAndSettle();

      expect(byTestId(TestIds.photoViewerScreen), findsNothing);
      expect(find.text('Entry deleted.'), findsOneWidget);
      expect(parts.farm.diaryCount(tomato), 3);
    });

    testWidgets('the last photo of an entry with a note keeps the entry', (
      WidgetTester tester,
    ) async {
      final TestAppParts parts = await openDiary(tester);
      await parts.farm.addDiaryEntry(
        owner: tomato,
        date: AppClock.today(),
        note: 'Something written',
        photos: const <PhotoRef>[PhotoRef.sample('leaf_healthy.png')],
      );
      await tester.pumpAndSettle();

      await tester.tap(byTestId(TestIds.diaryEntryPhoto(1, 1)));
      await tester.pumpAndSettle();
      await tester.tap(byTestId(TestIds.photoViewerDeleteButton));
      await tester.pumpAndSettle();

      expect(
        textOfTestId(tester, TestIds.deletePhotoDialogMessageText),
        "It will be removed from this entry. You can't undo this.",
      );

      await tester.tap(byTestId(TestIds.deletePhotoDialogConfirmButton));
      await tester.pumpAndSettle();

      expect(find.text('Photo deleted.'), findsOneWidget);
      expect(parts.farm.diaryCount(tomato), 4);
    });
  });
}
