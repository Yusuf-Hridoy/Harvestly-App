# Harvestly QA pass 1 - bug log

Started 2026-12-15. Emulator: Harvestly, Android 16 (API 36), emulator-5554.
Baseline before any change: `flutter analyze` clean, `flutter test` 655 tests pass.

## Progress

Area pass (section 4):

- [x] A. Login, logout and accounts
- [x] B. Home
- [x] C. Fields and crops
- [x] D. Animals
- [x] E. Tasks and reminders
- [x] F. Camera, leaf check and diary
- [x] G. Money
- [x] H. Weather and farm location
- [x] I. Offline
- [x] J. Farming tips (WebView)
- [x] K. Settings

Cross-screen pass (section 5):

- [x] Numbers agree everywhere
- [x] Deleting something that other things point to
- [x] Accounts stay apart
- [x] Deep links
- [x] Dates and time
- [x] App lifecycle
- [x] Stress

Finish (section 8):

- [x] All fixes in, analyze clean, format clean, tests pass
- [x] Release build regression pass
- [x] git status clean of key files

## Bugs

### B01 - Ghost tab-bar icons inside the Farming tips web view when the offline bar shows

- Area: J. Farming tips (WebView)
- Severity: Medium
- Account and setup: Farmer, light mode, font scale 1.0, emulator Harvestly API 36
- Steps:
  1. Log in as farmer@harvestly.test.
  2. Open More -> Farming tips. The tips index loads.
  3. Turn airplane mode on: `adb shell cmd connectivity airplane-mode enable`.
  4. Wait about 4 seconds for the offline bar to come in, then look just under the "Farming tips" app bar.
- Expected: the web page moves down with the rest of the screen and nothing else is drawn over it.
- Actual: a strip holding the five bottom-tab icons (home, grid, drop, check, dots) is drawn inside the web view, right under the app bar. It stays there. Turning airplane mode off again clears it.
- Evidence: screens/B01-tips-webview-ghost-tabbar.png
- Cause: Android draws the web view the fast way (texture layer hybrid composition). When the offline bar pushed the page down, the resized view kept the pixels that were there before - a strip of the tab bar - until something made it redraw. Any scroll cleared it.
- Fix: lib/features/tips/farming_tips_screen.dart: on Android the web view is now built with `AndroidWebViewWidgetCreationParams(displayWithHybridComposition: true)`, which redraws on resize.
- Test added: none. A platform web view is not built in a widget test, so nothing in a test would ever show the stale strip. Checked by hand instead.
- Checked on emulator: yes, on both builds: opened Farming tips, turned airplane mode on, no strip (docs/qa/screens/B01-after-fix.png); then off, opened both articles, the Wikipedia link and the offline error page, all fine.
- Status: Fixed

### B02 - "Reset demo data" says it only puts fields and crops back

- Area: K. Settings
- Severity: Low
- Account and setup: any account
- Steps:
  1. Open More and scroll to Demo data.
  2. Read the line under "Reset demo data".
- Expected: the line says what the reset really does. `FarmRepository.resetToSample` puts fields, animals, tasks, diary and money back, and empties the account's photo folder; README says the same.
- Actual: it says "Put this account's fields and crops back to the start."
- Evidence: text in lib/features/settings/settings_screen.dart
- Cause: The line was written in Phase 2, when the reset only put fields and crops back. Later phases added animals, tasks, diary, money and the photo folder to `FarmRepository.resetToSample`, and the line stayed as it was.
- Fix: lib/features/settings/settings_screen.dart: the line now reads "Put this account's farm back to the start: fields, animals, tasks, diary and money."
- Test added: test/crop_flow_test.dart - "the reset row says everything the reset puts back".
- Checked on emulator: yes: reset the poultry account and the farmer account, both went back to sample in every area.
- Status: Fixed

### B03 - Animal card name is cut to a few letters at large text size

- Area: D. Animals
- Severity: Medium
- Account and setup: farmer account, phone text size set to 1.3 (`adb shell settings put system font_scale 1.3`)
- Steps:
  1. Set the phone text size to 1.3.
  2. Open the Animals tab.
- Expected: the group name stays readable. It is the main thing on the card.
- Actual: the names read "Duck p...", "Goat h...", "Cow s...". The right-hand line ("Nothing logged today") takes the width it wants and squeezes the name.
- Evidence: docs/qa/screens/B03-animals-card-name-cut-big-text.png
- Cause: In lib/features/animals/widgets/group_card.dart the today text was a plain `Text` in the `Row`, so it took its whole width first and the `Expanded` name column got what was left.
- Fix: lib/features/animals/widgets/group_card.dart: the name column is `Expanded(flex: 3)` and the today text is `Flexible(flex: 2)`, so the name keeps the bigger share and a long today line wraps.
- Test added: test/animals_screen_test.dart - "the group name keeps the bigger half at a big text size". It fails on the old card and passes on the new one.
- Checked on emulator: yes, on the release build: text size 1.3, Animals tab, all four names whole ("Flock A", "Duck pond", "Goat herd", "Cow shed").
- Status: Fixed


### B04 - "Sell milk" shows an egg hint in the quantity box

- Area: G. Money
- Severity: Low
- Account and setup: farmer account
- Steps:
  1. Open Animals, then Goat herd.
  2. Add some milk with +, then tap "Sell milk".
