# Inkmory

Flutter 0.4.3 application for handwriting dictation on Android tablets.

The UI follows a warm paper-journal direction inspired by PawMate's UI guide.
Design tokens/components, deterministic crayon icons and preview instructions
are documented in `lib/design/README.md`. The Android adaptive launcher icon
uses the same book-and-pen artwork as the in-app mark.

## Application

- Bottom navigation: Words, Plans, Me; Chinese/English UI and five global themes.
- Import searchable text PDFs, preview and deselect extracted dictionary words,
  set a daily goal from 1 to 100, and adjust the goal from the active book card.
- Daily word lists, independently scheduled reviews (1/2/4/7/15/30 days after successful reviews), mistake
  and familiar word books, a calendar, weekly unique-word counts and study streaks.
- Dictation uses embedded Kokoro British/American voices with configurable
  repetitions and post-word intervals. Words blur during playback and recall.
- Offline ECDICT lookup across 770,611 entries; word cards include definitions,
  phonetics, inflections and clickable base forms. Base forms themselves do not
  display a redundant lemma section.
- Word cards have a fixed close header and a Familiar action next to the word.
  Supplementary bilingual examples, collocations and word relationships are
  available for the 100 starter words; missing supplements are clearly indicated.
- Write with the stylus directly on each answer-cell underline. After three
  seconds without strokes, ML Kit recognizes the ink and fills that same cell.
  No handwriting dialog opens. Continuing a stroke cancels the pending timer;
  stale recognition results cannot overwrite newer ink. Fingers scroll the list.
  Failed recognition retains ink for retry; Rewrite clears the current answer.
  The shortened underline and the right-side Rewrite action have fixed slots;
  recognition status never takes height away from the writing area.
  Pen moves update an isolated ink layer with incremental smooth paths, without
  rebuilding the writing widget. Original samples are retained for recognition.
  Crayon border drawing commands use a bounded cache to avoid recomputing grain.
  Legacy native canvas notes remain stored separately.
- Responsive constrained-width layouts; calendar/chart switch from side-by-side
  to stacked, toolbars wrap, dialogs scroll independently, and rotation preserves
  learning state and text fields. No forced orientation.

## Build

Speech uses `sherpa_onnx` 2.0.4 and `piper_phonemize` 1.6.1. The model is bundled
in `assets/kokoro/` and copied atomically to private storage on first use. No
system TTS engine or network connection is needed for speech. US selects Bella
(speaker 1, `en-us` phonemes); UK selects Emma (speaker 7, `en` phonemes).
The 11-speaker v0.19 mapping is checked at initialization. Inference runs in a
persistent background isolate; WAV files are cached separately per accent/text.
Stopping playback invalidates pending requests so late synthesis cannot play.

Run `./tools/prepare-kokoro.ps1` to restore the large ignored model assets, then
`./tools/verify-kokoro.ps1` before building. Source/mirror URLs and file hashes
are in `assets/kokoro/MANIFEST.json`. Windows synthesis smoke test:
`dart run tools/smoke-kokoro.dart`. Device synthesis/playback test:
`flutter test integration_test/kokoro_device_test.dart -d DEVICE_ID --no-uninstall`.
Device-test targets use the separate `com.inkmory.devtest` application ID to keep
the user's app and learning data isolated. Flutter 3.50 defaults to uninstalling
integration-test apps afterward; always include `--no-uninstall`.

Licenses are distinct: Kokoro weights and sherpa-onnx use Apache-2.0, while the
piper-phonemize/eSpeak NG frontend uses GPL-3.0-or-later. License texts are bundled
and listed in-app. Distributing builds with this frontend requires complying
with GPL terms, including corresponding-source obligations; it is not an
Apache-only dependency stack. Original app source licensing is not changed here.

Configured with Flutter 3.50.2, Android API/Build-Tools 36, NDK 28.2.13676358,
Gradle 9.5.0 and Android Gradle Plugin 9.3.1. Android 8.0/API 26 is the minimum.

