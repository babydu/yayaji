# Yayaji (芽芽记)

[简体中文](README.md) | [English](README.en.md)

A **fully offline** baby-care tracker built with Flutter. Feeding, sleep, diapers, growth, health and doctor visits stay on your device — no account, no upload, no network. You decide when to export a backup or share a card.

Current version: **1.1.0** (`versionCode 10001`, Android arm64-v8a)

> Website: [https://yayaji.foxzzz.site/](https://yayaji.foxzzz.site/) ([繁體中文](https://yayaji.foxzzz.site/zh-tw.html) · [English](https://yayaji.foxzzz.site/en.html)) — product overview, real screenshots, roadmap and download.

Download the APK from [CNB Releases](https://cnb.cool/foxzzz.site/yayaji/-/releases). The asset is named like `yayaji-1.0.0-arm64-v8a-release.apk`.

> **Upgrading to 1.0.0**: the application ID is now `site.foxzzz.yayaji`, so this build is a different app from earlier installs. Android will not upgrade over the old package and the old app's private data is not migrated. The backup format was renamed as well and **old-format backups are no longer supported**; after switching packages, export and import a backup again.

---

## Screenshots

Taken on a real Android device (arm64-v8a). The data shown is the built-in sample data — no real user information.

| Today | Trends | Growth |
| :---: | :---: | :---: |
| ![Today: 24-hour timeline and daily summary](docs/screenshots/en/01-today.png) | ![Trends: range stats and comparisons](docs/screenshots/en/02-trends.png) | ![Growth: reference curves and milestones](docs/screenshots/en/03-growth.png) |

| Health | Me | Bottle feeding |
| :---: | :---: | :---: |
| ![Health: signals and vaccine plan](docs/screenshots/en/04-health.png) | ![Me: baby profiles and settings](docs/screenshots/en/05-profile.png) | ![Record: bottle-feeding entry](docs/screenshots/en/06-bottle-feeding.png) |

---

## Features

### Today
- 13 built-in categories: feeding, pumping, diapers, water, sunlight, sleep, vaccines, temperature, measurements, medicine, doctor visits, care, teething — plus a quick note with a photo and a sentence.
- 24-hour timeline, daily overview, daily summary and record list; browse any past day.
- Running timers for breastfeeding and sleep that survive backgrounding and save directly as records.
- Long-press the overview to generate a shareable card for the day.
- Search entry in the header: search all records by keyword, category, date, attachment or operator.

### Trends
- Last 7 days, last 30 days, this month, last month and custom ranges, with optional weekly grouping.
- Compare against yesterday, the 7-day average or the same period last week.
- Trends and composition for feeding, sleep, diapers, water, sunlight, temperature and medicine.
- Teething, measurements, medicine, vaccines and visits are sparse health events and are excluded from trend statistics.

### Health
- **Health signals**: watch / consult-a-doctor hints based on axillary temperature, wet diapers, stool texture and sleep duration, with age-dependent thresholds.
- **Vaccine plan**: due dates calculated from the birth date and a common immunization schedule; shows vaccinated, booked, due and overdue.
- **Visit records**: clinic / department, diagnosis, doctor’s advice, follow-up date and attachments; upcoming or overdue follow-ups are highlighted at the top.
- **Health items**: teething, measurements, medicine, vaccines and visits listed by time, outside the stats window.
- All hints are rough reminders based only on local records. They are not a diagnosis and cannot replace a doctor.

### Growth
- WHO 0–60 month reference curves (approximate rounded values) with inner P15 / P85 reference lines.
- Percentiles estimated with an LMS approximation for trend reference only, not a medical conclusion.
- Optional due date in the baby profile; preterm babies can switch between corrected and chronological age.
- Milestones, a tooth-eruption chart and a growth photo album.

### Me
- Up to 6 baby profiles with birth date, due date, gender, avatar and switching.
- Family members and a default operator.
- UI language: Simplified Chinese / Traditional Chinese / English, optionally following the system; saved content keeps the name it was written with.
- Reminders: built-in feeding, vaccine and medicine alerts, plus up to 12 custom rules (N minutes since the last record, or a fixed daily time, with weekday filters and an on/off switch) and a quiet-hours window.
- Four themes, ml / fl oz units, date-swipe direction and the parenting-day rollover time.
- Custom record categories (up to 12).
- Backup: export / import JSON or zip with backward compatibility.
- About page: app overview, version, privacy policy, user agreement, open-source licenses, website feedback and a contact email. First launch requires accepting the terms.

---

## Privacy and data

- **No network permission**: the app makes no network requests and bundles no analytics or ad SDKs.
- On first launch the privacy policy and user agreement are shown; the database is only opened, and permissions are only requested, after you agree.
- All records live in a local SQLite database; photos and attachments are stored in the app’s private directory. Uninstalling removes everything.
- Notifications are local and only used for reminders and timers after you grant permission.
- Backup and sharing happen only when you explicitly use the system file picker or share sheet.
- The repository contains no signing keys, keystores or passwords.

---

## Tech stack

- Flutter 3.35+ / Dart 3
- `sqflite` local database (schema v7)
- `image_picker`, `image`, `path_provider`, `open_filex`, `share_plus`, `file_picker`, `archive`, `url_launcher`
- Lightweight in-house localization: `tr(key, {args})` with Chinese/English/Traditional Chinese dictionaries
- No third-party state-management package — `ChangeNotifier` + `InheritedNotifier` (`AppScope`)

---

## Project layout

```text
lib/
├── main.dart / app.dart          # entry point, theme, language, AppScope
├── core/                         # pure logic, no UI dependency
│   ├── format/                   # record titles and summaries
│   ├── growth/                   # 0–60 month references, LMS percentiles, corrected age
│   ├── health/                   # health-signal thresholds and hints
│   ├── notify/                   # built-in reminder rules, custom reminder model
│   ├── share/                    # daily share-card data and text
│   ├── stats/                    # daily stats, composition, ranges
│   ├── theme/                    # four themes and design tokens
│   └── time/                     # parenting day and date windows
├── data/
│   ├── categories.dart           # 13 built-in categories, types, attributes, icons
│   ├── db/                       # SQLite schema and migrations
│   ├── models/                   # Entry, Baby, Attachment, etc.
│   ├── dao/                      # table access and search
│   ├── attachment/               # attachment storage and cleanup
│   ├── transfer/                 # backup export/import, legacy compatibility
│   └── seed/                     # sample data
├── features/
│   ├── consent/                  # first-launch privacy consent
│   ├── today/                    # home, timeline, summary, sharing
│   ├── trend/                    # trends and range comparison
│   ├── health/                   # signals, vaccines, visits, health items
│   ├── growth/                   # curves, milestones, teething, album
│   ├── me/                       # profiles, members, language, reminders, backup
│   ├── record/                   # record form, category picker, attachments
│   ├── history/                  # full-library search
│   ├── share/                    # share cards and export
│   └── shell/                    # bottom navigation and timer bar
├── l10n/                         # tr, language settings, dictionaries
├── services/                     # local notifications
├── state/                        # AppState, reminder and timer controllers
└── widgets/                      # cards, timeline, tooth chart, shared widgets

test/
├── core/ data/ record/ state/ transfer/ notify/ l10n/
├── widget/                       # page and interaction tests
├── golden/                       # screenshot baselines
├── perf/                         # performance-related tests
└── stats_parity_test.dart        # stats-parity guard
```

---

## Development and build

Requirements: Flutter 3.35+, Android SDK (arm64-v8a target).

```bash
flutter pub get
flutter run

# release build (arm64-v8a only)
flutter build apk --release \
  --target-platform android-arm64 \
  --split-per-abi
```

Output: `build/app/outputs/flutter-apk/app-arm64-v8a-release.apk`. Release copies live in `dist/` named `yayaji-<version>-<abi>-release.apk` / `yayaji-<version>-release.aab`; `scripts/build_release.sh` builds, renames and prints SHA-256.

Release signing reads `~/.yayaji/keystore.properties` and the matching keystore on the build machine. Neither is part of this repository and neither should be committed.

---

## Tests

```bash
dart analyze lib test
flutter test
flutter test --update-goldens test/golden   # refresh baselines after UI changes
```

For 1.0.0: `dart analyze` is clean and all 324 tests pass, including the stats-parity guard, backup round-trips, reminder scheduling, growth references, visit records, privacy consent, dictionary-key coverage and version consistency.

---

## Recent versions

- **1.0.0**
  - First-launch privacy policy and user agreement gate; consent is persisted per terms version.
  - New "Me → About": overview, version, privacy policy, user agreement, open-source licenses, data & privacy notes, medical disclaimer and website feedback.
  - Privacy policy and user agreement bundled in Simplified Chinese, Traditional Chinese and English, readable offline.
  - Removed sample-data entry points and development-only wording; first launch shows a one-time welcome note.
  - Release builds enable R8 shrinking and disable backups and cleartext traffic.
  - Version now has a single source: `pubspec.yaml` → `lib/core/version_gen.dart`, with CI checking it against `docs/version.json`.
  - Application ID and artifact naming unified under `yayaji` (`site.foxzzz.yayaji`); the backup format was renamed accordingly.
  - Added a dictionary-key coverage test and fixed the Traditional Chinese welcome dialog falling back to Simplified.
- **0.11.0**
  - Configurable reminders: intervals or fixed daily times, weekday filters, on/off and de-duplication.
  - Growth references extended to 0–60 months, LMS percentiles, P15 / P85 inner lines and corrected age for preterm babies.
  - Visit records: clinic, diagnosis, doctor’s advice, follow-up date and attachments, with follow-up hints on the health page.
  - Database upgraded to v7 with backward-compatible backups.
- **0.10.0**: full-library search, pumping records and localization completion.

---

## License

[MIT](LICENSE) © 2026 babydu
