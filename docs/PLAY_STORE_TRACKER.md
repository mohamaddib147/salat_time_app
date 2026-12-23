# Salat Time release tracker

The [release plan](PLAY_STORE_PLAN.md) defines the feature scope. Check a phase when its acceptance checks pass. Record the date, toolchain or device, and any remaining limitations below.

## Phase 1 baseline

Completed November 20, 2026 on Flutter 3.50.0 stable and Dart 3.14.0.

| Check | Status and evidence |
|---|---|
| Default Adhan asset | The repaired default file matches the bundled Makkah recording. The owner confirmed audible Adhan playback on the phone. Redistribution rights still need verification before publication. |
| Static analysis | Baseline run reported 25 deprecation notices, all info-level. Standard analysis still reports these. |
| Flutter tests | Reproduced the google_fonts 6.3.0 compilation failure. Upgraded to 6.3.3. All seven tests passed with Flutter 3.50.0 and Dart 3.14.0. CI now selects Flutter 3.50.0. |
| Android build | Passed November 20. Gradle 9.5.0, Android Gradle Plugin 9.3.1 and Kotlin 2.4.20 built the ARM64 debug APK after plugin toolchain alignment, a Kotlin compiler DSL update and reduced Gradle memory usage. The successful assembleDebug run used two workers and in-process Kotlin compilation. |
| Note 10+ | Installed the fresh debug APK with ADB keeping app data. Android reported a successful MainActivity launch on the SM-N976N. The owner opened Home and confirmed audible Quran and Adhan playback. Scheduled background Adhan is covered in Phase 5. |

## Phase 2 Android release identity

The Android application ID is `io.github.mohamaddib147.salattime`. Android treats the Phase 1 example package as a separate installation with separate preferences and widgets.

Release builds use the `upload` alias in `android/salat-time-upload.jks`. Gradle reads credentials from `android/key.properties`; paths in that file are relative to the Android project. Both files are excluded from Git. Keep a private, secure backup of both for future releases. Play Console app creation and upload-key registration are separate publication steps.

| Check | November 20 result |
|---|---|
| Release artifacts | Release bundle signature verified. Version-code-2 APK verified with the same Salat Time Upload certificate. All seven Flutter tests passed. |
| First install | Signed version code 1 installed and launched on the Note 10+. Android registered the renamed widget provider. |
| Release startup repair | Reproduced the immediate crash on the Note 10+. R8 removed the constructor Room uses for WorkManager. Added a targeted keep rule. Updated build 1 in place and verified a cold launch, a live process, and the Android permission prompt. The owner confirmed the repaired app opens and runs as intended. Regenerated build 2 APK and AAB with the fix. |
| Upgrade test | Reproduced on build 1: tapping the widget title opened the app, but tapping its blank area stayed on the launcher. Bound the tap action to the full widget. Installed signed build 2 over build 1 and rebuilt the AAB. Android confirmed the existing widget remained bound. Pending unlocked-phone checks: tap the same blank area, confirm Dark and the Al Imran 3:1 bookmark. |

The owner subsequently confirmed that Dark mode, the Al Imran 3:1 bookmark and the Arch Pill launcher check all passed on the Note 10+. This closes the Phase 2 handset checks.

## Phase 3 offline prayer calculation

The Dart calculator returns UTC instants for a requested civil date and coordinates, including Imsak and sunrise. It accepts the existing method IDs, an optional country code for a default method, and Hanafi or standard Asr. The reference tests use saved AlAdhan timings and run offline.

Across Beirut, London and Karachi, 53 of 54 prayer and sunrise times were within two minutes of the reference. London Asr on October 25 differed by three minutes. The dates were January 15, March 29 and October 25, 2026, covering both clock changes in Beirut and London. Additional tests cover Isha after midnight in Helsinki and Ramadan Isha in Makkah. All 19 Flutter tests passed. Phase 4 will connect the calculator to saved settings, Home, Calendar, widgets and alarm scheduling for the airplane-mode check.

## Phase 4 offline integration

Build 5 restores saved coordinates before Home requests GPS. Home, Calendar, widgets and Android alarms use the same adjusted prayer instants. Settings retains the calculation method and supports Hanafi Asr. Looking up a new city by name still uses the network. Manual cities display times in the device timezone.

