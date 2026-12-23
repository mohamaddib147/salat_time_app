# Salat Time: Play Store v1.0 plan

> **Status: final plan, 2026-11-16.** Progress is ticked off in [PLAY_STORE_TRACKER.md](PLAY_STORE_TRACKER.md). Features chosen by the owner: V-1, V-3, V-6, V-7, V-8, V-9, V-10, V-13.

- Audit date: 2026-11-16, branch `claude/app-review-improvements-e5pu6e`, commit `b5be766`
- Toolchain used: Flutter 3.50.0 stable, Dart 3.14.0
- Owner inputs: 5 hours/week in weekly blocks, start Mon 2026-11-30, new personal Play Console account (not yet created), test phones Samsung Note 10+ (Android 12) and Samsung S26 Ultra (latest Android), Arabic + English, worldwide audience

## 1. Executive summary

### Current state

1. The feature set is broad for a v1: prayer times, background Adhan, home-screen widget, Hijri calendar, Quran reader with audio, bookmarks and search, light/dark theme. The duplicate screens named in the brief are already gone; only `home_screen_new.dart` and `settings_screen.dart` exist and both are live.
2. The app does not compile on the installed stable toolchain. `flutter test` fails to build `test/widget_test.dart` because `google_fonts 6.3.0` breaks on Dart 3.14, and the same package is imported by `lib/`, so a release build is expected to fail the same way (not run; see "Not verified").
3. The default Adhan file is not audio. `assets/audio/adhan/adhan_default.mp3` is a 139-byte HTML "404 Not Found" page, so a fresh install plays nothing at prayer time.
4. Everything depends on the network. Prayer times, the midnight reschedule, the widget and the calendar each call the Aladhan API; if the 00:05 background call fails there are no Adhans that day. The method is fixed to ISNA with no Asr school and no high-latitude rule.
5. Nothing is store-ready: `com.example` application ID, debug signing, no localisation (English strings hardcoded), no onboarding or permission flow, no privacy policy, template `pubspec` description.

### Top 5 risks

1. **The 14-day closed test.** A new personal account needs 12 testers opted in for 14 continuous days before you can even apply for production, and the review of that application usually takes up to 7 more days. This sets the earliest public date, not the code.
2. **Adhan reliability on real phones.** Android 13+ blocks notifications until asked (the app never asks), Android 14+ denies exact alarms by default, and Samsung battery optimisation kills background work. Today the app handles none of these.
3. **Permissions policy rejection.** The manifest declares `USE_EXACT_ALARM` and `FOREGROUND_SERVICE_MEDIA_PLAYBACK` without qualifying use or a matching service. Each rejection costs roughly a week.
4. **Prayer-time correctness worldwide.** A wrong time is the worst possible bug for this app. Region-aware methods, high latitudes and DST days all need a tested local engine.
5. **Content rights.** The provenance of the four real Adhan recordings and of some bundled Quran translations (for example The Clear Quran) is undocumented. A copyright complaint removes the app.

### Is a 4-week launch realistic at 5 hours/week?

**No. With the eight chosen features the work is about 45 hours, which is 11 weeks at 5 hours/week. The plan below releases in two steps so that Ramadan mode is live before Ramadan (expected around 8 Feb 2027).**

| Release | Contents | Work | Weeks | Date |
|---|---|---|---|---|
| **v1.0** | Core fixes + V-1 reliability check, V-3 pre-prayer reminder, V-6 Tasbih, V-7 Qibla, V-8 Ramadan mode | 33.5 h | 1–8 | Submit to production Sun 24 Jan 2027 |
| **v1.1** | V-9 widget upgrade, V-10 share timetable, V-13 Azkar, Quran audio clean-up, crash reporting | 12 h | 9–11 | Submit Sun 14 Feb 2027 |

- Each week is 5 hours: up to 4.25 hours of tasks, 0.25 hours for the weekly review, 0.5 hours of buffer. v1.0 uses 39.5 of the 40 hours in weeks 1–8, so there is no slack beyond the weekly buffers.
- V-9, V-10 and V-13 are in v1.1 because they are the three that do not have to be live before Ramadan, and Azkar depends on texts you must supply and verify. The alternative is a single release with all eight on about 14 Feb, which puts Ramadan mode in the store after Ramadan has started. This is your call (see "Decisions" in section 6).
- The closed test no longer sets the date. It opens in week 4 (by 27 Dec), the 14 days end around 6–10 Jan, you apply for production access in week 6, and access should be granted before the week 8 submission.
- Moved out of v1.0 to make room: the bottom-navigation restructure (F-46), Quran performance and audio consolidation (F-41 to F-43, now v1.1), the crash-reporting SDK (F-55, now v1.1), asset compression (F-45), the `material_ui` import migration (F-53), and every dependency upgrade not needed to compile.
- If a week slips, cut in this order: V-6 Tasbih, then the polish half of T23, then V-3. Do not cut T06–T10, T17 or anything in week 1.

### Not verified in this audit

- No `flutter build` was run, so the release build, R8 behaviour and AAB size are unconfirmed.
- Nothing was run on a phone. Findings about Doze, reboot, isolate behaviour and Samsung battery limits come from reading the code.
- Play policy facts were checked by web search on 2026-11-16, not in a Play Console. The exact wording of the exact-alarm declaration form was not found.
- Licences of the Adhan recordings, fonts and translations were not checked.

Side effect of the audit commands: `flutter pub get` rewrote `pubspec.lock` and generated plugin files, and `flutter analyze` on Flutter 3.50 added an `analyzer: exclude:` block to `analysis_options.yaml`. Nothing was committed.

## 2. Findings

Severity: **Blocker** = cannot publish or the core function is broken. **High** = fix before production. **Medium** = fix in v1.0 if hours allow. **Low** = v1.1.

### Command results

| Command | Result |
|---|---|
| `flutter pub get` | OK. 70 packages have newer versions outside the constraints. |
| `flutter analyze` | 25 issues, all `info` `deprecated_member_use`: 20 for `package:flutter/material.dart` (deprecated after 3.47 in favour of `package:material_ui`), 3 for `DropdownButtonFormField.value`, 2 for `Radio` `groupValue`/`onChanged`. |
| `flutter test` | 6 passed, 1 failed to load: `test/widget_test.dart` does not compile (`google_fonts-6.3.0/lib/src/google_fonts_variant.dart:152:42: Constant evaluation error ... 'FontWeight' does not have a primitive operator '=='`). |
| `flutter pub outdated` | 13 direct dependencies behind latest. Major jumps: `flutter_local_notifications` 17.2.4 → 23.0.2, `geolocator` 11.1.0 → 14.1.2, `google_fonts` 6.3.0 → 9.0.0, `permission_handler` 11.4.0 → 13.0.2, `audioplayers` 5.2.1 → 6.8.1, `android_alarm_manager_plus` 4.0.8 → 5.1.2, `home_widget` 0.6.0 → 0.10.0, `easy_date_timeline` 1.1.3 → 2.0.9. Transitive `js` is discontinued. |

### Findings table

