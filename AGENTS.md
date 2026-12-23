# Working agreements for Lock in Lil Bro V2

These instructions apply throughout this repository. Start each new task by reading [PROJECT_CONTEXT.md](PROJECT_CONTEXT.md), then check the current code and Git state. A previous chat's release approval applies only to that release.

## Before editing

- Run `git status -sb` and `git branch -vv`. Check for uncommitted work and upstream changes. Preserve the user's edits and stage only files relevant to the task.
- Use the user's named working branch. If a new branch is needed and no name was specified, use a descriptive `codex/` branch from the intended base. Keep development commits off `main`.
- Work in `lock_in_lil_bro/` for Flutter and `lock_in_lil_bro/supabase/` for the active backend. Ignore old copies, exported snapshots and zip archives when choosing where to edit.
- For cleanup, preserve behavior. Reproduce bugs with a focused regression test when practical. Resolve routine issues within scope and flag important findings, user-visible tradeoffs and any unverified assumptions.

## Protect the V2 backend

- Use **Lock in Lil Bro V2** exclusively for this app. Before any linked operation, verify the selected project in `supabase projects list` from the Flutter directory. Stop if it points to the original Orbital project.
- Keep credentials, real user data, signing keys, dumps and local configuration out of commits and logs. Flutter bundles its `.env` asset. Only client-safe values belong there. Keep service-role and SoCLaaS credentials on the server.
- Add a new timestamped migration for a schema change. Preserve applied migrations. Include the new migration in `supabase/tests/database.sql` and test it in a disposable database. Never replay the SQL editor archive or run test fixtures against V2.
- Keep account ownership, reward eligibility, inventory and balance changes enforced by the database. Preserve row-level security, idempotent retries, older client contracts and the guard on legacy shop debits.
- Treat a live deployment and a Git merge as separate decisions. Obtain approval for the relevant deployment before changing live V2. Review the exact pending list and dry run, then verify what actually deployed.

## Verify and deliver

1. Use [TESTING.md](TESTING.md) for commands. Run relevant checks before committing. For documentation, verify links, headings, commands and screen labels. For product changes, exercise the affected happy paths, errors and retries. Avoid redundant tests.
2. Review `git diff --check` and the staged diff. Commit coherent changes and push the working branch to `origin`. Do not force-push or rewrite shared history.
3. Verify **Product checks** on the exact pushed commit. Investigate failures and rerun affected tests after fixes. Report the branch, commit, test results, deployment status and remaining risks.
4. **Ask for permission before merging into `main`.** If the user already approved this particular merge subject to passing checks, honor those conditions. Silence, offline time and a passing build alone do not authorize a merge.
5. **Always create a merge commit.** Use `git merge --no-ff` for every branch merge. Never fast-forward, squash or rebase to integrate a branch. On GitHub use **Create a merge commit**. If the target or source changed, recheck the combined result before publishing.
6. After an approved merge, push the target branch, verify the merge commit has two parents, confirm the tested source is included, and check the target's GitHub Actions run. Keep the working branch unless the user requests deletion.

## Keep the handoff useful

Update [PROJECT_CONTEXT.md](PROJECT_CONTEXT.md) when architecture, rollout state or open risks change. Update the [user guide](docs/USER_GUIDE.md) for visible changes and the [testing guide](TESTING.md) for changed checks. Follow the [documentation guide](docs/DOCUMENTATION_GUIDE.md) for structure and review. Keep durable working rules here and task-specific details in the relevant documentation.
