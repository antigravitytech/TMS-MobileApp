# Sabi Pipu

Sabi Pipu is a Flutter app for iOS and Android that brings work, home and
community into one place. One account can belong to several workspaces, and
each workspace type gets its own home screen, tabs and tools.

## Contents

- [Requirements](#requirements)
- [Getting started](#getting-started)
- [Configuration](#configuration)
- [Running in development](#running-in-development)
- [Building for release](#building-for-release)
- [Checks and tests](#checks-and-tests)
- [About the app](#about-the-app)
- [Project structure](#project-structure)
- [Tech stack](#tech-stack)
- [Documentation](#documentation)

## Requirements

- Flutter 3.44.8 (Dart 3.12.2)
- Android: Android SDK Platform 37
- iOS: macOS with Xcode and CocoaPods; the minimum deployment target is iOS 14.0

Run `flutter doctor -v` to check your setup.

## Getting started

```sh
git clone <repository-url>
cd sabi_pipu_tms
./tool/bootstrap        # install packages
./tool/run              # create .env on first run and launch the app
```

## Configuration

Settings come from a `.env` file in the project root. `./tool/run` creates it
from [`.env.example`](.env.example) the first time. Git ignores this file, so
each machine needs its own copy.

| Variable | Description |
| --- | --- |
| `DATA_SOURCE` | `mock` runs on local sample data with no backend. `live` connects to the API. |
| `API_BASE_URL` | Backend base URL, required when `DATA_SOURCE=live`. |
| `OAUTH_REDIRECT_URI` | Optional HTTPS `/auth/callback` URL that turns on Google and Microsoft sign-in. |
| `PUBLIC_WEB_URL` | Public web app address used in shareable guest-pass links. |

These values are compiled into the app with `--dart-define-from-file=.env`;
the app doesn't read the file at run time. After you edit `.env`, stop the app
and launch it again. Never put passwords, tokens or other secrets in `.env`,
because anyone with the app can read them.

## Running in development

Development builds run in debug mode with hot reload. Use mock mode to work
without a backend:

```dotenv
DATA_SOURCE=mock
```

Or set live mode to work against the test backend:

```dotenv
DATA_SOURCE=live
API_BASE_URL=https://<test-api-host>
```

Then launch the app:

```sh
flutter devices             # list emulators and connected phones
./tool/run -d <device-id>   # run on one of them using .env
```

- **VS Code:** pick **Sabi Pipu (.env)** in Run and Debug.
- **Android Studio:** add `--dart-define-from-file=.env` to the Flutter run
  configuration's additional run arguments.

## Building for release

Release builds go to the App Store and Google Play. Before you build, set
`.env` to production:

```dotenv
DATA_SOURCE=live
API_BASE_URL=https://<production-api-host>
```

Raise `version:` in [`pubspec.yaml`](pubspec.yaml) for every upload. The part
after `+` is the build number, and each store needs a new one every time.

Always pass `--dart-define-from-file=.env`. A build without it silently falls
back to mock mode.

### iOS (App Store)

On a Mac:

```sh
flutter clean && flutter pub get
cd ios && pod install && cd ..
flutter build ipa --release --dart-define-from-file=.env
```

Upload `build/ios/ipa/*.ipa` with Transporter, or open
`build/ios/archive/Runner.xcarchive` in Xcode Organizer and choose
**Distribute App**.

To archive from Xcode instead, first run the command below, then open
`ios/Runner.xcworkspace` (not `.xcodeproj`) and choose **Product → Archive**.
Run it again before every archive, because a later `flutter run` without the
flag resets the values to mock.

```sh
flutter build ios --config-only --release --dart-define-from-file=.env
```

In Xcode, set your team under **Runner → Signing & Capabilities**. The bundle
ID is `com.antigravitygroup.sabi_pipu_tms`.

### Android (Google Play)

```sh
flutter build appbundle --release --dart-define-from-file=.env
```

Upload `build/app/outputs/bundle/release/app-release.aab` to the Play Console.
For a test build to install directly, use `flutter build apk --release
--dart-define-from-file=.env`.

> **Note:** the Android release build is currently signed with the debug key
> (`android/app/build.gradle.kts`). Google Play rejects it until you set up an
> upload keystore and a release `signingConfig`.

### Checking a release build

Install the build through TestFlight or Play internal testing and sign in. If
you see sample workspaces instead of your own, it was built in mock mode.

## Checks and tests

```sh
./tool/check                          # analyze and run every test
flutter test test/modules/<feature>   # run one feature's tests
dart format <files>                   # format edited Dart files
```

In CI, run `./tool/bootstrap --enforce-lockfile` and then `./tool/check`.

## About the app

Each workspace type comes with its own set of tools.

| Workspace | What it covers |
| --- | --- |
| **Business** | Tasks, approvals, projects, teams and organogram, attendance, reports, performance, front desk visitors, chat, files, calendar, journal and birthdays |
| **Individual** | Gigs, clients, proposals, invoices with payment tracking, time tracking and tasks |
| **Family** | Chores, school work, shopping list, bills, errands, family plans, household members and invites, gate visitor log, points and rewards, and a kid view |
| **Specials** | Church, estate, alumni, event or wedding, committee and club spaces, each with its own tools such as giving, levies, dues, seating, minutes or fees |

All workspaces also share:

- Sign-in with email, and with Google or Microsoft when configured
- Account and workspace switching, with workspace sign-up and approval
- Notifications and live updates
- Settings for profile, security and biometric lock, language, notifications,
  blocked people and account deletion
- English copy with support for more languages

### Data modes

- **Mock:** runs on local sample data, and every workspace and tool can be
  previewed offline.
- **Live:** uses the backend for sign-in, accounts, workspace enrollment,
  profile setup and the API-backed Home and tools. Anything the backend doesn't
  cover yet stays closed in live mode.

## Project structure

```text
lib/
├── app/        App widget and startup
├── core/       Configuration, networking, and platform services
├── l10n/       Localization helpers
├── modules/    One folder per feature
├── router/     AutoRoute routes and guards
├── shared/     Design system, shared widgets and icons
└── theme/      Theme and colours
assets/translations/   Translation files (en.json is the source)
design/                Prototypes and backend API docs (reference only)
docs/                  Developer guides
test/                  Unit and widget tests, by feature
tool/                  Bootstrap, run, check and translation scripts
```

Each feature in `lib/modules/<feature>/` is split into layers as needed:

- `domain/`: models
- `data/`: repositories, with separate mock and live versions
- `application/`: Riverpod notifiers for state and workflow
- `presentation/`: screens and widgets

## Tech stack

- [Flutter](https://flutter.dev) and Dart
- [Riverpod](https://riverpod.dev) for state
- [AutoRoute](https://pub.dev/packages/auto_route) for navigation
- [Dio](https://pub.dev/packages/dio) for networking
- [easy_localization](https://pub.dev/packages/easy_localization) for translations
- `flutter_secure_storage` for the session; Iconsax and Lucide icons

## Documentation

- [Development workflow](docs/development.md)
- [Architecture and web-to-mobile map](docs/mobile-architecture.md)
- [Backend integration notes](docs/backend-integration.md)
- [Localization guide](docs/localization.md)
- [Project instructions for contributors and agents](AGENTS.md)
