# Lock in Lil Bro V2 user guide

Plan a deadline, keep appointments on your calendar and track uninterrupted work. Android, iPhone and iPad share the same account, tabs and reward rules.

[Get started](#get-started) · [Tasks and events](#tasks-and-events) · [Big Bro](#plan-a-project-with-big-bro) · [Focus](#run-a-focus-session) · [Bro Coins](#earn-and-spend-bro-coins) · [Insights](#review-your-week) · [Help](#troubleshooting)

## Get started

Already have an account? Enter your **Email** and **Password** and tap **Log in**.

1. To create an account, tap **No account? Create one now**. Enter an email, a username of at least three characters and a password of at least six characters. Tap **Create account**.
2. If you receive a confirmation email, follow its link. Return to the app and log in if asked.

Allow notifications on each device where you want reminders. On Android, allow exact alarms too.

> [!NOTE]
> If you see **OFFLINE QA**, you are using a demo with a sample account. Use fictional details. Restarting the demo resets your changes. Use the regular app for your own schedule.

| Where to go | What you can do |
| --- | --- |
| **Profile** | Add, sort and manage tasks and events |
| **Calendar** | See deadlines and appointments together by day |
| **Focus** | Time a session and review interruptions |
| **Big Bro** | Turn a project description into smaller tasks |
| **Insights** | Review recent activity and suggestions for next week |
| **Settings** (gear icon) | Change your account details, open the shop or log out |

Switching tabs keeps your place and your unfinished Big Bro draft while the app stays open. Logging out or restarting the app clears that draft. Tasks and events load separately. If one list fails to load, reconnect and tap **Retry loading tasks** or **Retry loading events**. You can still use the other list.

## Tasks and events

Use a **task** for something you need to finish, such as submitting a lab report. Use an **event** for something happening at a particular time, such as a lab meeting.

### Add a task

1. Open **Profile → Tasks** and tap **+** beside **Add Task**.
2. Enter a **Task name**, then set **Due date** and **Due time**. Check both values before saving.
3. Choose **Importance** and enter a positive whole number for **Estimated time (hours)**. For a two-hour report, enter `2`.
4. Tap **Save task**. Check that the task appears in **Profile** and on its due date in **Calendar**.

Use **Due date** to see approaching deadlines first. **Recommended** weighs importance, urgency and estimated work. Switch back to **Default** to leave the recommended order. Sorting does not change earnings.

### Add an event and check the day

1. Open **Profile → Events** and tap **+** beside **Add Event**.
2. Enter an **Event name**, choose **Date** and **Time**, then tap **Save event**.
3. Open **Calendar**. Use the month arrows to reach the correct month, then tap the day. Check **Selected date** for both events and tasks.

Task deadlines represent an instant displayed in your local time zone. Events keep their scheduled clock time. If you travel, check the displayed times before relying on reminders.

### Edit, complete or delete

> [!WARNING]
> Deletion takes effect without another prompt. There is no undo for deleting an item or completing a task. To keep a task when the completion dialog appears, tap **Cancel**.

| Action | Steps | Result |
| --- | --- | --- |
| Edit | Tap the pencil beside a task or event, change the details and tap **Save**. | The updated item appears in both views. |
| Complete | Tap the task or its checkbox, then tap **Complete**. | The task leaves the active list. Eligible tasks earn a coin. |
| Delete | Tap the trash icon. In **Profile**, you can also swipe the row left. | The item is removed without earning a reward. |

**Check the units when editing.** A new task asks for whole hours. The edit dialog uses **Estimated minutes**. Enter `120` for two hours or `45` for a shorter task.

### Task reminders

The app schedules reminders **5 days, 3 days, 1 day, 12 hours and 1 hour** before the deadline. Only future reminders are scheduled. A task added two hours before its deadline has just the one-hour reminder left. Completing or deleting the task cancels its pending reminders.

An iPhone or iPad can hold [64 pending alerts](https://pub.dev/packages/flutter_local_notifications/versions/22.0.1#ios-pending-notifications-limit) for this app. If you have more, the app keeps the nearest ones first. Reopen the app regularly to queue later alerts. After changing tasks on another device, reload your schedule on this one by reopening the app from a full restart. Logging out clears this app’s reminders on that device.

## Plan a project with Big Bro

1. Open **Big Bro**. Fill in **Big task name** and **Description / goals / milestones**. Include the outcome and constraints, such as “Draft a report, review the figures and leave Friday for proofreading.”
2. Choose **Importance** and tap **Choose date** for the final due date. Tap **Ask Big Bro**.
3. Read the suggested tasks and dates. To adjust the proposal, type a request in **Want a different plan?** and tap **Change plan**.
4. Tap **Use this plan** to add the proposed tasks, then check **Profile → Tasks**. To discard the proposal before saving, tap **Clear**.

Big Bro sends the submitted task, dates and revision details to NUS SoCLaaS for processing. Keep sensitive or identifying information out of the request. Check generated dates and workloads before accepting.

## Run a focus session

1. Open **Focus** and tap **Lock In**. You can start while **History** loads. The timer keeps running when you switch tabs.
2. On Android, grant Do Not Disturb access if prompted, return to **Focus** and tap **Lock In** again. Follow any screen pinning prompt. On iPhone and iPad, the timer starts directly and quiets this app’s task alerts while it is on screen.
3. When you finish, tap **Locked In** to stop. Check **History** for the saved session and any coins earned.
4. If saving fails, keep the app open, reconnect and tap **Retry save**. The timer and disruption count stay fixed at your original stop time.

A disruption is recorded when the app goes into the background during a session. Returning to the app allows another disruption to count. A brief system dialog alone does not count. Locking your screen may send the app into the background.

### Silence other apps or stay in one app on iPhone and iPad

Tap **Do Not Disturb & Guided Access** on the Focus screen for help. Both controls are optional. Stopping the timer leaves your system settings unchanged.

- To quiet other apps, open Control Center and turn on [Do Not Disturb](https://support.apple.com/en-us/105112). On newer devices this is under **Focus**. Turn it off there when finished.
- To stay in this app, enable **Settings → Accessibility → Guided Access**. Return here and triple-click the side, top or Home button. Follow the prompts and leave touch enabled so you can stop the timer. Follow [Apple’s steps to end Guided Access](https://support.apple.com/en-us/111795) when finished. End it before making emergency calls.

## Earn and spend Bro Coins

| Activity | Reward |
| --- | --- |
| Complete a task by its current deadline | 1 coin, up to 10 task coins in any rolling 24 hours |
| Finish a focus session with at least 30 eligible minutes | 1 coin per full eligible minute, including the first 30 |
| Finish late, delete a task, add an event or focus for less than 30 eligible minutes | 0 coins |

**Example** — A 35-minute eligible session earns 35 coins. Submitting your report and marking it complete on time adds one more if you are below the task limit. The lab meeting earns no coins.

The task limit moves with time. If you earned ten task coins today, the first slot opens as the oldest of those payments reaches 24 hours. Midnight and spending coins do not reset the limit. Focus rewards are separate. The server verifies elapsed time and excludes time already covered by a previous focus payout.

### Change your theme

1. Open **Settings**. Find your balance beside **Bro Coins** and tap **Shop**.
2. **Locked-in Green** is free. **Power Red**, **Deep Focus Blue**, **Royal Purple** and **Victory Yellow** each cost 500 coins.
3. Tap **500 coins** only when ready to buy. That tap purchases and applies the color. Switch between owned colors with **Equip**. The current color shows **Equipped**.

**Upgrading from an older version?** Sign in on the original device first if possible. Older versions saved color choices locally. If the app recognizes a payment but cannot identify the color, use **Restore** on the color you want. Each restore uses one previous purchase without charging another 500 coins.

## Review your week

Open **Insights** to see your activity and suggestions. When you return after changing tasks or finishing a Focus session, your previous report stays visible while the app checks for updates. Pull down or tap **Refresh Insight** to request a fresh one. If the first load fails, tap **Try again**.

The weekly figures cover the last seven days. The report draws from up to 300 completed tasks and 300 recent focus sessions. Broader task totals can include older completions. Earlier sessions without disruption tracking cannot show missed interruptions. Insights sends aggregate task and focus statistics to the AI provider.

## Manage your account

- Under **Settings**, tap **Username**, edit the name and tap **Save**.
- Open **Profile picture** to **Choose from gallery** or **Remove current photo**.
- Tap **Log out** and confirm **Log out**. Sign in with the same account to return to your schedule and purchased colors.

## Troubleshooting

| Problem | What to try |
| --- | --- |
| A completed or deleted item is still visible | Check your connection. If the app reported a failed save, retry the action on the existing item. |
| No task reminder arrived | Check notification access, system Focus settings and the remaining reminder times. On Android, check exact alarm access. On iPhone or iPad, reopen the app to refill the queue. |
| Focus did not start | Check your connection. On Android, check Do Not Disturb access and tap **Lock In** again after returning from settings. |
| A reward looks low | Check your completion time, the previous 24 hours of task earnings and whether the focus session overlapped a paid session. |
| A shop change could not be confirmed | Tap **Reload** and check the balance and owned colors before attempting another purchase. |
| A generated plan did not appear | Check **Profile → Tasks** before saving again. Generating a proposal alone does not add tasks. |

For a recurring issue, record the screen, approximate time, app version and the steps that led to it. Remove personal details from screenshots and never share a password.

[Back to top](#lock-in-lil-bro-v2-user-guide) · [Project home](../README.md)