| ID | Area | Severity | Evidence | Fix |
|---|---|---|---|---|
| F-01 | Play blocker | Blocker | `android/app/build.gradle.kts:9`, `:31`; `MainActivity.kt:1`; `NextPrayerWidgetProvider.java:1`, `:22`; `lib/services/widget_data_service.dart:12-13` | Replace `com.example.salat_time` everywhere with a real, permanent ID. Proposed: `io.github.mohamaddib147.salattime` (or `<your-domain-reversed>.salattime` if you own a domain). Move the Java/Kotlin package directories to match. |
| F-02 | Play blocker | Blocker | `android/app/build.gradle.kts:44` | Release signs with the debug key. Add a `release` signing config that reads `android/key.properties`; enrol in Play App Signing; fail the build clearly when the file is missing. |
| F-03 | Build | Blocker | `flutter test` output above; `lib/theme_provider.dart:2`, `lib/quran/quran_reader_screen.dart:3` | `google_fonts 6.3.0` does not compile on Dart 3.14. Upgrade `google_fonts` (needs F-08 first), or better, bundle Inter, Montserrat and Amiri as assets and drop the package (also fixes F-37). |
| F-04 | Core function | Blocker | `assets/audio/adhan/adhan_default.mp3` is 139 bytes of HTML (`file` reports "HTML document"); used at `lib/services/audio_service.dart:28`, `lib/settings_screen.dart:216` | Replace with a real, licensed recording. Until then every user who has not picked another Adhan hears nothing. |
| F-05 | Permissions policy | Blocker | `AndroidManifest.xml:12-13` | Both `USE_EXACT_ALARM` and `SCHEDULE_EXACT_ALARM` are declared. Decision: keep only `SCHEDULE_EXACT_ALARM`. `USE_EXACT_ALARM` is reserved for alarm-clock and calendar apps and an app cannot publish with it unless it qualifies; a prayer app is arguable, and a rejection costs a week you do not have. Consequence: on Android 14+ the permission is off by default, so onboarding must ask and the scheduler must fall back to inexact alarms (F-14, F-22). Revisit `USE_EXACT_ALARM` for v1.1 with a declaration if testers report late Adhans. |
| F-06 | Permissions policy | Blocker | `AndroidManifest.xml:18-19` declare `FOREGROUND_SERVICE` and `FOREGROUND_SERVICE_MEDIA_PLAYBACK`; no `<service android:foregroundServiceType>` exists (`:69-83` are only the alarm plugin components) | Remove both permissions. Declaring a foreground-service type triggers a Play Console declaration with a demo video for a service the app does not have. |
| F-07 | Play blocker | Blocker | `pubspec.yaml:2` | Description is "A new Flutter project.". Replace. Version `1.0.0+1` (`:19`) is fine for the first upload; bump the build number on every upload. |
| F-08 | Dependencies | High | `pubspec.yaml:22` | SDK constraint `>=3.7.0-323.0.dev <4.0.0` is a dev SDK. Pin to the stable in use, for example `^3.14.0`, and add a `flutter: ">=3.50.0"` line. The comment block at `:29-46` (written for Flutter 3.29) is then obsolete. |
| F-09 | Build toolchain | High | `android/settings.gradle.kts:21-22` (AGP 8.7.0, Kotlin 1.8.22); `gradle-wrapper.properties:5` (Gradle 8.10.2); `android/app/build.gradle.kts:16` (NDK pin) | These predate Flutter 3.50 and are likely below its supported minimums. Not confirmed because no build was run. First task of week 1: run `flutter build appbundle` and raise versions only as far as the build demands. |
| F-10 | Play target API | Low | `android/app/build.gradle.kts:34-35` use Flutter defaults; `flutter_tools/gradle/.../FlutterExtension.kt:23-34` gives compileSdk 36, minSdk 24, targetSdk 36 | Meets the current Play requirement (API 36 for new apps since 2026-08-31). minSdk 24 is fine. No change; re-check in the Console at upload. |
| F-11 | Release build | Medium | `android/app/build.gradle.kts:40-46`; no `android/app/proguard-rules.pro` | No explicit minify, shrink or keep rules. Flutter enables R8 for release by default, so the risk is a plugin breaking only in release. Verify with a release build on a phone (Adhan fires, widget updates, notification action works) before adding any rules. |
| F-12 | Security | High | `.gitignore:48` is `local.properties # Contains machine-specific SDK paths`; gitignore has no inline comments, so the pattern matches nothing and `git status` lists `android/local.properties` as untracked. No rule for `key.properties`, `*.jks` or `*.keystore`. | Fix the line and add `android/key.properties`, `*.jks`, `*.keystore`, `android/app/.cxx/` **before** the keystore is created. |
| F-13 | Reliability | High | `lib/services/permission_service.dart:16` is the only notification request and is reached only from the debug menu (`lib/home_screen_new.dart:68`, `:179`) | On Android 13+ a new user never grants notifications, so the Adhan notification never appears. Add an onboarding step that explains and then requests it. |
| F-14 | Reliability | High | `permission_service.dart:73-100` (`showExactAlarmDialog`) is never called and opens generic app settings; `prayer_time_scheduler.dart:151-160` uses `alarmClock: true` with every exception swallowed at `:162` | Without the exact-alarm grant, scheduling throws and is silently dropped: no alarm at all. Check `Permission.scheduleExactAlarm`, deep-link to the "Alarms & reminders" screen, and fall back to `exact: false, allowWhileIdle: true`. |
| F-15 | Reliability | High | No code requests a battery-optimisation exemption or explains it (grep for `ignoreBatteryOptimizations`: none) | Samsung puts unused apps to sleep. Do not add `REQUEST_IGNORE_BATTERY_OPTIMIZATIONS` (policy-restricted); instead explain and open the system battery settings page from onboarding and from the reliability screen. |
| F-16 | Reliability | High | `prayer_time_scheduler.dart:122-126`: the 00:05 reschedule fetches the API and returns silently on any failure; `:228-268` | One failed background request (Doze, no signal, API down) means no Adhans for the whole day. Compute times on the device (F-20) and schedule several days ahead. |
| F-17 | Reliability | High | `prayer_time_scheduler.dart:51-57` and `:254-260` pass `notificationsEnabled: true` and no `adhanEnabled`; `prayer_times_provider.dart:251-264` change settings without cancelling alarms | The master switch and per-prayer mutes are ignored by background rescheduling. A muted prayer still raises a notification because `:22` shows it before the check at `audio_service.dart:67-68`. Read the toggles in the callback, cancel alarms when a toggle goes off. |
| F-18 | Reliability | High | Foreground timer plays the Adhan at `prayer_times_provider.dart:542-552`; the alarm isolate plays it too at `prayer_time_scheduler.dart:22-23` | With the app open, both fire: two notifications updates and two audio players in two isolates. Keep one path (the alarm). |
| F-19 | Reliability | High | `notification_service.dart:5-13`: the background "Stop Adhan" handler calls `AudioService().stop()`, but the player that is sounding lives in the alarm isolate (`prayer_time_scheduler.dart:23`); singletons are per isolate | When the app is closed, "Stop Adhan" very likely cannot stop the sound (to confirm on a phone). Simplest robust design: play the Adhan as the notification channel's sound (one channel per recording, alarm audio usage), so cancelling the notification stops it natively and no background audio player or foreground service is needed. |
| F-20 | Correctness | High | `prayer_times_provider.dart:56`, `:184` default method 2 (ISNA) for everyone; request at `:360-361` sends no `school` and no `latitudeAdjustmentMethod`; `README.md:177` claims `school` is sent | Wrong defaults outside North America, no Hanafi Asr, undefined behaviour above about 48° latitude. Add a local engine (the `adhan` Dart package: a justified dependency, astronomical calculation is not "a few lines") with method chosen by country, Asr madhab setting, and a high-latitude rule chosen by latitude. Test against a trusted reference. |
| F-21 | Correctness | High | `today.add(Duration(hours: h, minutes: m))` at `prayer_times_provider.dart:487`, `:512`; `prayer_time_scheduler.dart:138`; `widget_data_service.dart:126`, `:149` | Adding a duration to local midnight is wrong by one hour on DST-change days for every prayer after the switch. Build times with `DateTime(y, m, d, h, min)`. Covered by the DST test in the engine task. |
| F-22 | Correctness | Medium | Times are parsed as device-local at the lines in F-21 while the API returns them in the location's timezone | A manually entered city in another timezone shows correct clock times but a wrong countdown and wrong alarms. With a local engine, compute in the device timezone for GPS and label manual cities clearly; full per-city timezone support is v1.1. |
| F-23 | Correctness | Medium | `prayer_time_scheduler.dart:141` skips any time before "now"; Isha after midnight (high-latitude summer) is returned as `00:xx` on the same date | Post-midnight Isha is never scheduled. Handle in the engine task by comparing real instants, not same-day clock strings. |
| F-24 | Correctness | High | `fetchTimesByAddress` saves source `address` at `prayer_times_provider.dart:301`, then `fetchTimesByCoordinates` overwrites it with `gps` at `:372`; `home_screen_new.dart:44-47` calls `fetchTimesByGps()` on every launch | A manual city never persists: the next launch silently switches back to GPS. Store the source once; on launch use the saved location and refresh GPS only when the source is GPS. |
| F-25 | Offline / errors | High | `home_screen_new.dart:280-281` runs `getPrayerTimesForDate` inside a `Consumer` build; `prayer_times_provider.dart:427` falls back to latitude 0, longitude 0 | A network request on every provider notification, and with no location yet the list shows times for the Gulf of Guinea with no warning. `provider.errorMessage` and `isLoading` are never read by any screen (grep: no uses outside the provider). Show loading, empty, error and retry states from one source. |
| F-26 | Offline / API load | High | `calendar_page.dart:389-393` fires one request per day of the month on every rebuild | About 30 parallel requests per rebuild invites rate limiting. Goes away with the local engine. |
| F-27 | Correctness | Medium | `calendar_page.dart:384-387` lists the Gregorian month that contains the 1st of the selected Hijri month, while the header (`:347`) shows the Hijri month; `_monthData`/`_monthDays` (`:28-31`, `:70-119`) are built and never rendered | The table does not show the month in the header. List the days of the Hijri month and delete the dead generators. |
| F-28 | Reliability | Medium | `prayer_times_provider.dart:169` `getCurrentPosition()` has no timeout and no location-services check; errors surface as raw exceptions at `:175`, `:329`, `:417` | Add a timeout with last-known-position fallback and human error messages. |
| F-29 | Reliability | Medium | `prayer_time_scheduler.dart:182-203` gives the test alarm the real prayer's ID; the debug sheet at `home_screen_new.dart:134-141`, `:157-215` ships to users | "Test Adhan" replaces the real alarm for that prayer. Give tests their own ID and move the three debug actions into the reliability screen (feature V-1) or remove them. |
| F-30 | Widget | High | `NextPrayerWidgetProvider.java:61-69` schedules `setExactAndAllowWhileIdle` every minute | An exact wake-up every minute drains battery and throws `SecurityException` on Android 12+ when exact alarms are not granted (the default on 14+). Replace the text view with a `Chronometer` in count-down mode (`setChronometerCountDown`, API 24+): zero wake-ups, live seconds. |
| F-31 | Widget | Medium | `AndroidManifest.xml:56` registers `TIME_TICK`, which manifest receivers never receive; `prayer_time_scheduler.dart:166-178` wakes the device every 5 minutes and `widget_data_service.dart:38-41` then calls the network | Remove the dead action. After the local engine, refresh the widget only when the next prayer changes (at each prayer alarm and at reschedule). |
| F-32 | Widget | Medium | `widget_next_prayer.xml:5`, `:13`, `:15`, `:25` hardcode white background, English title and colours | No dark mode, no Arabic, no rounded corners. Minimum for v1.0: string resources (en/ar) and night colours. Redesign is feature V-9. |
| F-33 | Localisation | High | No `flutter_localizations` in `pubspec.yaml`; `lib/main.dart:48-54` has no `localizationsDelegates`/`supportedLocales`; every label is an inline English string (for example `home_screen_new.dart:147-151`, `settings_screen.dart:70-177`, `notification_service.dart:67-89`) | Add `flutter_localizations` + ARB files (en, ar), move all strings, localise notification text and prayer names. Background isolates need the saved locale, not a `BuildContext`. |
| F-34 | RTL | Medium | `lib/quran/bookmarks_screen.dart:74` `Border(left: ...)`; `TextAlign.right` at `bookmarks_screen.dart:105`; chevrons such as `calendar_page.dart:332`, `:358`; fixed-width columns `calendar_page.dart:472-482` | Use directional variants (`BorderDirectional`, `TextAlign.start`), mirror month navigation, check every screen in Arabic. |
| F-35 | Localisation | Medium | `calendar_page.dart:34-38` English Hijri month names; `DateFormat` without locale at `home_screen_new.dart:254`, `calendar_page.dart:351`, `:450-451`; `prayer_times_provider.dart:124` | Localise Hijri months, pass the locale to `DateFormat`, add an Arabic-Indic numerals option. |
| F-36 | Architecture | Medium | Three copies of the next-prayer algorithm: `prayer_times_provider.dart:461-554`, `widget_data_service.dart:105-158`, `:161-207`. The tests exercise the third copy, not production code (`test/widget_data_service_test.dart:32`) | One pure function with injectable `now`, used by provider, widget and scheduler, and tested directly. |
| F-37 | Privacy / offline | Medium | `theme_provider.dart:200-201`, `quran_reader_screen.dart:329-334`, `:348`, `:359` fetch fonts from Google at runtime | First launch offline shows fallback fonts, and the device contacts `fonts.gstatic.com`. Bundle the fonts (see F-03). |
| F-38 | Privacy | Medium | `AndroidManifest.xml:4-5` request fine and coarse location; coordinates are sent to `api.aladhan.com` (`prayer_times_provider.dart:360-361`) and typed addresses to `nominatim.openstreetmap.org` (`:285-290`) | Prayer times need city-level accuracy: drop `ACCESS_FINE_LOCATION`. After the local engine, coordinates stay on the device and only a manual city search leaves it. This is what the Data safety form and privacy policy must describe. |
| F-39 | Security | Low | All URLs are HTTPS (`prayer_times_provider.dart:286`, `:361`, `:427`; `prayer_time_scheduler.dart:122`; `widget_data_service.dart:39`; quran package `quran.dart:341-362` uses `https://cdn.islamic.network`). No secrets, keystores or `google-services.json` are tracked. No `print` or `debugPrint` in `lib/`. | No action. Keep it that way; add `android:usesCleartextTraffic="false"` when the manifest is next edited. |
| F-40 | Content rights | High | `assets/audio/adhan/*.mp3` (file names suggest recordings from Makkah, Madinah, Turkey and a named muezzin); translations offered at `lib/quran/quran_settings_screen.dart:85-94` include "Clear Quran" | No licence or source is recorded for the Adhan audio, and some translations are under copyright. Owner decision: document a licence for each recording or replace it; remove translations you cannot show permission for. Also `adhan_madinah_archive.mp3` is 8 kbps mono, too poor to ship. |
| F-41 | Architecture | Medium | `pubspec.yaml:55` `audioplayers` (Quran, `lib/quran/quran_audio_provider.dart:1`) and `:58` `just_audio` (Adhan, `lib/services/audio_service.dart:1`) | Two audio stacks. Move Quran playback to `just_audio` and remove `audioplayers`. If F-19's channel-sound design is adopted, `just_audio` remains for previews and Quran only. |
| F-42 | Errors | Medium | `quran_audio_provider.dart:63-64`, `:75-76` call `play(UrlSource)` with no error handling | Offline playback throws unhandled and the UI stays in "playing". Catch, reset state, show a message. |
| F-43 | Performance | Medium | `quran_audio_provider.dart:44-47` notifies on every position tick; `quran_reader_screen.dart:46` wraps the whole `Scaffold` in `Consumer2`; `quran_service.dart:27-63`, `:197-234` scan all 6,236 verses and are called from build methods (`quran_reader_screen.dart:49`, `:143`; `juz_list_screen.dart:88-91`); search runs synchronously on each keystroke (`search_screen.dart:30-34`, `:46`) | The page rebuilds several times a second during audio and lists scan the whole Quran per row. Scope the audio listener to the control bar, build page and Juz lookup tables once, debounce search. |
| F-44 | Performance | Medium | `lib/main.dart:23-30` awaits four initialisers before `runApp`; `lib/splash_screen.dart:35` forces a 3-second wait; `launch_background.xml:4` is plain white | Slow, flashing start: white native screen, then a 1.3 MB gradient image for 3 fixed seconds. Show the native splash in brand colours, start the app immediately, initialise services after the first frame. |
| F-45 | App size | Low | `assets/images/logo.png` 1,038,101 bytes; `splash_gradient.png` 1,311,531 bytes; Adhan audio 4.6 MB; fonts 764 KB | Compress the two PNGs (a gradient can be drawn in code). Audio is acceptable. |
| F-46 | UX | Medium | `home_screen_new.dart:96-112`: bottom-bar items 2–4 push full-screen routes while 0–1 switch tabs; `:142` uses the Material 2 `BottomNavigationBar`; `app_shell_header.dart:42-49` shows a profile avatar that opens Settings | Navigation behaves two ways and the bar disappears on three destinations. Use `NavigationBar` with five real tabs (the theme for it already exists at `theme_provider.dart:295-305`); replace the avatar with a settings icon. |
| F-47 | UX | Medium | `quran_reader_screen.dart:52-53`, `:68` hardcode reader colours; `:414` reads the legacy `provider.theme` while the page uses the app brightness (`:50`) | In dark mode the audio bar is white. Read colours from the theme; delete the unused Quran theme setting. |
| F-48 | UX | Low | `home_screen_new.dart:260` always prints "Today" even when another date is selected; `lib/main.dart:49` app title "Prayer Guide" vs `strings.xml:3` "Salat Time"; `settings_screen.dart:20` hardcodes the version label | Small polish items. |
| F-49 | Accessibility | Medium | 32 px tap target with no label at `app_shell_header.dart:42-49`; icon buttons without tooltips at `settings_screen.dart:247-251`, `:317-320`, `:337-340`, `calendar_page.dart:375`, `bookmarks_screen.dart:111-114`; low-alpha text at `settings_screen.dart:203`, `:342`; fixed widths at `settings_screen.dart:231`, `:313-315`, `:321-322` | Minimum for v1.0: 48 dp targets, labels on every icon button, no overflow at 200% text on Home and Settings, TalkBack reads the next prayer and countdown sensibly. |
| F-50 | Dead code / docs | Low | Unused: `lib/widgets/kaaba_motif.dart`, routes at `lib/main.dart:55-74`, `recentLocations` (`prayer_times_provider.dart:100`, never shown), `setTimeOffsetMinutes` (`:231`), `AudioService.playAdhan`/`setSelectedAdhanFile` (`audio_service.dart:45`, `:55`), `QuranService.getPageVerses`/`searchWords*` (`quran_service.dart:19`, `:242-249`), `(provider as dynamic)` cast at `quran_reader_screen.dart:255`. `README.md:67`, `:102-121` describe a `home_screen.dart` that no longer exists. | Delete, rename `home_screen_new.dart` to `home_screen.dart`, rewrite the README. |
| F-51 | Testing | High | `test/` has two files; no test covers prayer-time calculation, scheduling, settings or any screen; `test/widget_test.dart` does not compile (F-03) | Add engine tests (3 cities × 3 dates against a reference), next-prayer tests on the shared function, scheduler tests with a fake alarm API, and one widget test each for Home and onboarding. A true schedule → notify integration test needs a device; do it as a scripted manual check on both phones. |
| F-52 | CI | Medium | `.github/workflows/ci.yml:14-19` uses an unpinned `channel: stable` and has no build step | Pin the Flutter version, add `flutter build appbundle --debug` (no secrets needed), run on pull requests to `main`. |
| F-53 | Dependencies | Low | `flutter analyze`: 20 `material.dart` deprecation infos, plus `quran_settings_screen.dart:21`, `:61`, `:82` and `settings_screen.dart:274-275` | Mechanical migrations. Not needed for v1.0; schedule for v1.1 before the deprecated library is removed. |
| F-54 | Dependencies | Low | `pubspec.yaml:59-64` pins `home_widget: 0.6.0` because newer versions need a newer AGP; `android/gradle.properties:3` enables Jetifier | Re-test the pin after F-09. Jetifier can be turned off once the build is green. |
| F-55 | Crash reporting | Medium | No crash reporting; almost every background path ends in `catch (_) {}` (for example `prayer_time_scheduler.dart:60-63`, `:162`, `:178`, `:267`) | Background failures are invisible. Recommendation: **Sentry** (`sentry_flutter`), not Crashlytics: one package and a DSN passed with `--dart-define`, no Firebase project, no `google-services.json`, no Gradle plugins. Proposed for v1.0.1; for v1.0 keep a small local "last 20 alarm events" log shown on the reliability screen (feature V-1). |
| F-56 | Tablet / landscape | Low | No orientation or large-screen handling; calendar uses fixed column widths (`calendar_page.dart:472-482`) | Android 16 ignores orientation locks on large screens, so do not lock. For v1.0 only confirm nothing overflows in landscape on the S26 Ultra. |

