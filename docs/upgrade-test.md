# Upgrade tests

One section per release, newest last.

## Phase 2 to Phase 3

This checks that a real user who already had Harvestly keeps their fields and
crops when they update, and gets the new animal groups without doing anything.

Run it again whenever the saved data format changes.

### What is being checked

Phase 2 saved one key per account, `farm_data_<email>`, holding only fields:

```json
{ "fields": [ ... ] }
```

Phase 3 saves the same key with a version number and the animal groups:

```json
{ "schemaVersion": 2, "fields": [ ... ], "animals": [ ... ] }
```

Saved data with no `schemaVersion` is read as version 1. Its fields are kept
exactly as they are, the account's sample animals are added, and the whole
thing is written back as version 2 straight away. The rules live in
`lib/data/farm_storage.dart` and are covered by `test/farm_storage_test.dart`.

### Steps

1. Remove any older copy:

   ```
   adb uninstall com.harvestly.app
   ```

2. Install the Phase 2 APK (see the note on signing below):

   ```
   adb install harvestly-v0.2.0.apk
   ```

3. Open the app, tap **Use farmer**, turn **Remember me** on, and log in.
   Then go to **Fields**, add a field named `Upgrade check`, size `0.2`, soil
   `Loam`, and add one `Radish` crop to it. Close the app.

4. Install the new APK over the old one, **without uninstalling**:

   ```
   adb install -r build/app/outputs/flutter-apk/app-release.apk
   ```

5. Open the app. It must still be logged in, Fields must show the 4 sample
   fields plus `Upgrade check` with its Radish, and Animals must show the 4
   sample groups.

### Result: passed

Run on 24 Nov 2026, emulator `Harvestly` (Android 16, API 36),
Flutter 3.50.1.

| Step | What happened |
| --- | --- |
| 1 | `adb uninstall com.harvestly.app` → `Success` |
| 2 | Phase 2 installed. `dumpsys` reported `versionName=0.2.0`, `versionCode=2` |
| 3 | Logged in as the farmer with Remember me on (the dump shows the checkbox `checked="true"`). Added `Upgrade check`, 0.2 acre, Loam, with one Radish crop. Closed the app, reopened it: it went straight to Home and Fields read `5 fields`, so Phase 2 had saved both the session and the field |
| 4 | `adb install -r ...app-release.apk` → `Success`. `dumpsys` then reported `versionName=0.3.0`, `versionCode=3` |
| 5 | Opened the app: still logged in, straight to Home, and the new Animal health card was there |

What the dumps after the upgrade show:

- `docs/ui-dumps/upgrade_fields.xml` — `fields_count_text` is `5 fields`, with
  `Field 1 · North plot`, `Field 2 · South bed`, `Field 3 · Bean rows`,
  `Field 4 · Pond side` and, after a scroll, `Upgrade check` with the stage
  chip `Seedling`. Opening it shows `Upgrade check`, `0.2 acre · Loam` and the
  crop `Radish`, exactly as Phase 2 saved them.
- `docs/ui-dumps/upgrade_animals.xml` — the 4 sample groups the account could
  not have had before: `Flock A` (18 eggs today), `Duck pond` (4 eggs today),
  `Goat herd` (3.5 L milk today) and `Cow shed` (14.0 L milk today), with the
  chips `All 4`, `Birds 2`, `Goats 1`, `Cows 1`.

Nothing was lost, nothing had to be set up again, and no empty farm appeared.

### Note on signing, and which APK was used

When this test was first run, neither APK could be installed over the other:

```
INSTALL_FAILED_UPDATE_INCOMPATIBLE: Existing package com.harvestly.app
signatures do not match newer version; ignoring!
```

The cause was the release signing config. `android/app/build.gradle.kts` signed
release builds with the **debug** key, and a debug key is not a fixed key: the
Android tools make a new one on any machine that does not already have
`~/.android/debug.keystore`. A GitHub Actions runner is a fresh machine every
time, so every CI build was signed by a different key, and Android would not
treat any of them as an update of the one before. The same went for an APK
built here against one built by CI.

So the Phase 2 side of this test was built from the Phase 2 commit itself
(`63bb794`, `version: 0.2.0+2`) on this machine, which put both APKs under one
key. The saved data and the migration path are the same either way: what
Phase 2 writes does not depend on who signed it.

The release APK from
`https://github.com/Yusuf-Hridoy/Harvestly-App/releases/download/v0.2.0-build.2/harvestly.apk`
was downloaded first and is kept outside the repository. It was installed and
checked by hand as well, and it saves the same Phase 2 data.

#### The fix

