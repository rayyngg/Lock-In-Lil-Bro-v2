# Orbital SQL archive

Snapshot taken on 19 December 2026. These files describe the original Orbital database. V2 uses a separate Supabase project. Running historical commands can delete or change live data.

## Current database

1. [Public schema](01_public.sql) contains the nine application tables, six functions, triggers, indexes, grants and 33 row security policies.
2. [Storage and Realtime](02_storage_realtime.sql) records the avatar bucket, four object policies and the events and tasks subscriptions.

These reference files assume a fresh Supabase project with managed Auth, Storage and Realtime. They are outside the migrations directory. The original project had no recorded migration history. Private rows and file contents are stored separately.

## Saved SQL Editor queries

These 42 files preserve the saved queries visible to the linked account, sorted by creation time. Some overlap, modify rows or drop objects. They are historical references and should never be run as a batch.

- [01-2026-06-16-User-Profiles-and-Tasks-with-RLS-Access-Control-779977f1.sql](editor/01-2026-06-16-User-Profiles-and-Tasks-with-RLS-Access-Control-779977f1.sql)
- [02-2026-06-16-grant-7a3f015f.sql](editor/02-2026-06-16-grant-7a3f015f.sql)
- [03-2026-06-17-alter-public-task-5f26323c.sql](editor/03-2026-06-17-alter-public-task-5f26323c.sql)
- [04-2026-06-19-focus-sess-9ab3631a.sql](editor/04-2026-06-19-focus-sess-9ab3631a.sql)
- [05-2026-06-19-Untitled-query-9414e451.sql](editor/05-2026-06-19-Untitled-query-9414e451.sql)
- [06-2026-06-19-Untitled-query-9b8b2bce.sql](editor/06-2026-06-19-Untitled-query-9b8b2bce.sql)
- [07-2026-06-23-Untitled-query-ee7bbc59.sql](editor/07-2026-06-23-Untitled-query-ee7bbc59.sql)
- [08-2026-06-23-Untitled-query-27652e52.sql](editor/08-2026-06-23-Untitled-query-27652e52.sql)
- [09-2026-06-23-Untitled-query-cbd6aaff.sql](editor/09-2026-06-23-Untitled-query-cbd6aaff.sql)
- [10-2026-06-23-Untitled-query-a6451750.sql](editor/10-2026-06-23-Untitled-query-a6451750.sql)
- [11-2026-06-25-Untitled-query-2c6ef6cb.sql](editor/11-2026-06-25-Untitled-query-2c6ef6cb.sql)
- [12-2026-06-27-Untitled-query-05a4ee4c.sql](editor/12-2026-06-27-Untitled-query-05a4ee4c.sql)
- [13-2026-07-08-Untitled-query-fc9186f8.sql](editor/13-2026-07-08-Untitled-query-fc9186f8.sql)
- [14-2026-07-09-Untitled-query-3f591022.sql](editor/14-2026-07-09-Untitled-query-3f591022.sql)
- [15-2026-07-09-Untitled-query-d525a723.sql](editor/15-2026-07-09-Untitled-query-d525a723.sql)
- [16-2026-07-09-Untitled-query-aa447bde.sql](editor/16-2026-07-09-Untitled-query-aa447bde.sql)
- [17-2026-07-16-Untitled-query-d13cfbd3.sql](editor/17-2026-07-16-Untitled-query-d13cfbd3.sql)
- [18-2026-07-16-Untitled-query-8ba69cb6.sql](editor/18-2026-07-16-Untitled-query-8ba69cb6.sql)
- [19-2026-07-16-Untitled-query-7961042a.sql](editor/19-2026-07-16-Untitled-query-7961042a.sql)
- [20-2026-07-17-Untitled-query-346f7f4d.sql](editor/20-2026-07-17-Untitled-query-346f7f4d.sql)
- [21-2026-07-17-Untitled-query-95535578.sql](editor/21-2026-07-17-Untitled-query-95535578.sql)
- [22-2026-07-17-Untitled-query-2e5a57f2.sql](editor/22-2026-07-17-Untitled-query-2e5a57f2.sql)
- [23-2026-07-17-Untitled-query-7d160b31.sql](editor/23-2026-07-17-Untitled-query-7d160b31.sql)
- [24-2026-07-17-Untitled-query-c276d534.sql](editor/24-2026-07-17-Untitled-query-c276d534.sql)
- [25-2026-07-17-Untitled-query-e46d965b.sql](editor/25-2026-07-17-Untitled-query-e46d965b.sql)
- [26-2026-07-19-Untitled-query-c28fc2df.sql](editor/26-2026-07-19-Untitled-query-c28fc2df.sql)
- [27-2026-07-19-Untitled-query-6ad6bcb0.sql](editor/27-2026-07-19-Untitled-query-6ad6bcb0.sql)
- [28-2026-07-20-Untitled-query-9637ec35.sql](editor/28-2026-07-20-Untitled-query-9637ec35.sql)
- [29-2026-07-20-Untitled-query-8b36aa54.sql](editor/29-2026-07-20-Untitled-query-8b36aa54.sql)
- [30-2026-07-23-Untitled-query-fa0f720e.sql](editor/30-2026-07-23-Untitled-query-fa0f720e.sql)
- [31-2026-07-23-Untitled-query-8eb0e7bd.sql](editor/31-2026-07-23-Untitled-query-8eb0e7bd.sql)
- [32-2026-07-23-Untitled-query-0382706c.sql](editor/32-2026-07-23-Untitled-query-0382706c.sql)
- [33-2026-07-23-Untitled-query-4c225e5a.sql](editor/33-2026-07-23-Untitled-query-4c225e5a.sql)
- [34-2026-07-23-Untitled-query-5900c263.sql](editor/34-2026-07-23-Untitled-query-5900c263.sql)
- [35-2026-07-23-Untitled-query-52e1e5df.sql](editor/35-2026-07-23-Untitled-query-52e1e5df.sql)
- [36-2026-07-23-Untitled-query-05d38757.sql](editor/36-2026-07-23-Untitled-query-05d38757.sql)
- [37-2026-07-23-Untitled-query-08d144ee.sql](editor/37-2026-07-23-Untitled-query-08d144ee.sql)
- [38-2026-07-23-Untitled-query-80c807b3.sql](editor/38-2026-07-23-Untitled-query-80c807b3.sql)
- [39-2026-07-23-Untitled-query-faf540cf.sql](editor/39-2026-07-23-Untitled-query-faf540cf.sql)
- [40-2026-07-23-Untitled-query-5e454e46.sql](editor/40-2026-07-23-Untitled-query-5e454e46.sql)
- [41-2026-07-23-Untitled-query-88b00c91.sql](editor/41-2026-07-23-Untitled-query-88b00c91.sql)
- [42-2026-07-23-Untitled-query-aa68e9f8.sql](editor/42-2026-07-23-Untitled-query-aa68e9f8.sql)