## 2b. Features: decision and prompts

Ranked by value for effort. "Effort" is your time: running the prompt, reviewing the diff, and testing on a phone. Where a prompt says "prerequisite: prayer times are computed on the device", that is T06–T08 in section 4.

| Rank | ID | Feature | Effort | Model | Decision | Task |
|---|---|---|---|---|---|---|
| 1 | V-1 | Adhan reliability check screen | 1.5 h | Fable 5.2 | **v1.0** | T12 |
| 2 | V-2 | Hijri date adjustment (±2 days) | 0.75 h | Sonnet 5.5 | not chosen, backlog | |
| 3 | V-3 | Pre-prayer reminder | 1.5 h | Fable 5.2 | **v1.0** | T18 |
| 4 | V-4 | Per-prayer alert mode (Adhan / short tone / silent / off) | 1.5 h | Fable 5.2 | not chosen, backlog | |
| 5 | V-5 | Jumu'ah reminder | 1 h | Sonnet 5.5 | not chosen, backlog | |
| 6 | V-6 | Tasbih counter | 1 h | Sonnet 5.5 | **v1.0** | T22 |
| 7 | V-7 | Qibla compass | 3 h | Opus 5.5 | **v1.0** | T19 |
| 8 | V-8 | Ramadan mode | 3 h | Opus 5.5 | **v1.0** | T21 |
| 9 | V-9 | Widget upgrade (all five times, dark, Arabic) | 2.5 h | Fable 5.2 | **v1.1** | T26 |
| 10 | V-10 | Share the monthly timetable (image or PDF) | 2 h | Sonnet 5.5 | **v1.1** | T27 |
| 11 | V-11 | Saved locations and travel detection | 3 h | Opus 5.5 | not chosen, backlog | |
| 12 | V-12 | Gentle Fajr (rising volume, auto-stop) | 1.5 h | Fable 5.2 | not chosen, backlog | |
| 13 | V-13 | Azkar (morning, evening, after prayer) | 5 h + content review | Opus 5.5 | **v1.1** | T28 |
| 14 | V-14 | Prayer tracker (log, streak, missed-prayer count) | 4 h | Opus 5.5 | not chosen, backlog | |
| 15 | V-15 | Auto-silence the phone during prayer | 3 h | Fable 5.2 | not chosen, backlog | |

