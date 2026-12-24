# Lock in Lil Bro V2 Flutter app

This directory contains the shared Flutter client, Android and iOS integrations and the active [Supabase backend](supabase/). Start with the [project overview](../README.md) or the [user guide](../docs/USER_GUIDE.md).

## Run the mobile demo

Follow [local setup](../docs/DOCUMENTATION_GUIDE.md#run-the-offline-demo) to prepare Flutter 3.44.0 and a local `.env` with placeholder values. Start an Android emulator or open Simulator on a Mac. Run these commands from this directory.

```sh
flutter pub get --enforce-lockfile
flutter devices
flutter run --target tool/qa.dart
```

Look for **OFFLINE QA**. The demo uses synthetic data and resets on restart. Flutter bundles the `.env` asset. Keep secrets out of it and never commit local configuration.

See [iOS testing](../TESTING.md#try-the-ios-simulator-build) for the downloadable Simulator demo, a browser option on Windows and physical device signing.

## Work on the app

- [Connected app setup](../docs/DOCUMENTATION_GUIDE.md#work-with-the-connected-app) covers normal sign-in and V2 configuration.
- [Project context](../PROJECT_CONTEXT.md#repository-map) maps the client, backend and tests.
- [Testing](../TESTING.md) covers local checks, the disposable database and release verification.
- [Working agreements](../AGENTS.md) cover Git history, approvals and V2 safeguards.
