# Development

| | |
| --- | --- |
| **Purpose** | Setting up a machine, configuring the app, and the day-to-day commands |
| **Audience** | Engineers joining the project |
| **Last reviewed** | 2026-12-30, V 02.10.02 |

## Requirements

| Tool | Version | Notes |
| --- | --- | --- |
| macOS | Apple Silicon recommended | Needed for iOS builds |
| Flutter | 3.47.x (CI uses 3.47.1) | `flutter doctor` must be clean for the targets you build |
| Xcode | Latest stable, with Command Line Tools | iOS simulator and device builds |
| CocoaPods | Latest | `brew install cocoapods` |
| Android SDK | Command-line tools | APK and AAB builds |
| Supabase CLI | Latest | Only for backend work ([Supabase](../operations/supabase.md)) |

## Configuration

The app reads its configuration at build time from `.env` through `--dart-define-from-file`. Copy the template and fill it in; `.env` is never committed.

```bash
cp .env.example .env
```

| Variable | Source | Purpose |
| --- | --- | --- |
| `SUPABASE_URL` | Supabase project settings | API URL |
| `SUPABASE_ANON_KEY` | Supabase project settings | Public anon key |
| `LOGS_API_KEY` | A random UUID, the same as the `logs` function secret | Authenticates client logs |
| `GOOGLE_WEB_CLIENT_ID` | Google Cloud Console | Google sign-in (server client) |
| `GOOGLE_IOS_CLIENT_ID` | Google Cloud Console | Google sign-in on iOS |

iOS also needs `ios/Flutter/Env.xcconfig` with `REVERSED_GOOGLE_CLIENT_ID=com.googleusercontent.apps.<IOS_CLIENT_ID>`. Firebase files (`android/app/google-services.json`, `ios/Runner/GoogleService-Info.plist`) come from the Firebase console.

To point at your own backend, follow [Supabase](../operations/supabase.md).

## First run

```bash
flutter pub get
dart run build_runner build --delete-conflicting-outputs
flutter gen-l10n
flutter run -d "iPhone 17 Pro" --dart-define-from-file=.env
```

## Everyday commands

| Task | Command |
| --- | --- |
| Static analysis | `flutter analyze` |
| Tests | `flutter test` |
| Update goldens (recorded on Linux) | `tool/update_goldens.sh`, see [testing](testing.md#goldens) |
| Code generation (DI, drift) | `dart run build_runner build --delete-conflicting-outputs` |
| Strings | `flutter gen-l10n` |
| Export the device schema | `dart run drift_dev schema dump lib/core/database/app_database.dart drift_schemas/` |
| Generate schema test helpers | `dart run drift_dev schema generate drift_schemas/ test/core/database/generated/` |
| Android build | `flutter build apk --release --dart-define-from-file=.env` |

## Generated code

Do not edit these files by hand; run the generator. The ones that are not committed must be generated after a fresh clone.

| File | Generator | Committed |
| --- | --- | --- |
| `lib/app/di/injection.config.dart` | `injectable_generator` | Yes |
| `lib/core/database/app_database.g.dart` | `drift_dev` | No |
| `lib/generated/app_localizations*.dart` | `flutter gen-l10n` | No |
| `test/core/database/generated/` | `drift_dev schema generate` | Yes |

`drift_dev` is pinned below 2.32 because newer versions need analyzer 10, which `injectable_generator` does not support yet.

## Strings

Add every user-facing string to `lib/l10n/app_es.arb` (the template; placeholder metadata goes only here) and `lib/l10n/app_en.arb`, then run `flutter gen-l10n`. Spanish copy is written first; English follows it.

## Running on a phone

- **iOS simulator:** `flutter run -d "iPhone 17 Pro" --dart-define-from-file=.env`.
- **iPhone over USB:** sign with your team in Xcode (`ios/Runner.xcworkspace`) and enable Developer Mode on the phone. For a release build without TestFlight, see [release](../operations/release.md#installing-a-local-build-on-an-iphone).
- **Android:** `flutter run` with a device or emulator attached.

## Conventions

Code style, naming, BLoC rules and commit format are in [`AGENTS.md`](../../AGENTS.md) and [CONTRIBUTING](../../CONTRIBUTING.md). Lints come from `very_good_analysis`; `flutter analyze` must report no issues.
