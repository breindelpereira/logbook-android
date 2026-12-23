# Logbook for Android

A fast, flexible Material 3 Android app to log **any** structured or freeform data. Built with Flutter 3.50 and zero third-party runtime plugins.

## Download & Install
1. Open the [Releases](../../releases/latest) page on your Android device.
2. Download `app-release.apk` (Android 7.0+ / API 24–36).
3. Tap the downloaded APK and allow installing from your browser/Files app if prompted.

*(Note: This release is signed with the Android debug keystore for direct sideloading.)*

## Features
- **3-Tab Material 3 UI**: **Log** (date-grouped timeline + inline quick capture), **Table** (sortable spreadsheet adapting to each logger), and **Insights** (stats, streaks, trend chart, and 12-week heatmap).
- **Smart Quick Capture**: Type `Morning check sleep=7.5 water=500ml mood=4 #daily` to parse schema fields, ad-hoc key/value pairs, and tags in one line.
- **Custom Loggers & Freeform Data**: Create/edit schemas with `Text`, `Number` (with units), `Rating (1–5)`, `Yes / No`, `Dropdown`, `URL`, and `Long text` fields—plus arbitrary one-off key/value pairs on any entry.
- **Private On-Device Storage & Portability**: Stored locally via atomic file writes in app-private storage (`MainActivity.kt`). Supports JSON/CSV export and import via Android Storage Access Framework, Share Sheet, and clipboard.
- **Light / Dark / System Theme**: Switchable from **Data & Settings**.

## Development
```bash
flutter analyze
flutter test
flutter build apk --release
```
