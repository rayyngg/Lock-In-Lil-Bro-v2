# Lock in Lil Bro V2

Plan tasks around events, break large projects into smaller steps with Big Bro and track focus sessions. The Flutter app builds on [the original Orbital project](README.orbital.md) and uses Supabase for accounts, schedules and rewards.

## Start here

| I want to... | Read |
| --- | --- |
| Set up my account, plan a week or earn Bro Coins | [Android, iPhone and iPad user guide](docs/USER_GUIDE.md) |
| Try an iPhone or iPad from Windows or a Mac | [iOS Simulator setup](TESTING.md#try-the-ios-simulator-build) |
| Try the app with sample data | [Run the offline demo](docs/DOCUMENTATION_GUIDE.md#run-the-offline-demo) |
| Work on the Flutter app | [Flutter quick start](lock_in_lil_bro/README.md) |
| Understand the codebase, V2 migrations and remaining release checks | [Project context](PROJECT_CONTEXT.md) |
| Pick up work in a new Codex chat | [Working agreements](AGENTS.md) and [project context](PROJECT_CONTEXT.md) |
| Check a change or run the test suites | [Testing guide](TESTING.md) |
| Update the guides or document a new feature | [Documentation guide](docs/DOCUMENTATION_GUIDE.md) |

## Project layout

The Flutter client and active backend live in [lock_in_lil_bro/](lock_in_lil_bro/). The [repository map](PROJECT_CONTEXT.md#repository-map) identifies the active source files and historical exports.

[Product checks](.github/workflows/product.yml) runs on pushes, pull requests to `main` and manual dispatch. Successful pushes produce offline demos for Android and the iOS Simulator. Live V2 changes and mobile releases require separate steps.

## SoCLaaS setup for V2

Big Bro plans and Bro Insights run on Supabase Edge Functions. Both require a signed-in account.

1. Create a personal API key from the [NUS SoCLaaS portal](https://soclaas.comp.nus.edu.sg/) while on the NUS network.
2. In the V2 Supabase dashboard, open **Edge Functions > Secrets**. Save the raw key as `SOCLAAS_API_KEY`. Keep it out of Flutter, GitHub, and the mobile app's `.env` file.
3. Sign into V2 and generate a plan. In Bro Insights, use **Refresh Insight** to bypass the cache.

The functions select the default chat model if listed, otherwise the first chat-capable model available to the key. To pin a model, set the optional Supabase secret `SOCLAAS_MODEL` to a chat model ID from [the model catalogue](https://soclaas.comp.nus.edu.sg/guides/api.html).

Planning sends the submitted task, dates and any revision context to SoCLaaS. Insights send aggregate task and focus metrics. The original deployed-snapshot directory is historical.

Run the offline handler tests with Node.js 26 starting at the repository root.

```sh
cd lock_in_lil_bro
node --test supabase/tests/soclaas.test.mjs
```