Release builds now use one fixed key. `android/app/build.gradle.kts` reads it
from `android/key.properties` if that file is there, and otherwise from the
environment variables `HARVESTLY_KEYSTORE_PATH`,
`HARVESTLY_KEYSTORE_PASSWORD`, `HARVESTLY_KEY_ALIAS` and
`HARVESTLY_KEY_PASSWORD`. The release workflow decodes the keystore from the
`HARVESTLY_KEYSTORE_BASE64` secret and passes those four values in, and the
job stops before building if the secret is missing. If no key is found at all
the build still works, falls back to the debug key, and prints a Gradle
warning starting with `Harvestly signing:` saying the APK must not be
published.

The keystore, `key.properties` and any `*.jks` or `*.keystore` file are
git-ignored and never go in the repository. See the **Signing** part of the
README.

From the next release on, a published APK can be installed straight over the
one before it, so this test no longer needs a locally rebuilt old APK.

## Phase 3 to Phase 4

Phase 4 adds tasks, so the saved shape goes from version 2 to version 3:

```json
{ "schemaVersion": 3, "fields": [ ... ], "animals": [ ... ], "tasks": [ ... ] }
```

Version 2 data keeps its fields and its animal groups exactly as they are,
and the account's sample tasks are added, because Phase 3 could not have any.
Version 1 data, from Phase 2, gains both the animals and the tasks in one
step. The rules live in `lib/data/farm_storage.dart` and are covered by
`test/farm_storage_v3_test.dart`.

Both APKs are signed with the real release key now, so `adb install -r`
works with no signature error and nothing has to be rebuilt by hand. That was
the whole point of the signing work between the two phases.

### Steps

1. `adb uninstall com.harvestly.app`
2. `adb install harvestly-v0.3.0.apk`
3. Log in as the farmer with **Remember me** on. Add a field named
   `Upgrade check 4`, size `0.3`, soil `Loam`, and an animal group named
   `Upgrade flock`, Hens, 5. Close the app and open it again.
4. `adb install -r build/app/outputs/flutter-apk/app-release.apk`
5. Open the app. It must still be logged in, the field and the group must
   still be there, and the Tasks tab must show the sample tasks.

### Result: passed

Run on 25 Nov 2026, emulator `Harvestly` (Android 16, API 36),
Flutter 3.50.1. Both APKs signed with certificate SHA-256
`3f9c6f62…fbdcb`.

| Step | What happened |
| --- | --- |
| 1 | `adb uninstall com.harvestly.app` → `Success` |
| 2 | Phase 3 installed. `dumpsys` reported `versionName=0.3.0`, `versionCode=3`. The dump shows the Remember me box `checked="true"` |
| 3 | Added `Upgrade check 4` (0.3 acre, Loam) and `Upgrade flock` (Hens, 5). Closed the app and reopened it: straight to Home, so Phase 3 had saved the session and both items |
| 4 | `adb install -r ...app-release.apk` → `Success`, with **no signature error**. `dumpsys` then reported `versionName=0.4.0`, `versionCode=4` |
| 5 | Still logged in. Fields read `5 fields` with `Upgrade check 4` and its `0.3 acre · Loam`. Animals showed `Upgrade flock` next to the 4 sample groups, chips `All 5`, `Birds 3`, `Goats 1`, `Cows 1`. Tasks, which the account could not have had before, showed `All 6`, `Fields 3`, `Animals 2`, `General 1` and the groups `Overdue · 1`, `Today · 3`, `Upcoming · 2`, `Done · 4` |

The dumps are `docs/ui-dumps/upgrade_fields.xml`,
`docs/ui-dumps/upgrade_field_detail.xml`, `docs/ui-dumps/upgrade_animals.xml`
and `docs/ui-dumps/upgrade_tasks.xml`.

Nothing was lost, nothing had to be set up again, and no empty farm appeared.

## Phase 4 to Phase 5

Phase 5 adds the photo diary, so the saved shape goes from version 3 to
version 4:

```json
{ "schemaVersion": 4, "fields": [ ... ], "animals": [ ... ], "tasks": [ ... ], "diary": [ ... ] }
```

Version 3 data keeps its fields, animal groups and tasks exactly as they are,
and the account's sample diary entries are added, because Phase 4 could not
have any. Older data is carried up through the same steps, so version 1 from
Phase 2 gains animals, tasks and the diary in one go. The rules live in
`lib/data/farm_storage.dart` and are covered by
`test/farm_storage_v4_test.dart`.

Photos are files, not part of the store, so there is nothing to upgrade on
disk. The sample diary entries point at pictures inside the app, which is why
they show after an upgrade with no files copied anywhere.

### Steps