On November 21 the signed release reopened on an API 36 emulator in airplane mode with Wi-Fi and device location off. For saved Beirut coordinates, Home, Calendar and Timetable showed Fajr at 5:03 AM on November 21. The November 22 Calendar row, all three widgets' next-prayer displays and the scheduled Android alarm agreed on 5:04 AM. Automated coverage includes manual-city restoration, offsets, midnight rollover and muted alarms. All 17 Flutter tests passed. Analysis reported the 25 existing deprecation notices. Build 5 then updated Build 4 in place on the Note 10+. With airplane mode on and no active network, the app cold-started. Home, Calendar and Timetable showed 5:03 AM for November 21 Fajr. Calendar, both placed widgets and the Android alarm agreed on 5:04 AM for November 22 Fajr. Wi-Fi was restored and reconnected after the check.

## Phase 5 Adhan reliability

Build 6 routes scheduled Adhan through one Android notification sound channel per recording. The Stop Adhan action cancels the notification in Android. The on-screen countdown refreshes without starting a second player. The scheduler checks mute settings when it sets alarms and again when an alarm fires. The one-minute test uses separate alarm IDs.

The signed release updated Build 5 in place on the Note 10+. Android logged one notification and one alarm audio stream with the screen off, then confirmed the Stop action cancelled the notification. Audio had already stopped when Android logged the action during that run. All 18 Flutter tests passed. Static analysis reported 25 existing deprecation notices.

After reboot and unlock, the Android 16 emulator logged its boot receiver and restored all five prayer alarm times without opening Salat Time. The Note 10+ disconnected from USB before its reboot check could be completed. The second Samsung handset still needs a device run.

On November 22 the Note 10+ reconnected over Wi-Fi. Before opening Salat Time, Android already had all five upcoming prayer alarms registered. Activity history showed no Salat Time foreground launch between the previous evening's reboot and this test. A second test confirmed Stop Adhan ended an active alarm audio stream and removed its notification.

The owner deferred the second Samsung handset test. The outstanding device checks can run later while Phase 6 proceeds.

## Phase 6 onboarding and Adhan reliability

Build 7 adds English and Arabic setup and a Settings page for Adhan reliability. Setup lets new users enable alerts, use GPS, or continue and choose a location later. Existing saved locations bypass setup. The reliability page shows permission status and today's remaining alarms, records the latest 20 alarm events, and runs a one-minute test with a separate alarm ID. Android can use approximate alarms when exact alarm access is off.

The Note 10+ updated in place. The reliability page showed notification and exact alarm access, battery optimisation, upcoming prayer times and recent events. The Arabic labels and prayer names appeared correctly. On the Android 16 emulator, fresh setup opened the notification prompt, the app's Alarms & reminders page and App info for battery settings. Both permission rows updated after granting access, and Continue to Home worked without requesting location. The one-minute test posted an Android notification and appeared in the event history. All 19 Flutter tests passed.

## Phase 7 pre-prayer reminders

Build 8 adds a global reminder lead time of Off, 5, 10, 15, 20 or 30 minutes and a switch for each prayer. Reminders are Off by default. They use the standard notification sound without vibration on a separate Android channel and follow the master notifications switch. Each reminder uses the adjusted prayer time, gets its own alarm ID and expires at the prayer time.

Automated coverage checks expired reminders, prayer switches, tomorrow's Fajr after Isha, changes to lead times and prayer offsets, cancellation and stale callbacks. On the Note 10+, selecting 20 minutes added an Isha reminder at 17:24 ahead of the unchanged 17:44 Adhan. Turning off Isha alone removed its reminder. The global Off test exposed a Gson signature stripped from the signed notification plugin. Build 8 now preserves the signature and isolates notification cancellation errors from alarm scheduling.

The corrected signed Build 8 updated the Note 10+ in place. Selecting 10 minutes registered five reminders, including Isha at 17:34. Selecting Off removed all five while keeping the Adhan alarms. Reminders were left Off after testing. The Android 16 emulator displayed “Isha is in 30 minutes” using the system notification sound channel with vibration disabled. The emulator also restored all five pending reminders on reboot without reopening Salat Time. Actual reminder delivery and reboot recovery were tested on the emulator. All 23 Flutter tests passed. Static analysis reported the same 26 deprecation notices as Build 7.

## Phase 8 Tasbih counter

Build 9 adds Tasbih to Home. It uses the Stitch bead ring, dhikr picker and reset confirmation with the app's light and dark themes. The guided preset advances through SubhanAllah ×33, Alhamdulillah ×33 and Allahu Akbar ×34. Single dhikr supports 33, 99 and custom targets. Free count works without a target.

Progress is saved locally. Undo works across a phrase or round boundary. Reset keeps completed rounds and clears the current round after confirmation. Changing presets confirms before starting a new session. Tasbih supports English and Arabic right-to-left layout and an optional haptic pulse.