```powershell
flutter config --android-sdk D:/binary/Android/sdk
flutter pub get
flutter analyze
flutter test
flutter build apk --release
```

Output: `build/app/outputs/flutter-apk/app-release.apk`. This repository currently
uses the local Android debug key for an installable optimized build; configure
your own protected release signing before publishing to an app store.

### Offline assets

The Android asset `android/app/src/main/assets/dictionary.pack` contains the
compressed full dictionary (about 53 MB). On first lookup it is installed into
app-private no-backup storage (about 251 MB uncompressed). No desktop dictionary
server is required by the app.
The `.pack` suffix is intentional: AAPT automatically decompresses `.gz` assets.

To regenerate assets from ECDICT:

```powershell
node prototype/build-dictionary.cjs
node tools/prepare-assets.cjs
```

The SQLite builder verifies the upstream Git blob hash before importing. A full
CSV path may be supplied instead of downloading. See `prototype/START.md`.
The generated prototype database is ignored by Git; the compressed Android asset
and small Flutter learning-content JSON are needed for an app build.

## Storage and native bridge

- `lib/core.dart`: serializable learning model, task selection, scheduling,
  familiar/mistake handling and queued state persistence.
- `lib/main.dart`: adaptive application pages and plan import preview.
- `lib/word_card.dart`, `lib/ink_dialog.dart`: responsive dialogs.
- Android `DictionaryStore`: read-only dictionary SQL queries on a worker thread.
- Android `AppStateStore`: atomic SQLite learning-state checkpoints.
- Android `MainActivity`: platform channel, PDF file picker/text extraction,
  completed-utterance TTS, ML Kit and native handwriting PlatformView.
- Old v0.1 SQLite review records are imported into a separate legacy plan. Old
  files remain intact. Stroke notes retain their SharedPreferences storage.

## Verification and device acceptance

Tests cover quota boundaries, daily scheduling, repeated grading, overdue tasks,
familiar exclusions, persistence, 600x960 / 800x1280 / 1280x800 layouts, rotation,
language/theme switching, the fixed word-card close button and short-landscape
dialogs with the on-screen keyboard visible (daily goal and PDF preview).

On 2026-12-12, an Android 14 tablet (2405CRPFDC, 1600x2560) was used to install
and launch the release APK, load the full dictionary and legacy learning state,
and inspect portrait/landscape layouts. This exposed R8 full-mode issues in Room
and ML Kit: reflective constructors and Random initialization guards now have
targeted keep rules in `android/app/proguard-rules.pro`. ML Kit initializes on
the tablet after those fixes; diagnostics are retained for initialization errors.

On 2026-12-14, the Android tablet integration test synthesized US and UK "water"
with Kokoro and waited for native playback completion for both. The desktop
smoke test also verified different US/UK phoneme sequences and generated audio.
Real-device checks are still required for stylus pressure/palm interaction,
ML Kit model downloads and representative PDFs.
The English recognition model requires a first-time network download. PDFs must
have a text layer (up to 50 MB / 1,000 pages); scanned PDFs need OCR first.
Import recognizes headwords before part-of-speech markers across merged columns
(including Oxford-style CEFR lists); simpler lists fall back to leading words.
Wide horizontal gaps are also preserved as column boundaries. It provides a
selection preview; arbitrary multi-column layouts may need manual deselection.

## Sources

ECDICT: https://github.com/skywind3000/ECDICT (MIT license included in assets and
the in-app license page). Dictionary phonetics are mainly British, not distinct
British/American IPA. Supplemental examples, collocations and synonyms/antonyms
are generated learning content, separate from upstream dictionary fields.
PDFBox-Android: https://github.com/TomRoush/PdfBox-Android (Apache-2.0).
ML Kit: https://developers.google.com/ml-kit/vision/digital-ink-recognition/android.

The approved HTML prototype remains in `prototype/` for reference.
