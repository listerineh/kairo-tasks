<p align="center">
  <img src="assets/icons/app_icon_1024.png" alt="Kairo" width="96" height="96">
</p>

<h1 align="center">Kairo</h1>

<p align="center">A calm task app for planning today, focusing on one thing, and getting things done with friends.</p>

<p align="center">
  <a href="https://github.com/listerineh/kairo-tasks/actions/workflows/ci.yml"><img src="https://github.com/listerineh/kairo-tasks/actions/workflows/ci.yml/badge.svg" alt="CI"></a>
  <a href="https://github.com/listerineh/kairo-tasks/actions/workflows/release.yml"><img src="https://github.com/listerineh/kairo-tasks/actions/workflows/release.yml/badge.svg" alt="Android release"></a>
  <a href="https://github.com/listerineh/kairo-tasks/actions/workflows/release_ios.yml"><img src="https://github.com/listerineh/kairo-tasks/actions/workflows/release_ios.yml/badge.svg" alt="iOS release"></a>
  <a href="CHANGELOG.md"><img src="https://img.shields.io/badge/version-2.8.3-1E5B45" alt="Version 2.8.3"></a>
  <img src="https://img.shields.io/badge/Flutter-3.47-02569B?logo=flutter" alt="Flutter 3.47">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-121417" alt="MIT license"></a>
</p>

<p align="center">
  <img src="store/screenshots/ios-6.9/01-hoy.png" alt="Hoy" width="200">
  <img src="store/screenshots/ios-6.9/03-planear.png" alt="Planear" width="200">
  <img src="store/screenshots/ios-6.9/02-foco.png" alt="Foco" width="200">
  <img src="store/screenshots/ios-6.9/04-juntos.png" alt="Juntos" width="200">
</p>

## Overview

Kairo is a mobile task manager for iOS and Android built around **today** rather than a backlog. Hoy shows what matters now, Foco runs one task at a time, and the Muro shows what your friends achieve, with shared tasks and nudges one tap away. Kairo, a calico cat drawn in code, reacts to the day and suggests what to do next.

It is designed for people who find long lists overwhelming, including people with ADHD or autism. It is accessible by default and works fully offline. The name comes from the Greek *kairos*, the opportune moment.

## Capabilities

| Area | |
| --- | --- |
| **Planning** | Hoy for today, Planear with day, week, month and list views, Algún día for undated tasks, goals with progress, search across every task, a streak with its own view |
| **Focus** | Pomodoro-style rounds and rests that survive backgrounding; soft reminders |
| **Collaboration** | Friends, shared tasks, nudges, friends' calendars with private "busy" blocks, realtime updates and push |
| **Offline** | Tasks, goals and photos work with no connection and sync when it returns |
| **Accessibility** | 44 pt targets, text up to 200%, reduced motion, optional haptics, screen-reader labels, Spanish and English |
| **Privacy** | Row Level Security on every table, photos stripped of location, account deletion in the app, no tracking |

The full catalog is in the [product overview](docs/product/overview.md).

## Architecture

```mermaid
flowchart LR
  App["Flutter app<br/>Clean Architecture · BLoC"] --> Local[("SQLite cache<br/>+ outboxes")]
  App -- "RLS" --> Supabase["Supabase<br/>Postgres · Auth · Realtime<br/>Storage · Edge Functions"]
  Supabase --> FCM["Firebase Cloud Messaging"] --> App
```

Feature-first Clean Architecture with BLoC, offline-first repositories, and Supabase as the backend. See [architecture](docs/engineering/architecture.md), [data model](docs/engineering/data-model.md) and [offline sync](docs/engineering/offline-sync.md).

## Quick start

With Flutter 3.47 and Xcode or the Android SDK installed:

```bash
git clone https://github.com/listerineh/kairo-tasks.git && cd kairo-tasks
cp .env.example .env   # fill in your Supabase and Google client values
flutter pub get
dart run build_runner build --delete-conflicting-outputs
flutter run --dart-define-from-file=.env
```

Machine setup, configuration and everyday commands are in [development](docs/engineering/development.md). A new backend is set up as in [Supabase](docs/operations/supabase.md).

## Documentation

The [handbook](docs/README.md) indexes every document by reader: product, engineering, operations, security and decision records.

## Project status

Kairo 2.0 was released on 2026-11-12 as an Android APK. Versions 2.1 to 2.10 are built and waiting for the first App Store and Google Play release; what blocks it and what comes next are in the [roadmap](docs/product/roadmap.md). Versions and release notes are in the [changelog](CHANGELOG.md).

## Security

Please report vulnerabilities privately as described in [SECURITY.md](SECURITY.md), not in public issues.

## Contributing

Read [CONTRIBUTING.md](CONTRIBUTING.md) before opening a pull request. AI coding agents follow [AGENTS.md](AGENTS.md).

## License

[MIT](LICENSE).