1. `adb uninstall com.harvestly.app`
2. `adb install harvestly-v0.4.0.apk`
3. Log in as the farmer with **Remember me** on. Add a task named
   `Upgrade task 5`, due tomorrow, with a reminder at the due time, and allow
   notifications. Close the app and open it again.
4. `adb install -r build/app/outputs/flutter-apk/app-release.apk`
5. Open the app. It must still be logged in, the task and its reminder must
   still be there, and the crop Tomato must now show a Diary with the three
   sample entries.

### Result: passed

Run on 25 Nov 2026, emulator `Harvestly` (Android 16, API 36),
Flutter 3.50.1. Both APKs signed with certificate SHA-256
`3f9c6f62…fbdcb`.

| Step | What happened |
| --- | --- |
| 1 | `adb uninstall com.harvestly.app` → `Success` |
| 2 | Phase 4 installed. `dumpsys` reported `versionName=0.4.0`, `versionCode=4` |
| 3 | Added `Upgrade task 5`, due the next day with a reminder at the due time, and allowed notifications. Closed the app and opened it again: straight to Home, and `dumpsys alarm` listed 12 alarms for `com.harvestly.app` |
| 4 | `adb install -r ...app-release.apk` → `Success`, with **no signature error**. `dumpsys` then reported `versionName=0.5.0`, `versionCode=5` |
| 5 | Still logged in. Tasks read `All 7` with `Upgrade task 5` still there and its bell still on it, and `dumpsys alarm` listed 16 alarms, the extra ones being the reminders Phase 5 books for the sample tasks it now also reads. Crop detail for Tomato showed the new **Leaf check** and **Add to diary** buttons and a Diary card reading `See all 3`, and the diary itself read `3 entries · newest first`: `20 Nov 2026` with the chip `Leaf spot · 82%`, `12 Nov 2026` and `3 Oct 2026` |

The dumps are `docs/ui-dumps/upgrade5_tasks.xml`,
`docs/ui-dumps/upgrade5_crop_detail.xml` and
`docs/ui-dumps/upgrade5_diary.xml`.

Nothing was lost, no reminder was dropped, and the diary appeared on data
that had never had one.

## Phase 5 to Phase 6

This checks that a user who already had Harvestly keeps their diary entries
and the photo files behind them, and gets the money record with its sample
entries without doing anything.

### What is being checked

Phase 5 saved schema version 4. Phase 6 saves version 5, which adds one list:

```json
{ "schemaVersion": 5, "fields": [...], "groups": [...], "tasks": [...],
  "money": [ ... ] }
```

Version 4 data has no `money`, so the migration keeps everything that is
there and fills `money` with the sample entries for that account. Photos are
files, not data in the store, so the real question is whether the files
survive and the entries still point at them.

### Steps

1. `adb uninstall com.harvestly.app`
2. `adb install -r harvestly-phase5-0.5.0+5.apk`
3. Log in as the farmer. On Tomato (Field 2), add a diary entry with a photo
   taken with the camera.
4. `adb install -r build/app/outputs/flutter-apk/app-release.apk`
5. Open the app. The entry and its photo must still be there, and Money must
   show the sample entries.

### Result: passed

Run on 9 Dec 2026, emulator `Harvestly` (Android 16, API 36), Flutter 3.50.1.
Both APKs signed with the same release certificate.

| Step | What happened |
| --- | --- |
| 1 | `adb uninstall com.harvestly.app` → `Success` |
| 2 | Phase 5 installed. `dumpsys` reported `versionName=0.5.0`, `versionCode=5` |
| 3 | Added a diary entry on Tomato dated `9 Dec 2026`, note "Camera photo before upgrade", with one photo from the emulator's camera. Crop detail then read `See all 4` |
| 4 | `adb install -r ...app-release.apk` → `Success`, with **no signature error**. `dumpsys` then reported `versionName=0.6.0`, `versionCode=6` |
| 5 | Still every earlier record: Tomato's diary read `4 entries · newest first` with `9 Dec 2026` and "Camera photo before upgrade" on top, and the photo opened full screen (`photo_viewer_counter_text` = `1 of 1`), so the file came through the migration. Money opened on `December 2026` with Income `Tk 18,650`, Expenses `Tk 6,250`, Profit `Tk 12,400` and `All 11` |

The dumps are `docs/ui-dumps/upgrade6_crop_detail.xml`,
`docs/ui-dumps/upgrade6_diary.xml`, `docs/ui-dumps/upgrade6_photo_viewer.xml`
and `docs/ui-dumps/upgrade6_money.xml`.

Nothing was lost, no photo file was removed, and the money record appeared on
data that had never had one.
