# Inkmory

Flutter application for stylus dictation on Android tablets.

## Phase 1

- Native stylus-only `MotionEvent` input with pressure-aware strokes
- Handwriting canvas with ruled-paper background
- Undo, eraser mode, clear, explicit save, and automatic save on pause/change
- Local note persistence in `SharedPreferences` as JSON, including point order and pressure
- Starter English word library with next-word navigation and meanings
- Android TextToSpeech pronunciation for each target word
- ML Kit Digital Ink Recognition (`en-US`) with on-demand model download
- Candidate normalization and exact spelling validation against the current target word

The saved point sequence is intentionally kept as `(x, y, pressure)` per stroke and is now mapped to ML Kit `Ink` for recognition.

## Phase 3

- Native SQLite database for words, review state, daily tasks, and active mistakes
- SM-2 scheduling with ease factor, interval, repetitions, lapses, and due time
- Daily task generation prioritizing due reviews and then new words
- Recognition results update review state; failed spelling answers enter the mistake book
- Daily task and mistake book dialogs are available from the bottom toolbar

## Flutter development

Run from this repository root:

```sh
flutter pub get
flutter analyze
flutter test
flutter build apk --debug
flutter run
```

Install the Android SDK and accept its licenses (`flutter doctor --android-licenses`).
The current build is configured for Flutter 3.50.2, Gradle 9.5.0 and Android
Gradle Plugin 9.3.1. Install Android API 36, Build-Tools 36.0.0 and NDK
28.2.13676358. Configure the SDK with `flutter config --android-sdk <sdk-path>`.
The Gradle wrapper uses the Huawei Cloud distribution mirror to avoid GitHub
download timeouts and verifies the archive against Gradle's official SHA-256.
Flutter configures `android/local.properties` for the local SDK installation.
The Flutter interface lives in `lib/main.dart`. Android platform channels and
the stylus PlatformView live in `android/app/src/main/java/com/inkmory`.
This application currently supports Android only: native MotionEvent capture,
TTS, ML Kit and SQLite are intentionally retained behind the platform channel.
The application ID and SQLite/SharedPreferences names remain unchanged so an
update signed with the same key can retain existing learning and ink data.
Daily tasks are fixed at five words per day (due reviews before new words).
The top handwriting candidate is graded without removing internal punctuation.
Each task accepts one answer; wrong answers can be practiced from the mistake book.
