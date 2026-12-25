# Season Launcher
1. flutter create --org com.example --platforms=android seasonlauncher
2. Copy this zip's lib/ and android/ folders into seasonlauncher/, replacing files.
3. cd seasonlauncher
4. flutter pub add geolocator http shared_preferences
5. rm test/widget_test.dart
6. flutter run   (or: flutter build apk)
Then press Home and choose Season Launcher.
Weather: open-meteo.com (free tier is for non-commercial use).
