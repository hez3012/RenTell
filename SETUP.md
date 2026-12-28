# RenTell — Clone and Run Guide

Two ways to check RenTell:

1. **Fastest:** download the APK from [GitHub Releases](https://github.com/hez3012/RenTell/releases) and install it on an Android phone. *(No APK is published yet — the app is still in planning/early development.)*
2. **From source:** follow the steps below.

## 1. Prerequisites

| Tool | Version used by this project |
|---|---|
| Flutter SDK | 3.47.9 stable (includes Dart 3.13.7) |
| Java JDK | Eclipse Temurin 17 |
| Android SDK Command-line Tools | `platforms;android-36`, `build-tools;36.0.0`, `platform-tools` |
| Git | any recent version |
| Node.js + npm | needed only for Supabase CLI commands (Edge Functions, migrations) |
| Deno | 2.x — needed only when working on Supabase Edge Functions |
| Android device / emulator | USB debugging enabled (or use `-d chrome` for a quick preview) |

> Android Studio and Docker are **not** required. `flutter doctor` may show a Visual Studio warning — that is expected for a mobile-only project.

## 2. Clone the repository

```powershell
git clone https://github.com/hez3012/RenTell.git
cd RenTell
```

## 3. Install packages

```powershell
flutter pub get
```

Optional — only if you will run Supabase CLI commands:

```powershell
npm install
```

Package versions are locked by `pubspec.lock` and `package-lock.json`; generated caches (`build/`, `.dart_tool/`, `node_modules/`) are not stored in Git and are restored by these commands.

## 4. Run the app

```powershell
flutter devices
flutter run -d <device-id>
```

For a quick look without a phone:

```powershell
flutter run -d chrome
```

## 5. Verify

```powershell
flutter analyze
```

## 6. Configuration notes

- **App ID:** `com.rentell.app` (Android `applicationId`/namespace and iOS bundle identifier).
- **Supabase:** the hosted project is configured separately by the project team. No credentials, database passwords, or secret keys are stored in this repository. `.env.example` and `supabase/.env.example` show the safe template only; they are not wired into the starter app yet.
- **Google sign-in (planned):** will use the **Supabase OAuth browser flow** so it can work on devices without Google Play Services (e.g. the Huawei Nova 7i test phone).
- **Notifications (planned):** in-app + email (Gmail SMTP) baseline; banner/push notifications even while the app is closed are planned and will be finalized in the notification architecture phase.
- **Reference docs:** see `docs/reference/` (concept paper and installation guide). Newer approved technical decisions supersede older details in the paper.

## Troubleshooting

| Problem | Fix |
|---|---|
| `flutter` is not recognized | Add `<flutter-sdk>\bin` to PATH (this machine uses `C:\src\flutter\bin`) |
| `adb devices` shows `unauthorized` | Unlock the phone and accept the "Allow USB debugging" prompt |
| Android license errors | `flutter doctor --android-licenses` |
| Supabase CLI commands missing | Run `npm install` in the project root, then use `npx supabase ...` |
| Edge Function editor shows unresolved imports | Run `deno install` inside `supabase/functions/<function-name>` |
