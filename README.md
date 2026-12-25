# Season Launcher

Android Flutter launcher with focus blocking, usage metrics, and a minimal home screen.

## Run

```sh
flutter pub get
flutter run
```

Set Season Launcher as the default home app and enable its accessibility service for blocking apps launched outside the launcher. Screen time and scroll metrics require their Android permissions.

## Focus blocking

- **Strict mode:** A running block can be extended, but cannot be shortened, changed to normal mode, or ended from the app. Its timer uses Android elapsed time, so changing the clock during a boot does not end it early. After a restart, the remaining time is restored from the saved wall clock deadline.
- **Normal mode:** Unblocking requires a 60 second wait, plus one minute for each earlier unblock that day. Leaving the screen restarts the wait. Afterward, the user must type a full sentence. The text field rejects pasted text.
- Phone and system Settings are excluded from blocking. Strict mode can still be bypassed by disabling accessibility, uninstalling the app, or using safe mode.

Run `flutter test` for the unblock screen test and `flutter build apk --debug` to build an Android APK.

Weather data comes from Open-Meteo's free tier, which is intended for non-commercial use.