The shared rules paragraph below is repeated inside every prompt so each one can be pasted into a fresh session on its own.

### V-1 Adhan reliability check screen

- **What and why:** One screen that answers "will my Adhan ring?". It shows a green or red row for notifications, exact alarms, battery optimisation and whether alarms are scheduled for today, with a button on each red row that opens the right system page, a "test Adhan in 1 minute" button, and the last 20 alarm events. "The Adhan did not ring" is the most common complaint about prayer apps, and most apps leave users to guess why.
- **Effort:** 1.5 h. Replaces the debug menu (finding F-29), so part of the cost is already in the core plan.
- **Model:** Fable 5.2 (`claude-fable-5-2`)
- **Release:** v1.0

```text
You are working on Salat Time, a Flutter prayer-times app (Android first). Read lib/services/permission_service.dart, lib/services/prayer_time_scheduler.dart, lib/services/notification_service.dart, lib/home_screen_new.dart (or lib/home_screen.dart if renamed) and lib/settings_screen.dart before changing anything.

Task: add an "Adhan reliability" screen, opened from Settings, and remove the debug bottom sheet on the home screen (Check Permissions, Test Adhan, Update Home Widget).

The screen shows one row per check, each with a clear OK or problem state and, when there is a problem, a button that opens the correct system page:
1. Notifications allowed (Android 13+ runtime permission).
2. Exact alarms allowed (Android 12+; open the "Alarms & reminders" page for this app, not generic app settings).
3. Battery optimisation: explain in one sentence and open the system battery settings for the app. Do not add the REQUEST_IGNORE_BATTERY_OPTIMIZATIONS permission.
4. Alarms scheduled: list today's remaining scheduled Adhans from the scheduler's own stored state.
Below the rows: a "Test Adhan in 1 minute" button that uses its own alarm ID so it never replaces a real prayer alarm, and a list of the last 20 alarm events (scheduled, fired, skipped and why), kept in shared_preferences and written by the scheduler and the alarm callback.

Re-check all rows when the app returns to the foreground. All strings go through the app's localisation files (English and Arabic) if they exist; otherwise keep them in one place so they are easy to extract. Add a widget test for the screen with the checks mocked.

Rules: make the smallest change that fully solves the task; add no new dependency for a few lines of code; never commit secrets, keystores, key.properties or local.properties; work on a new branch and never push to main; never alter Quran text; any change to prayer-time calculation needs tests against a trusted reference for 3 cities (one high-latitude) on 3 dates (one a DST change); run `flutter analyze` and `flutter test` before finishing; end with an honest report of what was and was not verified, stating explicitly what was not tested on a real phone.
```