- Expected: the quantity hint fits a milk sale.
- Actual: the money form opens with the Milk chip picked and the Goat herd link, but the quantity box hints "120 eggs".
- Evidence: docs/qa/screens/B04-sell-milk-egg-hint.png
- Cause: lib/features/money/money_entry_form_screen.dart had one fixed hint, `120 eggs`, for every entry, whatever was being sold.
- Fix: lib/data/money_models.dart adds `MoneyCategory.quantityHint` (milk "10 litres", crops "25 kg", animals "2 goats", feed "3 bags", everything else "120 eggs"); the form uses the chosen category's hint.
- Test added: test/money_screens_test.dart - "Sell milk hints litres, not eggs, in the quantity box".
- Checked on emulator: yes, on the release build: Sell milk from the cow shed hints "10 litres"; Sell eggs from Flock A still hints "120 eggs".
- Status: Fixed


### B05 - Logging out from deep inside a tab lands the next login on that tab, not Home

- Area: A. Login and logout
- Severity: Medium
- Account and setup: any account, then a second account
- Steps:
  1. Log in as the poultry account.
  2. Open Animals, then a group, so the route is /animals/group-1.
  3. Open More and log out.
  4. Log in again.
- Expected: login lands on Home.
- Actual: login lands on the Animals list. The same happens from any deep route: the logout put that path in the login link's `from` and the next login follows it. Logging out from a tab root (Fields, More) lands on Home as it should.
- Evidence: steps above, repeated twice
- Cause: lib/app/app_router.dart put the current path into the login link (`/login?from=...`) whenever a logged-out user was redirected. That is right for a link opened while logged out, but a log out goes through the same redirect, so the screen the user left was carried into the next login - even a different account's.
- Fix: lib/app/app_router.dart keeps the set of paths seen while logged in. A log out sends one path per open tab to the login screen, and none of them goes into the login link, so the next login starts at Home. A link opened after the log out is still followed, and the set is emptied at the next login.
- Test added: test/deep_links_test.dart - "logging out deep inside a tab still lands login on Home", "logging out from another tab still lands login on Home" and "a link opened after a log out is still followed".
- Checked on emulator: yes, on the release build: opened a group, logged out from More, logged in - Home; same through a deep link to the group - Home; and a link to task-4 opened while logged out still opened that task after login. The first try of this fix passed its widget test but still landed on Animals on the phone, which is how the second tab's path was found.
- Status: Fixed

### B06 - An app left open does not notice midnight

- Area: Section 5, dates and time
- Severity: Medium
- Account and setup: farmer account, app open on Home
- Steps:
  1. Open Home.
  2. Move the phone clock past midnight (`adb shell cmd alarm set-time` to 31 Dec 2026 23:59:50, then wait).
  3. Leave the app open and watch the date line. Switch tabs and come back.
- Expected: at midnight the date line and the Today and Overdue groups follow the new day.
- Actual: Home still says "Thursday, 31 December" after the phone has gone to 1 January, and switching tabs does not refresh it. Only something that rebuilds the screen - sending the app to the background and back, or changing the data - picks up the new day.
- Evidence: steps above; `home_date_text` read "Thursday, 31 December" with `adb shell date` reading "Fri Jan  1 00:00:10 +06 2027"
- Cause: Home and Tasks read `AppClock.today()` while they build, and nothing makes them build again at midnight.
- Fix: new lib/shared/logic/new_day_rebuild.dart holds a `NewDayRebuild` mixin that waits for midnight and builds the screen again, then waits for the next one. Home and Tasks use it. Home also read `DateTime.now()` straight, which went around the one clock the rest of the app uses, so it now reads `AppClock.now()`.
- Test added: test/new_day_rebuild_test.dart - "a screen left open follows the new day" and "it keeps following the days after that". Both fail without the mixin.
- Checked on emulator: yes: logged in at 23:59:40 on 1 Jan 2027 with the date line reading "Friday, 1 January", left the phone alone, and the line turned into "Saturday, 2 January" by itself.
- Status: Fixed


## Questions for Yusuf

These all work as built, so nothing was changed. They are design calls, not bugs.

1. **"1.5 acre", never "acres".** Field sizes always read "0.6 acre", "1.5 acre". It is the same everywhere and the tests lean on it, so it was left alone. Should the plural come back?
2. **The notifications bell on Home always shows 3.** The badge is a fixed "3" and tapping it says "Notifications come in a later phase." It shows the 3 even on the new account with an empty farm. Hide the bell until that phase?
3. **Only the Profit card on Home opens anything.** Fields, Crops growing and Eggs today look the same as Profit but do nothing when tapped. Should they open their tabs?
4. **The empty farm hides the weather card.** A brand new account sees no weather until it has a field. Is that wanted?
5. **Hatch and laying rates round down.** 8 of 12 hatched shows 66%, not 67%. Fine as a rule, but worth saying out loud.
6. **A task keeps saying "Snoozed until 1:18 AM" after that time has gone by.** The line stays on the task detail until the task is done. Should it drop away once the time has passed?
7. **CLAUDE.md says the only link out is en.wikipedia.org.** The Forecast screen's Open-Meteo credit opens open-meteo.com in the same web view, and `FarmingTipsScreen.allowedHosts` allows it. The rule in CLAUDE.md needs the second host added, or the credit needs to open some other way.
8. **Home's "Today's tasks" also lists tasks finished today.** The Tasks screen's Today group only has the open ones. It reads fine, but the two lists differ.
9. **The quantity hints added for B04** ("10 litres", "25 kg", "2 goats", "3 bags") are new words in the app. Change any of them if they do not sound right.
