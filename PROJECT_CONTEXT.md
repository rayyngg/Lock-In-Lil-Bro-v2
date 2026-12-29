# Lock in Lil Bro V2 · Project context

[Working agreements](AGENTS.md) · [User guide](docs/USER_GUIDE.md) · [Documentation guide](docs/DOCUMENTATION_GUIDE.md) · [Testing](TESTING.md) · [Repository](README.md)

This is the technical handoff for future chats. It records the last verified product baseline and the decisions that affect future changes. Check the current branch and deployment history before relying on it for a new release.

## Last verified baseline

| Area | Recorded state |
| --- | --- |
| Product | Flutter scheduler, task planner and focus tracker. Android was the original emulator target. The `ios` branch adds iPhone and iPad checks. |
| Git | Eight commits from `refine` reached `main` at [b52c7bc](https://github.com/rayyngg/Lock-In-Lil-Bro-v2/commit/b52c7bc). That integration was a fast-forward. **All future merges require an explicit merge commit.** |
| Backend | All three migrations listed below were applied to **Lock in Lil Bro V2**. Deployed grants, the payment trigger and five function bodies matched the isolated test database. |
| Evidence | [Main workflow](https://github.com/rayyngg/Lock-In-Lil-Bro-v2/actions/runs/51364651912) passed. Local verification included 50 Flutter tests, 13 Edge Function tests, SQL and concurrency checks. Flutter line coverage was 79.7% for the loaded libraries. |
| Delivery | [Product checks](.github/workflows/product.yml) builds offline Android and iOS Simulator packages on push. Signing, device validation and publishing a production release are separate steps. |

These are historical results. For current status, fetch `origin`, check the latest workflow for the exact commit, and compare the linked V2 migration list with the repository. A clean Git tree says nothing about remote database drift.

## Repository map

All application paths in this section start in [lock_in_lil_bro/](lock_in_lil_bro/).

| Start here | Responsibility |
| --- | --- |
| [lib/main.dart](lock_in_lil_bro/lib/main.dart) and [AuthGate](lock_in_lil_bro/lib/views/auth_gate.dart) | Supabase initialization, session state, account theme, tabs and shared task/event updates |
| [lib/views/](lock_in_lil_bro/lib/views/) and [lib/widget/](lock_in_lil_bro/lib/widget/) | Profile, Calendar, Focus, Big Bro, Insights, Settings, shop and shared form controls |
| [lib/models/](lock_in_lil_bro/lib/models/) and [lib/services/](lock_in_lil_bro/lib/services/) | Serialization, repositories, rewards, avatars, device tagging, local notifications and AI calls |
| [Android activity](lock_in_lil_bro/android/app/src/main/kotlin/com/example/lock_in_lil_bro/MainActivity.kt) | Do Not Disturb and screen pinning via the Flutter method channel |
| [iOS app delegate](lock_in_lil_bro/ios/Runner/AppDelegate.swift) and [entitlements](lock_in_lil_bro/ios/Runner/Runner.entitlements) | Flutter scene registration, foreground task alerts, Guided Access status and Keychain configuration |
| [supabase/functions/](lock_in_lil_bro/supabase/functions/) | Active Edge Functions and shared HTTP, provider and validation code |
| [supabase/migrations/](lock_in_lil_bro/supabase/migrations/) and [supabase/tests/](lock_in_lil_bro/supabase/tests/) | V2 database changes, authorization checks, transaction tests and offline Edge Function tests |
| [test/](lock_in_lil_bro/test/), [integration_test/](lock_in_lil_bro/integration_test/) and [tool/qa.dart](lock_in_lil_bro/tool/qa.dart) | Flutter host tests, Android, iPhone and iPad journeys and offline demo entry point |

The [Orbital README](README.orbital.md), [SQL archive](lock_in_lil_bro/supabase/sql/README.md) and [deployed snapshots](lock_in_lil_bro/supabase/deployed-snapshot/) are historical. The SQL suite uses a baseline schema plus the migrations. The migrations alone assume pre-existing tables. The local config's project name does not prove which hosted project is linked.

## Decisions to preserve

### Accounts and schedules

- Supabase Auth identifies the account. Profile data, avatar references and device registrations live in `profiles`, Storage and `user_devices`. Sign-out clears the active theme. Cached preferences are scoped by account.
- [Home](lock_in_lil_bro/lib/main.dart) loads tasks and events independently. The account-keyed home keeps visited tabs in memory. Focus history and Insights load on first use. A new account gets fresh tab state. Concurrent profile syncs for the same user share only the in-flight request.
- Profile and Calendar share schedule actions. Task deadlines are serialized as UTC instants and displayed locally. Events use local wall time for both creation and editing. Changing either conversion can move saved appointments.
- Replace schedule lists on writes. The views use list identity to invalidate cached sort orders and calendar day groups. Edits and accepted plans use the rows returned by Supabase. These caches last for the current home session and do not establish balances or ownership.
- A failed completion or deletion must leave the item available for retry. Task reminder IDs depend on the task ID and original offset index. Reordering offsets can break cancellation.
- [Reminder scheduling](lock_in_lil_bro/lib/services/task_reminder_service.dart) serializes updates and clears alerts on account changes. On iOS the nearest 64 future task alerts occupy the app’s pending notification slots. The queue refills after schedule changes, startup and resume. Later alerts require reopening the app if the queue fills. The offline entry point leaves scheduling disabled.
- [Recommended sorting](lock_in_lil_bro/lib/models/task_order.dart) weights importance at 40%, deadline proximity at 30% and estimated work at 30%. Scores are computed once per task and the order expires on a local date change. Sorting has no effect on rewards.

### Coins and inventory

- `complete_task_and_award` gives one coin for completion by the current deadline. At most ten task coins count in a rolling 24 hours, independent of focus. Earlier payments count until they expire. Spending or deleting a task does not reset the cap.
- `complete_focus_session_with_disruptions` validates duration against server creation time. The older `complete_focus_session_and_award` delegates to it. Each full eligible minute pays one coin after reaching 30 minutes. Only time since the last positive focus payment can earn again.
- The database locks the account row before deciding payouts. Completion, the balance and the reward record commit together. A retry returns zero newly awarded coins. The app freezes the timer and disruption count on the first stop attempt.
- `calendar_cosmetic_inventory` owns the current 500-coin shop flow. Green is free. The four paid colors are red, blue, royal purple and yellow. The legacy shop sends a new balance without a color ID. Its narrow update grant depends on `guard_legacy_shop_payment`. **Never remove the guard while the grant remains.**
- A valid legacy debit reserves one restore. Color IDs saved on the original device identify purchases on upgrade. A missing device leaves unassigned restores. Two old devices can independently buy the same color, so unmatched payments remain redeemable for other colors. See [rollout checks](TESTING.md#credit-permissions-and-older-v2-builds).

### Focus and AI

- One trip to the background counts once until resume. A brief inactive state alone does not count. The count is saved with the completed session. Prior unrecorded disruptions cannot be reconstructed.
- Android checks notification policy access before starting. On iOS and iPadOS, the same session and reward code runs without Android permissions. The native channel quiets this app’s foreground task alerts and reads Guided Access status. System Do Not Disturb and Guided Access are user-controlled on personal devices.
- `generate-big-bro-plan` submits task details and revision context to NUS SoCLaaS. Users review a proposal before the app inserts accepted subtasks in a batch. `generate-bro-insight` sends aggregate metrics to the provider and stores the result in `bro_productivity_insights`.
- Both functions validate the signed-in user in the handler. Preserve these checks when editing [function configuration](lock_in_lil_bro/supabase/config.toml) or authentication. Keep provider credentials server-side. The [root README](README.md#soclaas-setup-for-v2) explains provisioning.
- Insight caching uses `user_activity_state`. The handler fetches up to 300 completed tasks and 300 recent sessions. It distinguishes the last seven days from totals over the returned task sample. Test changes against both cached and refreshed results.
- After a task change or saved Focus session, the app rechecks Insights when visible and keeps the previous report on screen during the request. The service still decides whether a new report is needed. Manual refresh requests a new report.

## V2 migration history

| Applied migration | What it introduced |
| --- | --- |
| [20261219093000](lock_in_lil_bro/supabase/migrations/20261219093000_cosmetics_and_disruptions.sql) | Per-account cosmetics, paid restores and disruption-aware focus completion |
| [20261219180000](lock_in_lil_bro/supabase/migrations/20261219180000_restrict_credit_writes.sql) | Restricted profile, task, focus and ledger permissions with a guarded legacy payment path |
| [20261220070300](lock_in_lil_bro/supabase/migrations/20261220070300_server_rewards.sql) | Rolling task cap, verified focus time, overlap handling and compatibility with the original focus endpoint |

Read migrations in order. Later definitions supersede earlier ones. For the next change, add a migration and include it in the [disposable SQL suite](lock_in_lil_bro/supabase/tests/database.sql).

## Open verification work

- Check notification delivery across a restart, Do Not Disturb recovery and screen pinning on physical Android devices.
- Verify real email confirmation, avatar storage and the live AI provider with a designated test account before a mobile release. The emulator journey uses an in-memory backend.
- Check the exact commit’s macOS build, iPhone and iPad jobs and follow [hardware checks](TESTING.md#before-a-production-release) before distribution. The iOS target starts at 13.0. CI builds without distribution signing and tests selected Simulator runtimes. The example bundle ID still needs replacing for distribution.
- Keep mobile distribution separate from GitHub branch updates and database deployments. Record the app build and distribution channel when a release actually ships.