### V-2 Hijri date adjustment

- **What and why:** A setting that shifts the Hijri date by −2 to +2 days. Countries announce the month by local moon sighting, so a calculated date is often a day off, and users notice immediately.
- **Effort:** 0.75 h
- **Model:** Sonnet 5.5 (`claude-sonnet-5-5`)
- **Release:** not chosen, backlog

```text
You are working on Salat Time, a Flutter prayer-times app. Read lib/calendar_page.dart, lib/home_screen_new.dart (or lib/home_screen.dart if renamed), lib/settings_screen.dart and lib/prayer_times_provider.dart first.

Task: add a "Hijri date adjustment" setting with the values -2, -1, 0, +1, +2 days (default 0), saved in shared_preferences. Apply it in exactly one place: a single helper that returns the HijriCalendar for a given Gregorian date, used by the home date header and by the calendar page. Replace every direct call to HijriCalendar.now() and HijriCalendar.fromDate() in lib/ with that helper. The setting sits in Settings under the prayer-times section with a one-line explanation that local moon sighting can differ from calculation. Changing it updates both screens without restarting the app.

Add unit tests for the helper: offsets -2..+2 on a normal day, across a Hijri month boundary and across a Hijri year boundary.

Rules: make the smallest change that fully solves the task; add no new dependency for a few lines of code; never commit secrets, keystores, key.properties or local.properties; work on a new branch and never push to main; never alter Quran text; any change to prayer-time calculation needs tests against a trusted reference for 3 cities (one high-latitude) on 3 dates (one a DST change); run `flutter analyze` and `flutter test` before finishing; end with an honest report of what was and was not verified, stating explicitly what was not tested on a real phone.
```

### V-3 Pre-prayer reminder

- **What and why:** A quiet notification 5, 10, 15, 20 or 30 minutes before a prayer, switchable per prayer. People use it to finish work or make wudu before the Adhan, and it is the most requested alert option after the Adhan itself.
- **Effort:** 1.5 h
- **Model:** Fable 5.2 (`claude-fable-5-2`)
- **Release:** v1.0 (T18)

```text
You are working on Salat Time, a Flutter prayer-times app (Android first). Prerequisite: prayer times are computed on the device and lib/services/prayer_time_scheduler.dart schedules alarms from them. Read that file, lib/services/notification_service.dart, lib/prayer_times_provider.dart and lib/settings_screen.dart first.

Task: add pre-prayer reminders. Settings: a global lead time (off, 5, 10, 15, 20, 30 minutes; default off) and a per-prayer switch for the five prayers (default on when the global value is not off). The scheduler schedules one extra alarm per enabled prayer at prayer time minus the lead time, using a separate ID range from the Adhan alarms, and skips any reminder whose time has already passed. The reminder is a normal notification on its own low-importance channel with the default notification sound, never the Adhan, saying which prayer is in how many minutes. It is cancelled automatically when the Adhan notification for that prayer is shown. Changing either setting reschedules immediately, and turning reminders off cancels the pending ones. Reminders survive reboot the same way Adhan alarms do and respect the master notifications switch.

Tests: unit tests for the pure function that turns (prayer times, settings, now) into the list of reminder alarms, including a reminder that would fall before now, a prayer with reminders disabled, and the day rollover after Isha.

Rules: make the smallest change that fully solves the task; add no new dependency for a few lines of code; never commit secrets, keystores, key.properties or local.properties; work on a new branch and never push to main; never alter Quran text; any change to prayer-time calculation needs tests against a trusted reference for 3 cities (one high-latitude) on 3 dates (one a DST change); run `flutter analyze` and `flutter test` before finishing; end with an honest report of what was and was not verified, stating explicitly what was not tested on a real phone.
```

### V-4 Per-prayer alert mode

- **What and why:** For each prayer choose full Adhan, a short tone, a silent notification, or nothing. Many users want the full Adhan at Maghrib but only a soft tone at Fajr or during work hours; today the only choice is on or off.
- **Effort:** 1.5 h
- **Model:** Fable 5.2 (`claude-fable-5-2`)
- **Release:** v1.1

