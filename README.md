# Lock-In-Lil-Bro-v2
A scheduling and task planning productivity app that is a continuation from my Orbital 26 project

## SoCLaaS setup for V2

Big Bro plans and Bro Insights run on Supabase Edge Functions. Both require a signed-in account.

1. Create a personal API key from the [NUS SoCLaaS portal](https://soclaas.comp.nus.edu.sg/) while on the NUS network.
2. In the V2 Supabase dashboard, open **Edge Functions > Secrets**. Save the raw key as `SOCLAAS_API_KEY`. Keep it out of Flutter, GitHub, and the mobile app's .env file.
3. Sign into V2 and generate a plan. In Bro Insights, use **Refresh Insight** to bypass the cache.

The functions select the default chat model if listed, otherwise the first chat-capable model available to the key. To pin a model, set the optional Supabase secret `SOCLAAS_MODEL` to a chat model ID from [the model catalogue](https://soclaas.comp.nus.edu.sg/guides/api.html).

Planning sends the submitted task, dates and any revision context to SoCLaaS. Insights send aggregate task and focus metrics. The original deployed-snapshot directory is historical.

Run the offline handler tests with Node.js 26 from the Flutter folder.

```sh
cd lock_in_lil_bro
node --test supabase/tests/soclaas.test.mjs
```
