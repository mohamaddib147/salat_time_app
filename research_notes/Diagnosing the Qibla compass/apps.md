# How other apps guide the user

## Google Qibla Finder

### Takeaway
Google describes a geographic path and a live camera line. The Android camera view uses the device compass, so comparing live pointers on the same phone checks consistency only. [Google Help](https://support.google.com/faqs/answer/7364753?hl=en) · [Google’s illustrated AR description](https://blog.google/company-news/inside-google/around-the-globe/google-europe/finding-qibla-augmented-reality/)

### Cited Findings
- Official documentation says GPS or a manually supplied position defines the great-circle route, which can curve on a flat map. Haversine computes distance. It does not by itself supply the signed initial azimuth. Google recommends compass calibration. Its illustrated Android camera experience holds the phone up and draws a line in the scene. [Google Help](https://support.google.com/faqs/answer/7364753?hl=en) · [AR illustration](https://blog.google/company-news/inside-google/around-the-globe/google-europe/finding-qibla-augmented-reality/)
- The separate desktop map is accessible at Google's desktop Finder URL. The page requires JavaScript. Google’s help explicitly describes the line on the map. [Desktop Finder](https://qiblafinder.withgoogle.com/intl/en/desktop/finder) · [How it works](https://support.google.com/faqs/answer/7364753?hl=en)

### Inferences
- Reading the local tangent of a map path against a mapped road or building gives a compass-independent comparison if the user matches the real landmark by eye and ignores any live phone-direction icon. The camera overlay alone cannot establish an independent heading.

### Gaps
- Google’s help does not specify its Android sensor selection, fusion algorithm, numerical tilt limits, calibration thresholds, or an automatic switch to the map on low confidence. Do not present any as verified.

## Prayer Times for Android by Metin Kale

### Takeaway
The Play flavor implements both a magnetic compass and a user-selectable map whose geodesic line takes position as its sole dynamic input. Pin all code citations to commit 0b2a8e7. [Mode selection](https://github.com/metinkale38/prayer-times-android/blob/0b2a8e70fa01e7500018a15c179089be52622f2c/app/src/main/java/com/metinkale/prayer/compass/MainFragment.kt#L139-L175) · [Play map](https://github.com/metinkale38/prayer-times-android/blob/0b2a8e70fa01e7500018a15c179089be52622f2c/app/src/play/java/com/metinkale/prayer/compass/FragMap.kt#L134-L170)

### Cited Findings
- The compass screen can use Android last-known location or a saved prayer city. The source explicitly computes a spherical initial angle to the Kaaba with atan2. [Location selection](https://github.com/metinkale38/prayer-times-android/blob/0b2a8e70fa01e7500018a15c179089be52622f2c/app/src/main/java/com/metinkale/prayer/compass/MainFragment.kt#L71-L111) · [Formula](https://github.com/metinkale38/prayer-times-android/blob/0b2a8e70fa01e7500018a15c179089be52622f2c/app/src/main/java/com/metinkale/prayer/compass/MainFragment.kt#L191-L229)
- The native Java class registers an accelerometer and magnetic-field sensor. A calibration fragment opens on the first reported status below high. The UI resource tells the user to tilt and move the phone three times as illustrated. A calibration dialog displays accuracy. [Sensors and calibration trigger](https://github.com/metinkale38/prayer-times-android/blob/0b2a8e70fa01e7500018a15c179089be52622f2c/app/src/main/java/com/metinkale/prayer/compass/magnetic/MagneticCompass.java#L87-L136) · [Calibration wording](https://github.com/metinkale38/prayer-times-android/blob/0b2a8e70fa01e7500018a15c179089be52622f2c/app/src/main/res/values/compass.xml) · [Calibration status](https://github.com/metinkale38/prayer-times-android/blob/0b2a8e70fa01e7500018a15c179089be52622f2c/app/src/main/java/com/metinkale/prayer/compass/magnetic/CalibrationFragment.kt#L76-L116)
- The map switch is exposed as a user action. Only the Play flavor opens FragMap. The map creates a geodesic from the user location to the Kaaba and overlays the location uncertainty circle on a hybrid map. [Mode switch](https://github.com/metinkale38/prayer-times-android/blob/0b2a8e70fa01e7500018a15c179089be52622f2c/app/src/main/java/com/metinkale/prayer/compass/MainFragment.kt#L139-L175) · [Map type](https://github.com/metinkale38/prayer-times-android/blob/0b2a8e70fa01e7500018a15c179089be52622f2c/app/src/play/java/com/metinkale/prayer/compass/FragMap.kt#L111-L117) · [Geodesic and circle](https://github.com/metinkale38/prayer-times-android/blob/0b2a8e70fa01e7500018a15c179089be52622f2c/app/src/play/java/com/metinkale/prayer/compass/FragMap.kt#L134-L170)

### Inferences
- The map line can support landmark alignment without using the phone's measured heading. Choosing the mode explicitly is different from a program switching modes in response to low confidence.

### Gaps
- The inspected instructions describe movement during calibration. A mandatory flat posture for normal use and a numerical maximum tilt are undocumented in these sources. No handset trial of this app was performed. Its magnetic compass is not an independent truth reference on the Note.

## Muslim Pro Android

### Takeaway
Muslim Pro’s own Android help distinguishes a wrong numeric bearing from a correct number with a wrong pointer. Its instructions describe manual alignment when digital compass support is missing. [Muslim Pro Android help](https://support.muslimpro.com/help/en/articles/how-to-access-qibla-on-muslim-pro-app)

### Cited Findings
- It obtains location through location services (network or GPS), offers a target button to refresh, and advises laying the phone flat. It lists vehicles, magnetic closures and nearby electronics as interference. Its calibration advice is five or six large figure eights or rotations about three axes. [Official troubleshooting](https://support.muslimpro.com/help/en/articles/how-to-access-qibla-on-muslim-pro-app)
- For a correct numeric value with an unmoving dial, the Android guidance describes using the north indicator or sun icon to align manually. This is a documented user-visible fallback. The support article carries a 2014 last-updated date. [Official Android guidance](https://support.muslimpro.com/help/en/articles/how-to-access-qibla-on-muslim-pro-app)

### Inferences
- A prompt or the completion of a figure eight alone cannot validate the direction of an ambient magnetic field. Compare to a known landmark.

### Gaps
- Muslim Pro does not identify its sensor API, filter, or low-confidence thresholds in that article. The supported behavior above was verified in publisher documentation, not in the current Android binary.