```text
You are working on Salat Time, a Flutter prayer-times app (Android first). Read lib/services/notification_service.dart, lib/services/audio_service.dart, lib/services/prayer_time_scheduler.dart, lib/prayer_times_provider.dart and lib/settings_screen.dart first.

Task: replace the per-prayer Adhan on/off switch with a per-prayer alert mode: Adhan, Short tone, Silent notification, Off. Migrate the existing boolean preference (true becomes Adhan, false becomes Off) so nobody loses their setting. "Short tone" uses the device's default notification sound; "Silent notification" shows the notification with no sound and no vibration; "Off" schedules nothing for that prayer. Use separate Android notification channels for the modes, because a channel's sound cannot be changed after creation. The alarm callback must read the mode from shared_preferences in the background isolate. The settings UI shows the mode picker per prayer and only enables the Adhan recording dropdown when the mode is Adhan.

Tests: unit tests for the preference migration and for the function that maps a mode to a channel ID and sound behaviour.

Rules: make the smallest change that fully solves the task; add no new dependency for a few lines of code; never commit secrets, keystores, key.properties or local.properties; work on a new branch and never push to main; never alter Quran text; any change to prayer-time calculation needs tests against a trusted reference for 3 cities (one high-latitude) on 3 dates (one a DST change); run `flutter analyze` and `flutter test` before finishing; end with an honest report of what was and was not verified, stating explicitly what was not tested on a real phone.
```

### V-5 Jumu'ah reminder

- **What and why:** A Friday notification a chosen time before Dhuhr (30, 60 or 90 minutes), with an optional morning reminder to read Surah al-Kahf that opens the reader at that surah. It is a small weekly touch that general prayer apps often lack or bury.
- **Effort:** 1 h
- **Model:** Sonnet 5.5 (`claude-sonnet-5-5`)
- **Release:** v1.1

```text
You are working on Salat Time, a Flutter prayer-times app (Android first). Prerequisite: prayer times are computed on the device and lib/services/prayer_time_scheduler.dart schedules alarms from them. Read that file, lib/services/notification_service.dart, lib/settings_screen.dart and lib/quran/quran_reader_screen.dart first.

Task: add a Jumu'ah reminder. Settings: a switch (default off) and a lead time before Friday Dhuhr (30, 60, 90 minutes), plus a second switch "Remind me to read Surah al-Kahf" that fires on Friday at a time the user picks (default 09:00). Both are ordinary notifications on a low-importance channel, never the Adhan. Tapping the al-Kahf reminder opens the Quran reader at the first page of surah 18. Schedule them from the existing daily scheduling pass, only when the day being scheduled is a Friday in the device's local timezone, with their own alarm IDs, and cancel them when the switches are turned off.

Tests: unit tests for the pure function that decides whether and when to schedule each reminder for a given date, covering a Friday, a Thursday, and a lead time that has already passed.

Rules: make the smallest change that fully solves the task; add no new dependency for a few lines of code; never commit secrets, keystores, key.properties or local.properties; work on a new branch and never push to main; never alter Quran text; any change to prayer-time calculation needs tests against a trusted reference for 3 cities (one high-latitude) on 3 dates (one a DST change); run `flutter analyze` and `flutter test` before finishing; end with an honest report of what was and was not verified, stating explicitly what was not tested on a real phone.
```

### V-6 Tasbih counter

- **What and why:** A full-screen tap counter with targets of 33, 99 or a custom number, a vibration at each target, and a saved running count. It is used after every prayer, costs almost nothing to build, and works with the screen barely looked at.
- **Effort:** 1 h
- **Model:** Sonnet 5.5 (`claude-sonnet-5-5`)
- **Release:** v1.0 (T22)

```text
You are working on Salat Time, a Flutter prayer-times app. Read lib/home_screen_new.dart (or lib/home_screen.dart if renamed), lib/theme_provider.dart and lib/widgets/ first so the new screen matches the existing design system.

Task: add a Tasbih counter screen reachable from the home screen. The whole screen below the app bar is one large tap target that increments the count. Show the current count in large tabular figures, the target (33, 99 or a custom number chosen in a small dialog), and a round counter that increases each time the target is reached. Give light haptic feedback on each tap and a stronger one when the target is reached, using Flutter's built-in HapticFeedback. Provide reset (with a confirmation) and undo-last-tap. Persist count, target and rounds in shared_preferences so they survive closing the app. The tap target must have a semantics label and announce the count for screen readers. Use theme colours only, and the app's localisation files for all strings if they exist.

Tests: a widget test that taps to the target and checks the count, the round counter and that state is restored from mocked shared_preferences.

Rules: make the smallest change that fully solves the task; add no new dependency for a few lines of code; never commit secrets, keystores, key.properties or local.properties; work on a new branch and never push to main; never alter Quran text; any change to prayer-time calculation needs tests against a trusted reference for 3 cities (one high-latitude) on 3 dates (one a DST change); run `flutter analyze` and `flutter test` before finishing; end with an honest report of what was and was not verified, stating explicitly what was not tested on a real phone.
```

### V-7 Qibla compass

- **What and why:** A compass that points to the Kaaba from the user's location, with the bearing in degrees and a calibration hint. It is the feature users most expect from a prayer app after the times themselves. It needs a sensor plugin and careful testing on real hardware.
- **Effort:** 3 h, including calibration checks on both phones against a known direction
- **Model:** Opus 5.5 (`claude-opus-5-5`)
- **Release:** v1.0 (T19)

```text
You are working on Salat Time, a Flutter prayer-times app (Android first). Read lib/prayer_times_provider.dart (for the saved location), lib/theme_provider.dart and lib/home_screen_new.dart (or lib/home_screen.dart if renamed) first. Check pubspec.yaml: if the adhan package is present, use its Qibla class for the bearing; otherwise compute the great-circle initial bearing to the Kaaba (21.4225 N, 39.8262 E) in a small pure function.

Task: add a Qibla screen. Show a compass rose that rotates with the device heading and a fixed marker for the Qibla bearing, the bearing in degrees from true north, and the distance to Makkah. A device-heading sensor needs a plugin: choose one maintained package for compass heading, justify the choice in your report, and add no other dependency. Correct magnetic heading to true north if the plugin does not already do so. Handle all of these states with clear text: no location saved yet, device has no magnetometer, sensor accuracy low (show a "move the phone in a figure of eight" hint), and heading unavailable. When the heading is within 3 degrees of the Qibla, give a single haptic tick and change the marker colour. Stop listening to the sensor when the screen is not visible. No new permission may be added to the manifest.

Tests: unit tests for the bearing function against published Qibla bearings for at least five cities on different continents (state the source of the reference values), and a widget test for the no-location and no-sensor states.

Rules: make the smallest change that fully solves the task; add no new dependency for a few lines of code; never commit secrets, keystores, key.properties or local.properties; work on a new branch and never push to main; never alter Quran text; any change to prayer-time calculation needs tests against a trusted reference for 3 cities (one high-latitude) on 3 dates (one a DST change); run `flutter analyze` and `flutter test` before finishing; end with an honest report of what was and was not verified, stating explicitly that compass accuracy cannot be verified without a real phone and listing the exact on-device checks the owner must do.
```

### V-8 Ramadan mode

- **What and why:** During Ramadan the home screen switches to a Suhoor-ends and Iftar countdown, with an optional Suhoor wake-up alarm and the fasting day number. Prayer apps get most of their installs and daily use in Ramadan, which in 2027 is expected to begin around 8 February, so this has a fixed deadline.
- **Effort:** 3 h
- **Model:** Opus 5.5 (`claude-opus-5-5`)
- **Release:** v1.0 (T21), in the store by late January 2027

