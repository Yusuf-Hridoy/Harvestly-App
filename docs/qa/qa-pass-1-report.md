# Harvestly QA pass 1 - report

Date: 16 December 2026. Branch: main, nothing committed.
Emulator: Harvestly, Android 16 (API 36), 1080x2400, emulator-5554.
Builds tested: debug (most of the pass) and the release APK (regression pass).

## 1. How it went

Six bugs found, six fixed. No crash, no data loss, nothing that blocks a
main flow. The app is steady enough for Phase 7 and for the Appium tests.

| Severity | Found | Fixed | Open |
| --- | --- | --- | --- |
| Critical | 0 | 0 | 0 |
| High | 0 | 0 | 0 |
| Medium | 3 | 3 | 0 |
| Low | 3 | 3 | 0 |
| **Total** | **6** | **6** | **0** |

## 2. The bugs

| ID | Area | Severity | What was wrong | Status |
| --- | --- | --- | --- | --- |
| B01 | J. Farming tips | Medium | With the offline bar up, a strip of tab-bar icons stayed drawn inside the web view until the page was scrolled | Fixed |
| B02 | K. Settings | Low | "Reset demo data" said it only puts fields and crops back, while it also puts animals, tasks, diary and money back | Fixed |
| B03 | D. Animals | Medium | At text size 1.3 the group name was cut to a few letters ("Duck p...") because the today line took the width | Fixed |
| B04 | G. Money | Low | "Sell milk" opened the money form with the quantity hint "120 eggs" | Fixed |
| B05 | A. Login | Medium | Logging out from a screen inside a tab made the next login land on that tab instead of Home, even for another account | Fixed |
| B06 | Section 5, dates | Medium | An app left open did not notice midnight: Home kept yesterday's date and the Today and Overdue groups stayed as they were | Fixed |

Full steps, cause, fix, test and emulator check for each: `docs/qa/qa-pass-1-bug-log.md`.

## 3. Not fixed

Nothing was left unfixed. No bug needed a new package.

## 4. Questions for Yusuf

Nine design calls are listed at the end of the bug log: the singular "1.5
acre", the fixed "3" on the notifications bell, the three Home cards that do
not open anything, the hidden weather card on an empty farm, rates rounding
down, the snooze line that stays after its time, CLAUDE.md naming only
en.wikipedia.org while open-meteo.com is also allowed, Home listing tasks
finished today, and the wording of the new quantity hints.

The CLAUDE.md one matters most: the rule and the code disagree, and the code
is what Phase 6 shipped. Nothing in CLAUDE.md was changed.

## 5. What changed

**lib/app**
- `app_router.dart` - the login link no longer carries the screens the user
  had open at log out (B05).

**lib/data**
- `money_models.dart` - `MoneyCategory.quantityHint` (B04).

**lib/features**
- `animals/widgets/group_card.dart` - the name keeps the bigger share of the
  row (B03).
- `home/home_screen.dart` - reads `AppClock.now()` and follows the new day (B06).
- `money/money_entry_form_screen.dart` - the quantity hint follows the chosen
  category (B04).
- `settings/settings_screen.dart` - the reset line says what the reset does (B02).
- `tasks/tasks_screen.dart` - follows the new day (B06).
- `tips/farming_tips_screen.dart` - the Android web view is drawn with hybrid
  composition (B01).

**lib/shared**
- `logic/new_day_rebuild.dart` - new: the `NewDayRebuild` mixin (B06).

**test**
- `animals_screen_test.dart`, `crop_flow_test.dart`, `deep_links_test.dart`,
  `money_screens_test.dart` - one or more tests each for B03, B02, B05, B04.
- `new_day_rebuild_test.dart` - new: two tests for B06.

**docs**
- `docs/qa/qa-pass-1-bug-log.md`, `docs/qa/qa-pass-1-report.md`,
  `docs/qa/screens/` (four pictures).

**New test IDs:** none. No ID was renamed or removed, so `test_ids.dart` and
`test_ids.md` are untouched.

## 6. Analyze and tests

| | Before | After |
| --- | --- | --- |
| `flutter analyze` | No issues found! | No issues found! |
| `flutter test` | 655 passed | 663 passed |
| `dart format .` | no change | no change |

Eight new tests: two for B05's deep-link and tab cases plus one more for the
link after a log out, one for B03, one for B02, one for B04, two for B06.

## 7. Release build check

`flutter build apk --release` (22.8 MB), installed over a cleared app.

| Area | Result on release |
| --- | --- |
| A. Login and logout | Demo login works, log out asks first, login after a log out lands on Home, a link opened while logged out still opens after login |
| B. Home | 4 fields, 7 crops growing, 22 eggs, Tk 12,400 profit, 1 overdue task, date line right |
| C. Fields and crops | 4 fields, field detail "0.6 acre · Clay", crop detail "22 days left" and 40 days to grow |
| D. Animals | Four groups, Flock A "18 eggs today", + and - change the count and save it, names stay whole at text size 1.3 |
| E. Tasks | Overdue 1, Today 3, chips count 6 |
| F. Diary | Flock A diary shows its entry with the note |
| G. Money | 18,650 in, 6,250 out, 12,400 profit; "Sell milk" hints "10 litres" |
| H. Weather | Forecast loads, Today row with "Rain 0%" |
| I. Offline | Bar comes up on every tab, weather card says "You're offline", bar goes when the radio is back |
| J. Farming tips | Index and both articles open offline, no ghost strip with the bar up, Wikipedia link works online |
| K. Settings | Rows, "Version 0.6.0 (6)", new reset wording, theme choices |

Medium bugs were re-run on the release build: B01, B03, B04 and B05 all
behave. B02 is visible in the screenshot of More. B06 was checked on the
debug build by moving the phone clock past midnight; the clock is back on
automatic now.

## 8. What could not be tested, and why

- **Pinch zoom on the field map and double-tap zoom in the photo viewer.**
  `adb shell input` sends one finger and its taps are too slow for a
  double tap. Drag, single tap, swipe between photos and swipe-down to close
  were all tested instead.
- **A real camera.** The emulator has only its fake camera. The permission
  flow, the "camera is off" screen, the gallery path and the sample leaf
  photo were tested.
- **Real phone behaviour after a force stop.** `am force-stop` cancels
  Android's alarms, so a reminder cannot arrive after one. Reminders were
  checked with the process killed instead (`am kill`), which keeps them: the
  reminder arrived, both notification buttons worked.
- **iOS.** Harvestly is an Android app for this practice.
- **Signing and the release workflow.** Out of bounds for this pass; no file
  under `android/` with a key was opened, and `git status` shows none.

## 9. State left behind

- Nothing is committed and nothing is staged. `git status` lists the changed
  files above plus the new `docs/qa/` folder.
- The emulator has the release APK installed, logged in as the farmer, with
  the farm data back to the sample. The phone clock is on automatic, the text
  size is 1.0, rotation is automatic and airplane mode is off.
