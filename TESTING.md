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
| Widget and screen tests | Forms, calendar, failed writes, notification calls, profile edits, shop balance and restores, focus permission denial, background transitions and failed saves, AI plan acceptance and insight retries |
| Repository integration | Supabase SDK request shapes, session handling, account scoping, wall time versus UTC, cross-device theme sync, focus durations and batch inserts |
| Edge Function handlers | Authentication, inputs, cache invalidation, weekly disruption totals and rates, provider errors, retry, response validation and aggregate-only prompts |
| PostgreSQL 17 | Account isolation, credit permissions, profile upserts, triggers, reward thresholds, atomic purchases, bounded restores and repeat calls |
| Android emulator | Sign in, restore the account theme, create and complete a task from Calendar, verify Profile and reset the theme on sign-out |

Flutter coverage is in `coverage/lcov.info`. It measures lines in libraries loaded by the host tests. It excludes native code, the device test, SQL and Edge Functions.

## Disposable database

The backend job starts PostgreSQL 17. [database.sql](lock_in_lil_bro/supabase/tests/database.sql) provides minimal Auth roles and synthetic users, imports the public schema snapshot, applies the V2 migrations and rolls back the test transaction. It refuses databases with a different name or an existing Auth schema. Run only against a fresh local container. From the Flutter directory with Docker running, use two terminals.

```sh
docker run --rm --name lil-bro-pg -e POSTGRES_DB=lil_bro_test -e POSTGRES_PASSWORD=disposable-ci postgres:17
```

```sh
docker cp supabase lil-bro-pg:/tmp/supabase
docker exec lil-bro-pg psql -X -U postgres -d lil_bro_test -f /tmp/supabase/tests/database.sql
docker stop lil-bro-pg
```

This checks the repository snapshot and migrations included by the test script. Changes made directly in Supabase are outside CI until captured in source control. Never run the historical SQL editor archive as a migration.

## Before a production release

Use a dedicated staging account and synthetic tasks. Verify email verification and session restore, avatar upload and removal, remote AI model availability, and failed network requests. On hardware check notification delivery and cancellation across a restart, permission denial, focus start, interruption, stop and restoration of the previous Do Not Disturb setting. Verify balances and purchased cosmetics after switching devices. Run iOS tests on a Mac before claiming iOS support.

## Cosmetic and focus rollout

Apply [the V2 migration](lock_in_lil_bro/supabase/migrations/20261219093000_cosmetics_and_disruptions.sql) and deploy the authenticated `generate-bro-insight` function before releasing the updated app. Existing builds use the original focus completion RPC. Use the updated app on all devices before buying more colors.

The old app recorded earnings and the remaining balance but kept purchased colors on each device. On first sync the server interprets an exact gap of 500, 1000, 1500 or 2000 coins as previous purchases. This assumes the only spending was on 500-coin colors. The original device can supply the color names. If unavailable, the shop offers one free restore per unmatched purchase. A restore never falls back to a paid action. Test with a synthetic account before and after clearing device preferences.

During active focus, leaving the foreground counts once until the next resume. A brief inactive state alone does not count. A screen lock can background the app. The count is saved when the session finishes. Try two trips away, end focus, then check History and open Insights to check the updated weekly total. Force-closing the app before completion can discard unsaved session data. Earlier sessions have no recorded background events to reconstruct.

## Credit permissions rollout

The [credit migration](lock_in_lil_bro/supabase/migrations/20261219180000_restrict_credit_writes.sql) requires the server-backed cosmetic shop. Release the updated app and coordinate upgrades before enforcing the new grants. Older builds debit the profile directly and will fail to buy colors after this change. They can still create tasks and start focus sessions with explicit zero values.

The migration changes permissions and policies only. The permissions migration leaves existing balances, purchase records and reward formulas intact. [The database tests](lock_in_lil_bro/supabase/tests/credit_permissions.sql) cover the profile creation and upsert requests, restricted balance and ledger writes, and ownership checks. The test setup reproduces hosted role grants before applying the migration.

For release verification, use a staging account. Sign up, edit the username and avatar, then sign in again. Complete a task and a qualifying focus session and verify each payout appears once. Purchase a color, reload the shop, and confirm the debit persists across sign-in. Check that both manual tasks and Big Bro subtasks start unpaid.

## Reward calculations

Apply [the reward migration](lock_in_lil_bro/supabase/migrations/20261220070300_server_rewards.sql) after the credit permissions migration. Both focus endpoints use the same calculation. New rewards follow these rules without rewriting existing balances or sessions.

- Completing a task by its current deadline earns one Bro Coin, up to 10 task coins per account in a rolling 24 hours. Payments exactly 24 hours old expire. Earlier task payments in the window count toward the limit, including those made under the previous formula. Spending coins and deleting tasks do not restore eligibility. Late or capped tasks still complete.
- A focus session earns one coin per full minute once it reaches 30 eligible minutes. The server limits the duration to the time since it created the session. The app stops its stopwatch before saving so retry delays do not extend the session. For overlapping devices, only time since the last positive focus payout is eligible. Focus payments are independent of the task cap.
- The [reward tests](lock_in_lil_bro/supabase/tests/rewards.sql) use synthetic timestamps within a transaction. They check exact deadlines, expiry, account isolation, delayed saves, inflated durations, partial minutes and overlapping sessions. The offline QA app simulates elapsed time. Run the database suite for server enforcement.