```text
You are working on Salat Time, a Flutter prayer-times app (Android first). Prerequisite: prayer times are computed on the device and lib/services/prayer_time_scheduler.dart schedules alarms from them. Read that file, lib/prayer_times_provider.dart, lib/widgets/next_prayer_hero_card.dart, lib/home_screen_new.dart (or lib/home_screen.dart if renamed) and lib/settings_screen.dart first.

Task: add Ramadan mode. Settings: "Ramadan mode" with Auto (on when the Hijri month is Ramadan, using the app's existing Hijri date helper including any user date adjustment), Always on, Off. When active, the home hero card shows two countdowns instead of one: time until Fajr labelled as the end of Suhoor before dawn, and time until Maghrib labelled Iftar during the day, plus "Day N of Ramadan". Add an optional Suhoor alarm a chosen number of minutes before Fajr (30, 45, 60, 90; default off) that uses a normal alarm-style notification, not the Adhan recording, with its own alarm ID, scheduled in the existing daily pass and cancelled when switched off. Imsak must be shown when Ramadan mode is active, using the method's own Imsak rule and never an invented offset. Do not change how any prayer time is calculated.

Tests: unit tests for the function that decides whether Ramadan mode is active for a date and setting, for the day number, and for which countdown is shown at four moments (before Fajr, mid-day, after Maghrib, after Isha). A widget test for the hero card in Ramadan mode.

Rules: make the smallest change that fully solves the task; add no new dependency for a few lines of code; never commit secrets, keystores, key.properties or local.properties; work on a new branch and never push to main; never alter Quran text; any change to prayer-time calculation needs tests against a trusted reference for 3 cities (one high-latitude) on 3 dates (one a DST change); run `flutter analyze` and `flutter test` before finishing; end with an honest report of what was and was not verified, stating explicitly what was not tested on a real phone.
```

### V-9 Widget upgrade

- **What and why:** A resizable home-screen widget that shows all five times with the next one highlighted, follows dark mode, and appears in Arabic. Many users read the widget far more often than they open the app, and the current one is a white box with three lines of English text.
- **Effort:** 2.5 h
- **Model:** Fable 5.2 (`claude-fable-5-2`)
- **Release:** v1.1

```text
You are working on Salat Time, a Flutter prayer-times app with a hand-written Android home-screen widget. Read android/app/src/main/java/**/NextPrayerWidgetProvider.java, android/app/src/main/res/layout/widget_next_prayer.xml, android/app/src/main/res/xml/next_prayer_widget_info.xml, android/app/src/main/AndroidManifest.xml and lib/services/widget_data_service.dart first. The Dart side is the single source of truth: the native provider only displays what Dart wrote.

Task: upgrade the widget without adding dependencies.
1. Dart writes today's five prayer times (already formatted for the user's locale and 12/24-hour setting), the localised prayer names and the next-prayer index, alongside the existing name and epoch.
2. Layouts: keep the compact layout (next prayer and live countdown) and add a wide layout with all five times in a row and the next one highlighted. Choose the layout from the widget's current size, and declare the widget resizable.
3. Dark mode through values-night colour resources; rounded corners and system widget padding on Android 12+; the countdown stays a Chronometer in count-down mode so no periodic wake-ups are needed.
4. Layout direction follows the locale, and static labels come from string resources with an Arabic translation.
5. Tapping anywhere opens the app.
Do not add network calls or prayer-time computation to the native side.

Tests: unit tests for the Dart function that builds the widget payload. List the manual checks for both phones: add widget, resize, switch dark mode, switch language, pass a prayer time, reboot.

Rules: make the smallest change that fully solves the task; add no new dependency for a few lines of code; never commit secrets, keystores, key.properties or local.properties; work on a new branch and never push to main; never alter Quran text; any change to prayer-time calculation needs tests against a trusted reference for 3 cities (one high-latitude) on 3 dates (one a DST change); run `flutter analyze` and `flutter test` before finishing; end with an honest report of what was and was not verified, stating explicitly what was not tested on a real phone.
```

### V-10 Share the monthly timetable

- **What and why:** Export the month's prayer times as an image or PDF and share it. People print it for the fridge, send it to family groups and pin it in mosque chats, and each shared timetable carries the app's name.
- **Effort:** 2 h
- **Model:** Sonnet 5.5 (`claude-sonnet-5-5`)
- **Release:** v1.1

```text
You are working on Salat Time, a Flutter prayer-times app. Prerequisite: prayer times are computed on the device, so a whole month is available offline. Read lib/calendar_page.dart and lib/prayer_times_provider.dart first.

Task: add a Share button to the monthly timetable. It renders the month currently shown (Gregorian date, weekday, Hijri date, Fajr, Sunrise, Dhuhr, Asr, Maghrib, Isha, with the location name, calculation method and a small "Salat Time" footer) as an image using a RepaintBoundary capture at a fixed print-friendly width, independent of the phone's screen size and theme (always light, high contrast), then opens the system share sheet. Sharing a file needs a share plugin: add one maintained package for that and nothing else; do not add a PDF library unless image output proves unreadable when printed on A4, and say so in your report if that is the case. Write the file to the app's cache directory and add no storage permission. The layout must be correct in both English and Arabic (right-to-left).

Tests: a widget test that the shareable table contains one row per day of the month and the correct header for both locales.

Rules: make the smallest change that fully solves the task; add no new dependency for a few lines of code; never commit secrets, keystores, key.properties or local.properties; work on a new branch and never push to main; never alter Quran text; any change to prayer-time calculation needs tests against a trusted reference for 3 cities (one high-latitude) on 3 dates (one a DST change); run `flutter analyze` and `flutter test` before finishing; end with an honest report of what was and was not verified, stating explicitly what was not tested on a real phone.
```

### V-11 Saved locations and travel detection