All 26 Flutter tests passed. The Android emulator restored a count of 18 after a cold launch and rendered the counter in light and dark themes and the reset dialog in Arabic. The Note 10+ received signed Build 9 as an in-place update. Its lock screen prevented an interactive check, so the visual handset check, physical haptics and TalkBack remain unverified.

Build 10 renames the entry and screen to **ذكر**, adds **لا إله إلا الله** to Single dhikr, and saves user-entered phrases in the picker. Existing sessions retain their counts and preferences. On Build 9 the Note 10+ counted a tap without recording a vibration and had Android touch feedback turned off. The counter now uses short Android vibration pulses controlled by the screen's own vibration switch. All 27 Flutter tests passed, including custom phrase persistence and separate tap and completion pulses. Signed Build 10 installed in place on the Note 10+. The phone was locked, so physical vibration in Build 10 still needs confirmation.

Build 11 restores the Tasbih name to Home and the counter screen and uses **ذكر** for the phrase picker button. The **لا إله إلا الله** preset now follows the same language and chip styling as the other phrases. All 27 Flutter tests passed. Signed Build 11 installed in place on the Note 10+. After unlock, the Home shortcut, counter title, **ذكر** button and **La ilaha illa Allah** chip were verified. Physical vibration remains unconfirmed.

## Phase 9 Qibla compass

Build 12 adds Qibla next to Tasbih on Home. It uses the Stitch compass, status, location and calibration layouts with Salat Time's light and dark themes. The bearing and distance are calculated offline. Live direction uses Android's rotation sensor or accelerometer and magnetometer, with magnetic declination correction. A saved manual city shows a static north-up bearing and offers device location for live guidance. Sensor readings pause when the screen is covered or backgrounded.

