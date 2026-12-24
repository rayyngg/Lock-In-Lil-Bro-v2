# Documentation guide for contributors

Use this guide to run a local demo, find the code behind a feature and keep the repository documentation current. Start at the repository root unless a step specifies another folder.

[Choose a document](#choose-a-document) · [Local setup](#run-the-offline-demo) · [Trace a feature](#trace-a-feature) · [Writing conventions](#writing-conventions) · [Review and release](#review-and-release)

## Choose a document

| Reader or question | Primary document | Update it when |
| --- | --- | --- |
| Someone opening the repository | [README](../README.md) | Entry points, setup or provider provisioning change |
| A person using the app | [User guide](USER_GUIDE.md) | Controls, steps, permissions, rewards or error recovery change |
| A contributor setting up Flutter | [Flutter README](../lock_in_lil_bro/README.md) | App paths or quick-start commands change |
| A maintainer or new chat | [Project context](../PROJECT_CONTEXT.md) | Architecture, compatibility decisions, verified deployments or open risks change |
| An agent editing the repository | [AGENTS.md](../AGENTS.md) | The owner changes the working agreements |
| Someone verifying a build | [Testing guide](../TESTING.md) | Checks, dependencies, test scope or release gates change |
| A contributor maintaining the guides | This document | Navigation, authoring or review practices change |

Keep the full explanation in its primary document. Link to that section from other pages. If a heading changes, search for the old anchor and repair incoming links in the same commit.

## Run the offline demo

Use the demo to check wording and navigation without a hosted account. Download the Android APK or the [iOS Simulator demo](../TESTING.md#try-the-ios-simulator-build) from **Actions → Product checks → a successful push → Artifacts**. The artifacts are retained for seven days. Check the run's branch and commit first.

### Build from a fresh checkout

1. Use Flutter 3.44.0. For Android, use JDK 17 and an Android SDK with a running emulator. For iOS, use a Mac with Xcode and a running Simulator. See [local iOS checks](../TESTING.md#build-and-test-on-a-mac). Check the [Flutter setup action](../.github/actions/flutter/action.yml) and [workflow](../.github/workflows/product.yml) when updating versions.
2. From the repository root, run the following commands.

   ```sh
   cd lock_in_lil_bro
   flutter doctor
   flutter devices
   ```

3. In a clean demo checkout, create `.env` in this Flutter folder with the two entries below. If a local file already exists, preserve it. Use a separate clean checkout to prepare a shareable demo. Flutter bundles this asset even in an offline build.

   ```dotenv
   SUPABASE_URL=https://fixture.invalid
   SUPABASE_ANON_KEY=test-key
   ```

4. Stay in the Flutter folder and start the [offline entry point](../lock_in_lil_bro/tool/qa.dart). Select the Android emulator or Apple Simulator if prompted.

   ```sh
   flutter pub get --enforce-lockfile
   flutter run --target tool/qa.dart
   ```

5. Verify the **OFFLINE QA** banner and the sample account. Create a fictional task, find it in **Calendar** and mark it complete. Check that it disappears from **Profile**. A full restart resets the demo.

The Android build assigns the demo the [separate package ID](../lock_in_lil_bro/android/app/build.gradle.kts) `com.example.lock_in_lil_bro.qa`. The downloadable iOS demo uses `com.example.lockInLilBro.qa`. Local Flutter runs on Apple devices use the normal app ID, so choose a dedicated test device. Email confirmation, device permissions, provider availability, real uploads and persistent rewards need separate checks.

### Work with the connected app

The normal entry point is [lib/main.dart](../lock_in_lil_bro/lib/main.dart). For an authorized connected test, use the V2 URL and client-safe anonymous key under the same two variable names in a private local `.env`. Run `flutter run` from the Flutter folder. Use a dedicated test account and synthetic data. Actions in this mode can change hosted records.

Keep server secrets in Supabase. Follow [SoCLaaS setup](../README.md#soclaas-setup-for-v2) for the AI provider. A Flutter build, database migration, function deployment and mobile release have separate verification steps.

## Trace a feature

Start with the [repository map](../PROJECT_CONTEXT.md#repository-map). Read the current implementation and its tests before changing an instruction.

| Question | Look here | Check before publishing |
| --- | --- | --- |
| What does tapping a task do? | [Shared schedule actions](../lock_in_lil_bro/lib/views/schedule_view.dart), [Profile](../lock_in_lil_bro/lib/views/profile_view.dart), [Calendar](../lock_in_lil_bro/lib/views/calendar_view.dart) | Both screens, confirmation, cancellation and failed writes |
| When is a reminder sent? | [Reminder schedule](../lock_in_lil_bro/lib/services/reminder_schedule.dart) | Future offsets and cancellation after editing, completion or deletion |
| Does a minute or task earn coins? | [Migrations in timestamp order](../lock_in_lil_bro/supabase/migrations/) and [reward cases](../lock_in_lil_bro/supabase/tests/rewards.sql) | Boundary times, retries, overlapping sessions and caps |
| What happens to older purchases? | [Shop](../lock_in_lil_bro/lib/views/calendar_shop_view.dart) and [legacy shop tests](../lock_in_lil_bro/supabase/tests/legacy_shop.sql) | Restore availability, balance and switching devices |
| What leaves the device? | [Active Edge Functions](../lock_in_lil_bro/supabase/functions/) and [handler tests](../lock_in_lil_bro/supabase/tests/soclaas.test.mjs) | Request fields, provider input, cache behavior and failure paths |

### Example change to a reward rule

1. Find the last migration defining the affected database function. Identify existing app versions that call it.
2. Record the eligibility boundary and one repeat request in the SQL tests. Include any new migration in the [disposable database suite](../lock_in_lil_bro/supabase/tests/database.sql). Use [local PostgreSQL](../TESTING.md#disposable-database) for fixtures.
3. In the user guide, give the rule in plain language and show one calculation. Check the example against the tested boundary.
4. In project context, record the database function, compatibility implications and whether the migration is pending or verified on V2. Update the testing guide if the procedure changed.

## Writing conventions

- Use one descriptive level-one heading. Use level-two headings for tasks and level-three headings for variants. Add a short contents line to long pages.
- Match **visible labels** exactly. Use **Profile → Tasks** for navigation, numbered steps for actions and a final observable result. Put the warning about an irreversible action before the step.
- Keep developer identifiers such as `complete_task_and_award` in code formatting. Specify the working directory and use fenced code blocks with a language tag for commands.
- Use relative links with the exact filename case for repository content. Link to a specific commit or run for historical evidence. A branch link changes as the branch advances.
- Use fictional examples. Exclude credentials, device identifiers and personal data from screenshots, logs and snippets. Give screenshots descriptive alternative text and keep the steps readable without images.
- Mark limitations where they matter. Distinguish behavior observed in the emulator from physical-device checks and confirmed live deployment.

### Reusable procedure

```markdown
### Change a task deadline

1. Open **Profile → Tasks** and tap the pencil beside the task.
2. Set **Due date** and **Due time**, then tap **Save**.
3. Open **Calendar** and select the new date. Check the task and time.

If saving fails, check your connection and reopen the task to verify its current deadline before retrying.
```

## Review and release

### Before committing

- [ ] Preview the Markdown. Check heading levels, tables, fenced commands and warnings on a narrow screen.
- [ ] Follow the entry points from both READMEs. Check local paths, filename case and section anchors on the working branch.
- [ ] Walk through changed steps with synthetic data where possible. Compare labels and results with the relevant views and tests. Flag steps that still need a device or connected account.
- [ ] Run the [checks appropriate to the change](../TESTING.md#local-checks). Review unstaged and staged content from the repository root.

```sh
git status -sb
git diff --check
git diff --cached --check
git diff --cached
```

### After pushing

Follow the [working agreements](../AGENTS.md#verify-and-deliver). Match the pushed commit to its **Product checks** run. The workflow checks the app and backend. Review Markdown links and rendered pages separately. A merge into `main` requires the owner's approval and an explicit merge commit.

For a backend change, verify the linked project is **Lock in Lil Bro V2** before inspecting pending changes. From the Flutter folder, run `supabase projects list` first. Stop if the linked project is absent or incorrect. For a confirmed V2 link, use `supabase migration list --linked` and `supabase db push --linked --dry-run` to review the pending set. Live changes require separate approval.

Record the commit, run link, checks passed, unverified cases and actual deployment state in the handoff. A passing run produces a QA build on push. It leaves the hosted database, Edge Functions and public mobile distribution unchanged.

[Back to top](#documentation-guide-for-contributors) · [Project home](../README.md)