- **What and why:** Keep several named places (home, work, parents' city), switch between them, and get a prompt when the phone is clearly somewhere new. Travellers are the users for whom wrong prayer times are most likely and most costly.
- **Effort:** 3 h
- **Model:** Opus 5.5 (`claude-opus-5-5`)
- **Release:** later

```text
You are working on Salat Time, a Flutter prayer-times app (Android first). Prerequisite: prayer times are computed on the device. Read lib/prayer_times_provider.dart, lib/settings_screen.dart and lib/services/prayer_time_scheduler.dart first.

Task: add saved locations. Data: a list of places (name, latitude, longitude, timezone identifier, source gps or manual) stored as JSON in shared_preferences, with one active place; migrate the current single saved location into the list. UI: a locations screen to add (current GPS or city search), rename, delete and select the active place. Selecting a place recomputes times, reschedules all alarms and refreshes the widget. Travel detection: when the app comes to the foreground and location permission is already granted, read the last known position; if it is more than 50 km from the active GPS place, show a non-blocking banner offering to switch. Never request background location and never check location in the background. Times for a place in another timezone must be computed and displayed in that place's timezone, with the countdown based on real instants.

Tests: unit tests for the migration, the distance check, and time calculation for a place whose timezone differs from the device's, on a normal day and on that place's DST change day.

Rules: make the smallest change that fully solves the task; add no new dependency for a few lines of code; never commit secrets, keystores, key.properties or local.properties; work on a new branch and never push to main; never alter Quran text; any change to prayer-time calculation needs tests against a trusted reference for 3 cities (one high-latitude) on 3 dates (one a DST change); run `flutter analyze` and `flutter test` before finishing; end with an honest report of what was and was not verified, stating explicitly what was not tested on a real phone.
```

### V-12 Gentle Fajr

- **What and why:** The Fajr Adhan starts quietly and rises over 30 seconds, and any Adhan stops by itself after its length or a set limit. A full-volume Adhan at 5 a.m. is the main reason people mute Fajr altogether.
- **Effort:** 1.5 h
- **Model:** Fable 5.2 (`claude-fable-5-2`)
- **Release:** later; it depends on how Adhan audio is played after the core plan (a notification channel sound cannot ramp its volume)

```text
You are working on Salat Time, a Flutter prayer-times app (Android first). Read lib/services/audio_service.dart, lib/services/notification_service.dart and lib/services/prayer_time_scheduler.dart first, and establish how the Adhan is played today: by an in-app audio player or as a notification channel sound.

Task: add a "Gentle Fajr" option (default off) that starts the Fajr Adhan at low volume and raises it smoothly to full over 30 seconds. If the Adhan is played by an audio player, implement the ramp with the player's volume control. If it is played as a notification channel sound, a ramp is not possible on that path: stop, and report the two realistic options (a pre-rendered fade-in version of each recording on its own channel, or a short-lived media-playback foreground service with its Play Console declaration cost) with your recommendation, without implementing either. Do not add a foreground service or any manifest permission without that explicit decision.

Tests: a unit test for the volume curve function if the player path is used.

Rules: make the smallest change that fully solves the task; add no new dependency for a few lines of code; never commit secrets, keystores, key.properties or local.properties; work on a new branch and never push to main; never alter Quran text; any change to prayer-time calculation needs tests against a trusted reference for 3 cities (one high-latitude) on 3 dates (one a DST change); run `flutter analyze` and `flutter test` before finishing; end with an honest report of what was and was not verified, stating explicitly what was not tested on a real phone.
```

### V-13 Azkar

- **What and why:** Morning, evening and after-prayer remembrances with Arabic text, translation, source and a repeat counter, plus optional daily reminders. It gives the app a reason to be opened between prayers. The engineering is simple; the cost is sourcing text that is authentic and correctly attributed, which a model must not invent.
- **Effort:** 5 h plus your own review of every text against a source you trust
- **Model:** Opus 5.5 (`claude-opus-5-5`)
- **Release:** v1.1 (T28)

```text
You are working on Salat Time, a Flutter prayer-times app. Read lib/home_screen_new.dart (or lib/home_screen.dart if renamed), lib/theme_provider.dart, lib/quran/quran_reader_screen.dart (for Arabic text styling) and lib/services/notification_service.dart first.

Task: build the Azkar feature's structure, not its religious content. Create a JSON asset format (category, Arabic text, translation, source reference, repeat count) and load it from assets/azkar/. Ship it with an empty data file and a clearly marked sample entry format in a README inside that folder; the owner will supply the texts from a source they have verified. Do not write, recall, paraphrase or translate any dhikr, hadith or Quran text yourself, and do not fill the data file from memory. Screens: a category list (morning, evening, after prayer), and a reader that shows one item at a time with a tap counter up to its repeat count, haptic feedback on completion and swipe to the next item. Optional reminders: one morning and one evening notification at user-chosen times, default off, on a low-importance channel. Arabic text uses the app's existing Quran font setting and right-to-left layout.

Tests: unit tests for JSON parsing including a malformed entry, and a widget test for the counter reaching its repeat count.

Rules: make the smallest change that fully solves the task; add no new dependency for a few lines of code; never commit secrets, keystores, key.properties or local.properties; work on a new branch and never push to main; never alter Quran text; any change to prayer-time calculation needs tests against a trusted reference for 3 cities (one high-latitude) on 3 dates (one a DST change); run `flutter analyze` and `flutter test` before finishing; end with an honest report of what was and was not verified, stating explicitly what was not tested on a real phone.
```

### V-14 Prayer tracker

- **What and why:** Mark each prayer as prayed, see a weekly view and a streak, and keep a count of missed prayers to make up. It turns the app from a clock into a habit tool. All data stays on the phone, which matters for something this personal.
- **Effort:** 4 h
- **Model:** Opus 5.5 (`claude-opus-5-5`)
- **Release:** later

```text
You are working on Salat Time, a Flutter prayer-times app. Read lib/home_screen_new.dart (or lib/home_screen.dart if renamed), lib/prayer_times_provider.dart and lib/theme_provider.dart first.

Task: add a prayer tracker that stores everything on the device only. Each of the five prayers on the home list gets a check control (prayed on time, prayed late, missed, not marked). Store one compact record per day in shared_preferences as JSON, keyed by local date; do not add a database dependency. Add a tracker screen with a seven-day grid, the current streak of fully prayed days, and a running count of missed prayers that the user can decrease when they make one up. Only today and past days can be marked. Provide "export my data" as a JSON file through the system share sheet if a share plugin is already a dependency, and "delete all tracker data" with a confirmation. Never send this data anywhere and do not include it in any analytics or crash report.

Tests: unit tests for streak calculation (including a gap and the current unfinished day), the missed counter, and storage round-trip. A widget test for marking a prayer.

Rules: make the smallest change that fully solves the task; add no new dependency for a few lines of code; never commit secrets, keystores, key.properties or local.properties; work on a new branch and never push to main; never alter Quran text; any change to prayer-time calculation needs tests against a trusted reference for 3 cities (one high-latitude) on 3 dates (one a DST change); run `flutter analyze` and `flutter test` before finishing; end with an honest report of what was and was not verified, stating explicitly what was not tested on a real phone.
```

### V-15 Auto-silence during prayer

- **What and why:** Put the phone on Do Not Disturb for a chosen number of minutes after each Adhan, then restore it. A phone ringing in the mosque is a universal embarrassment. It is last because it needs the special Do Not Disturb access permission, which adds an onboarding step and policy scrutiny.
- **Effort:** 3 h
- **Model:** Fable 5.2 (`claude-fable-5-2`)
- **Release:** later

```text
You are working on Salat Time, a Flutter prayer-times app (Android first). Read android/app/src/main/AndroidManifest.xml, lib/services/prayer_time_scheduler.dart, lib/services/permission_service.dart and lib/settings_screen.dart first.

Task: first write a short design note in your reply, before any code, covering: which Android API changes the interruption filter, that it requires the user to grant notification-policy (Do Not Disturb) access on a system settings page, how the previous ringer state is restored reliably if the phone reboots or the app is killed during the quiet window, what happens if the user changes the ringer mode manually during the window (their choice must win), and the current Google Play policy position on ACCESS_NOTIFICATION_POLICY as far as you can establish it, stating clearly what you could not verify. Then stop and wait for the owner's go-ahead.

After approval: add a setting "Silence phone during prayer" (default off) with a duration (10, 15, 20, 30 minutes) and per-prayer switches. Request the access only when the user turns the setting on, with an explanation screen first. Start the quiet window when the Adhan notification is dismissed or finishes, not when it starts, so the Adhan itself is heard. Schedule the restore with an alarm and also restore on next app start if the window has passed.

Tests: unit tests for the state machine (start, restore, manual change during the window, restore after restart).

Rules: make the smallest change that fully solves the task; add no new dependency for a few lines of code; never commit secrets, keystores, key.properties or local.properties; work on a new branch and never push to main; never alter Quran text; any change to prayer-time calculation needs tests against a trusted reference for 3 cities (one high-latitude) on 3 dates (one a DST change); run `flutter analyze` and `flutter test` before finishing; end with an honest report of what was and was not verified, stating explicitly what was not tested on a real phone.
```

## 3–7. Schedule, task cards, weekly review prompt, owner checklist, release checklist

Pending the v1.0 feature choice above.

## Sources for Play policy facts (checked 2026-11-16)

- [Target API level requirements for Google Play apps](https://support.google.com/googleplay/android-developer/answer/11926878)
- [App testing requirements for new personal developer accounts](https://support.google.com/googleplay/android-developer/answer/14151465?hl=en)
- [Schedule exact alarms are denied by default (Android 14)](https://developer.android.com/about/versions/14/changes/schedule-exact-alarms)
- [Schedule alarms: exact alarm permissions](https://d.android.com/training/scheduling/alarms)
- [Understanding foreground service and full-screen intent requirements](https://support.google.com/googleplay/android-developer/answer/13392821)
