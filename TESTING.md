# Testing Lock in Lil Bro

[Product checks](https://github.com/rayyngg/Lock-In-Lil-Bro-v2/actions/workflows/product.yml) runs on pushes, pull requests to main and manual dispatch. Flutter and backend checks gate the Android build. A successful push produces a seven-day offline QA APK. Download it from the workflow run's Artifacts section. The package uses the .qa suffix so it can coexist with the regular app.

The APK signs into a synthetic account. API responses, preferences and secure storage are in memory. Restarting resets the demo. Use synthetic input only. Background notifications, physical focus restrictions, real photo uploads, email verification and live AI responses require separate device or staging checks. CI has no production credentials and does not deploy database or function changes.

## Local checks

Use Flutter 3.44.0, Node.js 26, JDK 17 and an Android emulator. Run the following commands from the repository root. Flutter requires an asset at `lock_in_lil_bro/.env`. If it is absent, create it using the two placeholder entries in the [Flutter setup action](.github/actions/flutter/action.yml). Keep existing local configuration private.

```sh
cd lock_in_lil_bro
flutter pub get --enforce-lockfile
dart format --output=none --set-exit-if-changed lib test integration_test tool
flutter analyze --no-pub --fatal-infos
flutter test --no-pub --coverage --reporter expanded
node --test supabase/tests/soclaas.test.mjs
flutter build apk --debug --no-pub
flutter test --no-pub integration_test -d emulator-5554 --reporter expanded
```

Use the ID from `flutter devices` for a dedicated test emulator. Flutter can replace the installed debug package. The Android test uses the normal app widgets and Supabase SDK with an in-memory HTTP client. It bypasses live sign-in and startup permission prompts.

## What each suite checks

| Suite | Behavior |
| --- | --- |
| Flutter models and reminder tests | Serialization, reward parsing, date and time labels, notification offsets and stable cancellation IDs |
| Widget and screen tests | Forms, calendar, failed writes, notification calls, profile edits, shop balance, focus permission denial, AI plan acceptance and insight retries |
| Repository integration | Supabase SDK request shapes, session handling, account scoping, wall time versus UTC, focus durations and batch inserts |
| Edge Function handlers | Authentication, inputs, cache invalidation, provider errors, retry, response validation and aggregate-only prompts |
| PostgreSQL 17 | Account isolation, triggers, reward thresholds, repeat calls and ledger consistency |
| Android emulator | Sign in, create a task, complete it from Calendar, verify Profile and sign out |

Flutter coverage is in `coverage/lcov.info`. It measures lines in libraries loaded by the host tests. It excludes native code, the device test, SQL and Edge Functions.

## Disposable database

The backend job starts PostgreSQL 17. [database.sql](lock_in_lil_bro/supabase/tests/database.sql) provides minimal Auth roles and synthetic users, imports the public schema snapshot and rolls back the test transaction. It refuses databases with a different name or an existing Auth schema. Run only against a fresh local container. From the Flutter directory with Docker running, use two terminals.

```sh
docker run --rm --name lil-bro-pg -e POSTGRES_DB=lil_bro_test -e POSTGRES_PASSWORD=disposable-ci postgres:17
```

```sh
docker cp supabase lil-bro-pg:/tmp/supabase
docker exec lil-bro-pg psql -X -U postgres -d lil_bro_test -f /tmp/supabase/tests/database.sql
docker stop lil-bro-pg
```

This checks the repository snapshot. Changes made directly in Supabase are outside CI until captured in source control. Never run the historical SQL editor archive as a migration.

## Before a production release

Use a dedicated staging account and synthetic tasks. Verify email verification and session restore, avatar upload and removal, remote AI model availability, and failed network requests. On hardware check notification delivery and cancellation across a restart, permission denial, focus start, interruption, stop and restoration of the previous Do Not Disturb setting. Verify balances and purchased cosmetics after switching devices. Run iOS tests on a Mac before claiming iOS support.
