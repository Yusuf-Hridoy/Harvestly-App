import 'package:flutter_test/flutter_test.dart';
import 'package:harvestly/data/demo_accounts.dart';
import 'package:harvestly/data/diary_models.dart';
import 'package:harvestly/features/diary/diary_entry_form_screen.dart';
import 'package:harvestly/features/diary/diary_screen.dart';
import 'package:harvestly/shared/logic/app_clock.dart';
import 'package:harvestly/shared/testing/test_ids.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/pump_harvestly_app.dart';

/// Today for every test here: Wednesday 25 November 2026.
final DateTime _today = DateTime(2026, 11, 25, 9);

const DiaryOwner tomato = DiaryOwner.crop(fieldId: 'field-2', cropId: 'crop-4');

Future<TestAppParts> openTomato(WidgetTester tester) async {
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
  return parts;
}

Future<TestAppParts> openTomatoDiary(WidgetTester tester) async {
  final TestAppParts parts = await openTomato(tester);
  await tester.tap(byTestId(TestIds.cropDetailDiarySeeAllLink));
  await tester.pumpAndSettle();
  return parts;
}

void main() {
  setUp(() => AppClock.useFixed(_today));
  tearDown(AppClock.useRealClock);

  group('Crop detail', () {
    testWidgets('it shows the two buttons and the newest two entries', (
      WidgetTester tester,
    ) async {
      await openTomato(tester);

      expect(byTestId(TestIds.cropDetailLeafCheckButton), findsOneWidget);
      expect(byTestId(TestIds.cropDetailAddDiaryButton), findsOneWidget);
      expect(find.text('See all 3'), findsOneWidget);
      expect(byTestId(TestIds.cropDetailDiaryPreview(1)), findsOneWidget);
      expect(byTestId(TestIds.cropDetailDiaryPreview(2)), findsOneWidget);
      // Only two, however many there are.
      expect(byTestId(TestIds.cropDetailDiaryPreview(3)), findsNothing);
    });

    testWidgets('the newest entry comes first, with its leaf chip', (
      WidgetTester tester,
    ) async {
      await openTomato(tester);

      expect(
        find.text('Brown spots on lower leaves. Removed 4 leaves.'),
        findsOneWidget,
      );
      expect(find.text('Leaf spot · 82%'), findsOneWidget);
    });

    testWidgets('a crop with no entries says so', (WidgetTester tester) async {
      await pumpHarvestlyApp(tester, startAccount: DemoAccounts.farmer);
      await tester.tap(byTestId(TestIds.tabFieldsButton));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Field 1 · North plot'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Spinach'));
      await tester.pumpAndSettle();

      expect(byTestId(TestIds.cropDetailDiaryEmptyText), findsOneWidget);
      expect(find.text('See all 0'), findsOneWidget);
      expect(byTestId(TestIds.cropDetailDiaryPreview(1)), findsNothing);
    });

    testWidgets('See all opens the diary', (WidgetTester tester) async {
      await openTomatoDiary(tester);

      expect(byTestId(TestIds.diaryScreen), findsOneWidget);
      expect(textOfTestId(tester, TestIds.diaryTitleText), 'Diary · Tomato');
    });
  });

  group('the diary list', () {
    testWidgets('it counts the entries and puts the newest first', (
      WidgetTester tester,
    ) async {
      await openTomatoDiary(tester);

      expect(
        textOfTestId(tester, TestIds.diaryCountText),
        '3 entries · newest first',
      );
      expect(textOfTestId(tester, TestIds.diaryEntryDate(1)), '20 Nov 2026');
      expect(textOfTestId(tester, TestIds.diaryEntryDate(2)), '12 Nov 2026');
      expect(byTestId(TestIds.diaryEntry(3)), findsOneWidget);
    });

    testWidgets('one entry reads "1 entry"', (WidgetTester tester) async {
      await pumpHarvestlyApp(tester, startAccount: DemoAccounts.farmer);
      await tester.tap(byTestId(TestIds.tabAnimalsButton));
      await tester.pumpAndSettle();
      await tester.tap(byTestId(TestIds.animalsListItem(1)));
      await tester.pumpAndSettle();
      await tester.tap(byTestId(TestIds.groupDetailDiaryButton));
      await tester.pumpAndSettle();

      expect(textOfTestId(tester, TestIds.diaryTitleText), 'Diary · Flock A');
      expect(
        textOfTestId(tester, TestIds.diaryCountText),
        '1 entry · newest first',
      );
    });

    testWidgets('an entry shows up to three photos', (
      WidgetTester tester,
    ) async {
      await openTomatoDiary(tester);

      // diary-2 has three.
      expect(byTestId(TestIds.diaryEntryPhoto(2, 1)), findsOneWidget);
      expect(byTestId(TestIds.diaryEntryPhoto(2, 3)), findsOneWidget);
      // diary-1 has one.
      expect(byTestId(TestIds.diaryEntryPhoto(1, 1)), findsOneWidget);
      expect(byTestId(TestIds.diaryEntryPhoto(1, 2)), findsNothing);
      // diary-3 has none.
      expect(byTestId(TestIds.diaryEntryPhoto(3, 1)), findsNothing);
    });

    testWidgets('tapping a card opens it for editing', (
      WidgetTester tester,
    ) async {
      await openTomatoDiary(tester);
      await tester.tap(byTestId(TestIds.diaryEntry(3)));
      await tester.pumpAndSettle();

      expect(byTestId(TestIds.diaryFormScreen), findsOneWidget);
      expect(
        textOfTestId(tester, TestIds.diaryFormTitleText),
        'Edit diary entry',
      );
      expect(find.text('Planted 40 seedlings in two rows.'), findsOneWidget);
    });

    testWidgets('a group with no entries shows the empty state', (
      WidgetTester tester,
    ) async {
      await pumpHarvestlyApp(tester, startAccount: DemoAccounts.farmer);
      await tester.tap(byTestId(TestIds.tabAnimalsButton));
      await tester.pumpAndSettle();
      await tester.tap(byTestId(TestIds.animalsListItem(2)));
      await tester.pumpAndSettle();
      await tester.tap(byTestId(TestIds.groupDetailDiaryButton));
      await tester.pumpAndSettle();

      expect(byTestId(TestIds.diaryEmptyState), findsOneWidget);
      expect(find.text(DiaryScreen.emptyTitle), findsOneWidget);
      expect(find.text(DiaryScreen.emptyMessage), findsOneWidget);
      expect(byTestId(TestIds.diaryEmptyNewButton), findsOneWidget);
    });
  });

  group('a harvested crop', () {
    Future<TestAppParts> harvestTomato(WidgetTester tester) async {
      final TestAppParts parts = await openTomato(tester);
      await parts.farm.harvestCrop(
        fieldId: 'field-2',
        cropId: 'crop-4',
        amountKg: 12,
      );
      await tester.pumpAndSettle();
      // Crop detail holds its last copy of a harvested crop, so the way
      // to the Past harvests row is back to the field.
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      return parts;
    }

    testWidgets('its diary opens read-only from the past harvest row', (
      WidgetTester tester,
    ) async {
      await harvestTomato(tester);
      await tester.tap(byTestId(TestIds.fieldDetailPastHarvestItem(1)));
      await tester.pumpAndSettle();

      expect(
        textOfTestId(tester, TestIds.diaryTitleText),
        'Diary · Tomato (harvested)',
      );
      expect(byTestId(TestIds.diaryNewEntryButton), findsNothing);
    });

    testWidgets('tapping a card does nothing, but a photo still opens', (
      WidgetTester tester,
    ) async {
      await harvestTomato(tester);
      await tester.tap(byTestId(TestIds.fieldDetailPastHarvestItem(1)));
      await tester.pumpAndSettle();

      await tester.tap(byTestId(TestIds.diaryEntry(3)));
      await tester.pumpAndSettle();
      expect(byTestId(TestIds.diaryFormScreen), findsNothing);

      await tester.tap(byTestId(TestIds.diaryEntryPhoto(1, 1)));
      await tester.pumpAndSettle();
      expect(byTestId(TestIds.photoViewerScreen), findsOneWidget);
      // Nothing can be deleted from a harvested crop's diary.
      expect(byTestId(TestIds.photoViewerDeleteButton), findsNothing);
    });
  });

  group('the entry form', () {
    Future<TestAppParts> openNew(WidgetTester tester) async {
      final TestAppParts parts = await openTomatoDiary(tester);
      await tester.tap(byTestId(TestIds.diaryNewEntryButton));
      await tester.pumpAndSettle();
      return parts;
    }

    testWidgets('a new entry starts empty and dated today', (
      WidgetTester tester,
    ) async {
      await openNew(tester);

      expect(
        textOfTestId(tester, TestIds.diaryFormTitleText),
        'New diary entry',
      );
      expect(find.text('25 Nov 2026'), findsOneWidget);
      expect(textOfTestId(tester, TestIds.diaryFormNoteCounterText), '0/300');
      expect(
        textOfTestId(tester, TestIds.diaryFormPhotosCountText),
        'Photos · 0 of 3',
      );
      expect(byTestId(TestIds.diaryFormAddPhotoTile), findsOneWidget);
      expect(byTestId(TestIds.diaryFormDeleteButton), findsNothing);
    });

    testWidgets('nothing written and no photo is refused', (
      WidgetTester tester,
    ) async {
      await openNew(tester);
      await tester.tap(byTestId(TestIds.diaryFormSaveButton));
      await tester.pumpAndSettle();

      expect(
        textOfTestId(tester, TestIds.diaryFormNoteErrorText),
        DiaryEntryFormScreen.emptyError,
      );
      expect(byTestId(TestIds.diaryFormScreen), findsOneWidget);
    });

    testWidgets('spaces alone do not count as a note', (
      WidgetTester tester,
    ) async {
      await openNew(tester);
      await tester.enterText(byTestId(TestIds.diaryFormNoteInput), '   ');
      await tester.pumpAndSettle();
      await tester.tap(byTestId(TestIds.diaryFormSaveButton));
      await tester.pumpAndSettle();

      expect(byTestId(TestIds.diaryFormNoteErrorText), findsOneWidget);
    });

    testWidgets('the counter follows what was typed', (
      WidgetTester tester,
    ) async {
      await openNew(tester);
      await tester.enterText(
        byTestId(TestIds.diaryFormNoteInput),
        'Leaves look better',
      );
      await tester.pumpAndSettle();

      expect(textOfTestId(tester, TestIds.diaryFormNoteCounterText), '18/300');
    });

    testWidgets('typing stops at 300', (WidgetTester tester) async {
      await openNew(tester);
      await tester.enterText(byTestId(TestIds.diaryFormNoteInput), 'a' * 400);
      await tester.pumpAndSettle();

      expect(textOfTestId(tester, TestIds.diaryFormNoteCounterText), '300/300');
    });

    testWidgets('a note on its own saves', (WidgetTester tester) async {
      final TestAppParts parts = await openNew(tester);
      await tester.enterText(
        byTestId(TestIds.diaryFormNoteInput),
        'Watered well',
      );
      await tester.pumpAndSettle();
      await tester.tap(byTestId(TestIds.diaryFormSaveButton));
      await tester.pumpAndSettle();

      expect(find.text('Entry added.'), findsOneWidget);
      expect(parts.farm.diaryCount(tomato), 4);
      expect(
        textOfTestId(tester, TestIds.diaryCountText),
        '4 entries · newest first',
      );
    });

    testWidgets('editing an entry says updated', (WidgetTester tester) async {
      final TestAppParts parts = await openTomatoDiary(tester);
      await tester.tap(byTestId(TestIds.diaryEntry(3)));
      await tester.pumpAndSettle();
      await tester.enterText(byTestId(TestIds.diaryFormNoteInput), 'Changed');
      await tester.pumpAndSettle();
      await tester.tap(byTestId(TestIds.diaryFormSaveButton));
      await tester.pumpAndSettle();

      expect(find.text('Entry updated.'), findsOneWidget);
      expect(parts.farm.diaryEntryById('diary-3')?.note, 'Changed');
    });

    testWidgets('an entry from a leaf check shows its chip', (
      WidgetTester tester,
    ) async {
      await openTomatoDiary(tester);
      await tester.tap(byTestId(TestIds.diaryEntry(1)));
      await tester.pumpAndSettle();

      expect(byTestId(TestIds.diaryFormLeafChip), findsOneWidget);
      expect(find.text('Leaf spot · 82%'), findsOneWidget);
    });

    testWidgets('three photos fill the form and turn the buttons off', (
      WidgetTester tester,
    ) async {
      await openTomatoDiary(tester);
      // diary-2 already has three.
      await tester.tap(byTestId(TestIds.diaryEntry(2)));
      await tester.pumpAndSettle();

      expect(
        textOfTestId(tester, TestIds.diaryFormPhotosCountText),
        'Photos · 3 of 3',
      );
      expect(byTestId(TestIds.diaryFormPhoto(3)), findsOneWidget);
      expect(byTestId(TestIds.diaryFormAddPhotoTile), findsNothing);
      expect(
        tester
            .widget<OutlinedButton>(
              find.descendant(
                of: byTestId(TestIds.diaryFormCameraButton),
                matching: find.byType(OutlinedButton),
              ),
            )
            .onPressed,
        isNull,
      );
    });

    testWidgets('a photo can be taken off, and the Add tile comes back', (
      WidgetTester tester,
    ) async {
      await openTomatoDiary(tester);
      await tester.tap(byTestId(TestIds.diaryEntry(2)));
      await tester.pumpAndSettle();

      await tester.tap(byTestId(TestIds.diaryFormPhotoRemove(3)));
      await tester.pumpAndSettle();

      expect(
        textOfTestId(tester, TestIds.diaryFormPhotosCountText),
        'Photos · 2 of 3',
      );
      expect(byTestId(TestIds.diaryFormAddPhotoTile), findsOneWidget);
    });

    testWidgets('the Add tile offers camera or gallery', (
      WidgetTester tester,
    ) async {
      await openNew(tester);
      await tester.tap(byTestId(TestIds.diaryFormAddPhotoTile));
      await tester.pumpAndSettle();

      expect(byTestId(TestIds.photoSourceSheet), findsOneWidget);
      expect(byTestId(TestIds.photoSourceCameraOption), findsOneWidget);
      expect(byTestId(TestIds.photoSourceGalleryOption), findsOneWidget);
    });

    testWidgets('leaving with changes asks first', (WidgetTester tester) async {
      await openNew(tester);
      await tester.enterText(byTestId(TestIds.diaryFormNoteInput), 'Half');
      await tester.pumpAndSettle();
      await tester.tap(byTestId(TestIds.diaryFormCancelButton));
      await tester.pumpAndSettle();

      expect(byTestId(TestIds.discardDialog), findsOneWidget);

      await tester.tap(byTestId(TestIds.discardDialogKeepButton));
      await tester.pumpAndSettle();
      expect(byTestId(TestIds.diaryFormScreen), findsOneWidget);

      await tester.tap(byTestId(TestIds.diaryFormCancelButton));
      await tester.pumpAndSettle();
      await tester.tap(byTestId(TestIds.discardDialogDiscardButton));
      await tester.pumpAndSettle();
      expect(byTestId(TestIds.diaryScreen), findsOneWidget);
    });

    testWidgets('leaving with nothing changed just goes', (
      WidgetTester tester,
    ) async {
      await openNew(tester);
      await tester.tap(byTestId(TestIds.diaryFormCancelButton));
      await tester.pumpAndSettle();

      expect(byTestId(TestIds.discardDialog), findsNothing);
      expect(byTestId(TestIds.diaryScreen), findsOneWidget);
    });

    testWidgets('deleting an entry asks, then removes it', (
      WidgetTester tester,
    ) async {
      final TestAppParts parts = await openTomatoDiary(tester);
      await tester.tap(byTestId(TestIds.diaryEntry(3)));
      await tester.pumpAndSettle();
      await tester.tap(byTestId(TestIds.diaryFormDeleteButton));
      await tester.pumpAndSettle();

      expect(byTestId(TestIds.deleteEntryDialog), findsOneWidget);
      expect(
        textOfTestId(tester, TestIds.deleteEntryDialogMessageText),
        "This entry and its photos will be removed. You can't undo this.",
      );

      await tester.tap(byTestId(TestIds.deleteEntryDialogConfirmButton));
      await tester.pumpAndSettle();

      expect(find.text('Entry deleted.'), findsOneWidget);
      expect(parts.farm.diaryCount(tomato), 2);
    });
  });
}