Six reference bearings agree within 0.1° with [AlAdhan](https://aladhan.com/qibla-api). The Android emulator displayed 162° from the Beirut fixture and moved from turning guidance to aligned when the simulated heading reached 162°. The tests cover north wraparound, missing location, missing sensor, Arabic layout, low accuracy and off-screen sensor cancellation. All 37 Flutter tests passed. Signed Build 12 updated the Note 10+ in place. Its screen was locked during the final check. A comparison against a known direction, calibration and physical haptic confirmation on the handset are pending.

After unlock, the Note 10+ showed a 161° Qibla bearing for its saved location and live headings between 260° and 266° with a left-turn cue. The Arabic layout and calibration instructions rendered on the phone. The owner reported a calibration prompt. Alignment after calibration and comparison with a known direction remain pending.

**Compass correction, November 22, 2026.** Build 12 read 265° while the owner pointed the Note 10+ in their usual prayer direction. Build 13 calculates the heading from Android’s calibrated magnetometer and accelerometer, checks the measured field against the local geomagnetic model and compares recent readings from the rotation vector when available. If the compass reports low confidence or the phone is tilted, the screen shows the fixed true-north bearing and pauses live guidance.

All 37 Flutter tests passed. The Android emulator showed alignment at 162° with a normal simulated magnetic field and suspended live guidance when the field was made three times stronger. Signed Build 13 installed in place on the Note 10+. The phone showed low compass accuracy and retained the 161° true-north bearing.

**Open and deferred after research, November 23, 2026.** The 161° target and 265° displayed heading imply a 104° left turn. The handset’s actual heading error remains unknown because the reference direction was unmeasured. Build 13 rejected a flat reading, and the screen did not identify which check failed.

When testing resumes, aim the top of the flat, case-free phone at a distant outdoor landmark with a known true bearing. Record ten seconds and repeat three times before calibration. If guidance stays paused, capture the failed check and its values locally. The report includes the field worksheet, a proposed north-up map fallback and handset acceptance criteria. [Qibla diagnosis and field worksheet](<../reports/Diagnosing the Qibla compass.md>)

**S26 Ultra comparison, November 23, 2026.** Build 14 ran on the Galaxy S26 Ultra (SM-S948B, Android 17). With the owner reporting the phone flat and pointed in their usual prayer direction, Qibla displayed a 161° target, “Low compass accuracy” and a blank live heading. This reproduces the Note 10+ pause on a second handset. The failed confidence check and actual heading error remain unknown. The outdoor landmark test is still pending.

The owner observed that plugging in USB changed the S26 Ultra’s needle and that unplugging it restored the direction they expected. Repeat the comparison with the phone stationary and aimed at a landmark with a known bearing. Record the live heading and confidence state in each condition to distinguish a heading shift from the dial switching to its static north-up display.

The owner also observed that live guidance briefly resumed after calibration and then paused again. Build 15 hides the needle while live heading is unavailable and reports the first failed confidence check in English or Arabic. All 40 Flutter tests passed, including recovery from a rejected reading. Signed Build 15 installed on the S26 Ultra. While connected by USB, the screen went from live left-turn guidance to “The two compass readings disagree.” This identifies the greater-than-12° sensor disagreement check for that pause. The physical cause of the disagreement and accuracy of either heading remain unverified.

After the USB test, the owner reported the same warning again. The exact Build 15 detail message for this recurrence has yet to be confirmed.

## Phase 10 Ramadan mode

Build 14 adds a saved Ramadan mode setting (Auto, Always on or Off) and a Home card with Suhoor ends (Fajr), Iftar (Maghrib) and the fasting day during Ramadan. Auto uses the same Hijri calendar as Home. The app has no saved Hijri date adjustment. The Ramadan card omits Imsak because the calculator only provides a generic ten-minute offset and has no method-specific Imsak rule.

All 40 Flutter tests passed. Coverage includes the saved mode, the fasting day, countdown rollover at Fajr and Maghrib, and the end of Ramadan in Auto. Flutter analysis reported informational deprecations. The release APK built successfully.

On the Android emulator, Auto kept the regular Next Prayer card on a non-Ramadan date. Always on showed both countdowns and survived an app restart. Off restored the Next Prayer card. Build 14 updated the Note 10+ in place. After unlock, Always on showed both countdowns with tomorrow labels. Restoring the original Auto setting brought back the regular Next Prayer card. In-Ramadan dates were covered by automated tests.

The Suhoor alarm, closed test and store preparation remain planned.

## Release checklist

**Widget design update, November 21, 2026.** Build 3 uses the existing widget slot for the Stitch Timetable and adds Split Horizon and Arch Pill in the Android widget picker. The cards resize, follow the device language and night mode, and use the app's prayer times, offsets and clock format. Eight Flutter tests passed. An API 36 emulator rendered all three designs with fixture times, the first-use state and compact Arabic in dark mode. A background tap opened Salat Time. Final spacing and Arabic numeral adjustments were made after that visual check. Build 3 installed over build 2 on the Note 10+. Android registered all three widget designs and retained the existing Timetable widget on the launcher. On-phone visual and tap checks are pending.

**Widget styling, November 21, 2026.** Build 4 aligns the widgets with the Sanctuary Home card, follows the saved Light/Dark/System setting, and adds a tall layout for Samsung launcher sizes. All eight tests passed. The signed APK and AAB built successfully. Build 4 was installed in place on the Note 10+ and retained both placed widget IDs.

On the Note 10+ launcher, Timetable and Split Horizon both displayed the same next prayer, start time and countdown. All five Timetable entries fit. Tapping each card opened Salat Time. The Android emulator also displayed the Arabic prayer name, time and countdown in all three compact widgets with system dark mode enabled. Arch Pill still needs a visual check on the Samsung launcher.

| Phase | Release | Deliverable and completion check | Status |
|---|---|---|---|
| 1 | v1.0 | Reproducible Android baseline and Note 10+ smoke check | Complete |
| 2 | v1.0 | Permanent application ID and signing, with upgrade and widget checks | Complete |
| 3 | v1.0 | Offline prayer calculation validated against reference cities and dates | Complete for the calculator. On-device integration is Phase 4. |
| 4 | v1.0 | Saved location, home, calendar and widget agree offline | Complete on emulator and Note 10+. |
| 5 | v1.0 | One background Adhan, working Stop, mute and reboot on both Samsung phones | Note 10+ and automated checks recorded. Second handset deferred. |
| 6 | v1.0 | Arabic/English onboarding, permission checks and reliability screen | Implemented in Build 7. Verified on the Note 10+ and emulator. |
| 7 | v1.0 | Pre-prayer reminders respect settings and rescheduling | Complete in Build 8. Settings and cancellation verified on the Note 10+. Delivery and reboot verified on the emulator. |
| 8 | v1.0 | Tasbih targets, undo and progress restoration | Implemented in Build 9. Automated tests passed. |
| 9 | v1.0 | Qibla bearings and real-device calibration checks | Open and deferred. Build 13 passes reference and emulator checks. Live Qibla still fails on the Note 10+. |
| 10 | v1.0 | Ramadan mode, Suhoor alarm, closed test and store readiness | Ramadan settings and Home countdowns in Build 14. Suhoor alarm and store work planned. |
| 11 | v1.1 | Resizable widget and readable monthly timetable export in both languages | Widget implemented early at the owner's request. Monthly export planned. |
| 12 | v1.1 | Azkar reader, reminders and verified content | Planned |
| 13 | v1.1 | Quran playback recovery, reader performance and privacy-reviewed crash reporting | Planned |
