# Liv's feedback: check status, 20 December 2026

Phone: Xiaomi, Android 16, using a test copy of the app against a local test server (not the live server).
"Passed" means seen working on that phone. Per the tracker rule, nothing is "Closed" until Liv retests.

## Her chat messages

| Point | Status |
|---|---|
| 2FA not forced, only in settings | Passed |
| "Open Mail app" opens the mail app | Passed (opened Gmail) |
| Straight in after verifying, no second login | Passed |
| Plan shows Core, not Core + Trainer | Passed |
| Light mode | Passed after a fix |
| "Member since" date | Passed |
| Back buttons and bottom icons | Passed on screens opened |
| Phone's back button closing the app | Passed |
| Breed / age placeholders, no dog type or sport without packs | Passed |
| Trainer / Client Dogs hidden without the pack | Passed |
| "Why is this here after creating my account?" | Unclear which screenshot; see "Needs a decision" |

## Profile

| Rows | Status |
|---|---|
| PRO-001, 003, 004, 006 | Passed |
| PRO-002 renewal date | Partial: no invented date, but no real renewal date is available |
| PRO-005 sync time | Partial: only seen against the test server |

## Training

| Rows | Status |
|---|---|
| TRN-001, 003, 004, 004a, 004b, 005a, 005b, 006 | Passed |
| TRN-007-024 (except those listed below) | Passed |
| TRN-025 draft "Saved" time | Passed after a fix |
| TRN-026-032, 034-036, 038-041 | Passed |
| TRN-002 real weather | Passed (21 December) |
| TRN-005 camera | Passed (21 December): captured photo and video kept |
| TRN-006a live notes and results | Passed (21 December): notes editable while the session timer kept running, saved correctly |
| TRN-033 filters | Passed (21 December): searching by dog name shows only that dog's sessions, and a non-existent name shows the empty state |
| TRN-037 share | Share sheet opens with a text summary; there is no web link |

## Skills and exercises

| Rows | Status |
|---|---|
| SKL-001-014, 016-019, 021, 023, 024 | Passed |
| SKL-015 record from skill/exercise | Passed (21 December): recording from a skill preselects that skill and the real dog, no demo content |
| SKL-020 new skill keeps its text | Passed (21 December): description still shown after an app restart |
| SKL-022 empty filter messages | Passed (21 December): both Focus Areas and Recent show their empty message with Clear Filters |

## Training analytics

| Rows | Status |
|---|---|
| ANA-001-020 | Passed with one or two sessions of data |

## S&C

| Rows | Status |
|---|---|
| SC-001, 003-012, 014, 015, 017-024, 026 | Passed (activity picker needed a fix) |
| SC-002 icons | Passed (21 December): Archived Activities menu icon lines up with its text |
| SC-013 media preview | Passed (21 December): a recorded video shows a play-icon thumbnail, opens and plays, and links back to its session |
| SC-016 shared graph design | NEEDS HER APPROVAL |
| SC-025 unit conversion (her "improvement, not defect") | NOT CHECKED |

## Also found and fixed

- Profile showed 0 sessions and 0 streak whatever had been recorded, and offered a fake "record" button.
- Sign Out on the Profile page and in App Settings left the account signed in.
- Ticked items in pop-up lists could be lost before pressing Done, so activities could not be added to an
  S&C session. The same fix was applied to nine other pop-ups (only the activity list was retried on the phone).
- A draft card showed the time since the session date, not since it was saved.
- In light mode the Home logo, "Today" heading and empty box stayed in dark colours.

## Still open

- Subscription prices are written into the app.
- Recovery codes (10 to 6) depend on the server deploy, not confirmed.

## Part 3 (added 20 December 2026)

The code changes below passed the 309 automated tests of that date. Part 3 was then checked on an Android 16 phone (Xiaomi, 20-21 December 2026) with a test build against a local mock server, not the live one.

Problems found on the phone, fixed and retested there:

- Sport item form: Sport marked required. Add Goal from a sport opens with the Sport category.
- Sport skills: All / Recent / Focus Areas filters, sorting, Add to Focus Areas, layers icon on the empty screen.
- Sport sessions: time field labels, visible save errors, empty history with a draft, photos open, rating shown in the PDF.
- Competitions: reminders were cancelled by any save after their due time; attachments could not be opened; save errors were off screen.
- Calendar: cancelled entries left in Upcoming; sport name shown twice.
- Billing: empty-state wording, and no Reset Filters unless a filter is set.
- Home: sport icon. Training session: weather text wrapping, status bar overlap, readable photo names, custom skills kept to their dog.
- Keyboard reopening after a date picker or after returning from a search result.

Checked on the phone on 21 December, all passing: real weather for the location, video capture, saving and playback, sharing a session as text, scroll position on Back, history date filters and sport chips, Sport Progress (This Year, This Month, Lifetime).

Found on 21 December and fixed: Quick Log > Strength & Conditioning opened an old record screen that saved nothing; other Home, dog profile and Timeline record buttons pointed at it too; Home > View Analytics opened an old statistics screen. Quick Log and View Analytics were retested on the phone. The dog profile and Timeline buttons use the same route but were not tapped.

Fixed on 21 December and checked on the phone with two test accounts, including an app restart: each account's records are now kept apart on the device. Signing out and in as someone else shows only that account's records and unsynced changes, and nothing is deleted. Automated tests cover this (314 pass). Records already on a phone where nobody is signed in go to the first account that signs in. Theme, text size, region and app lock stay shared by the device.

Fixed on 21 December and checked on the phone: "Display Preferences" on the Profile page now does something real. Each of its three options is remembered, picks which tab the app opens on next time (Home, Training or My Dogs), and sets the calendar's default view (Month, Week or Agenda) to match. Confirmed by closing and reopening the test app after each choice.

Fixed on 21 December and checked on the phone: the Trainer Pack's own "Record Session" (on the Trainer Dashboard, on a client's profile, and on a client's dog) now opens a real form and saves. A test client and a session were created end to end: the session appeared immediately in that client's Session Records list, grouped by month, with the right category, duration, notes and a "Homework Assigned" tag. This uses a new, trainer-side session list that is not shared with the client's own training log, and like the rest of the Trainer Pack's client list, it is not kept after the app restarts.

Found while fixing the above, not something Liv flagged, and now fixed and checked on the phone: the app had two separate, disconnected places to manage trainer clients. More > Clients used to open an older client list with no Record Session button at all. It now opens the same client list as the Trainer Dashboard (Profile > My Clients > Open Trainer Dashboard, or Profile > Trainer Pack), so there is one client list and one working Record Session everywhere. The old screen is still in the code but nothing in the app opens it any more.

Checked on the phone on 21 December, also passing: Sport Progress "Last 6 Months" (narrows the chart and keeps the right session count and duration for the period).

Checked on the phone on 21 December, also passing:
- My Sports: search and sort (by name and by most recently trained) both work; opening and returning from a sport does not lose your place.
- Sport session: timer start/stop, manual duration, draft save and resume with the sport, date, time and duration all kept, edit, delete with a clear confirmation, branded PDF export, and the native Android share sheet.
- S&C activity: archive and restore, with the session history and count kept.
- Competitions: the three-dot menu (Edit, Archive, Delete), archive and restore, and a clear delete warning naming what is removed and what is kept. A past-dated entry is flagged "Needs review" and offered Completed / Withdrawn / Cancelled instead of silently staying Upcoming.
- Storage & Sync shows a plausible, correctly ageing "Synced X min ago" time rather than an invented one, although this is still only against the test server, not the live one.

Not verified: real purchases and renewals, store prices, iPhone, the live server. Custom skills created before the fix can still appear for other dogs. Sport focus areas stay on the device.

Checked on the phone on 21 December, after you granted the test app notification permission: reminder delivery with the app closed works. Several competitions were saved with a reminder a few minutes out, the app was sent to the Home screen (not force-stopped), and the notification arrived each time, usually within a couple of minutes of the set time, which is normal for Android's battery-saving delivery. The notification's small icon was fixed along the way: it first showed as a solid blank shape, then as an incomplete or too-small version of the mountain logo; it now shows the full mountain-and-lightning-bolt mark, sized to match Android's own notification icons.

The "What changed" column below is the original summary; its "Delivery not tested" note on reminders is superseded: an At Event Time reminder was delivered, and the 1 Hour Before and 1 Day Before alarms were scheduled at the right times.

| Rows | What changed |
|---|---|
| MEM-001 | Fixed earlier |
| MEM-002, 003 | New GBP prices and combinations, "save about 16.6%", 14-day trial. Store products and real charges not tested |
| MEM-004 | Billing screen no longer shows made-up payments. Real auto-renew controls not tested |
| UI-005-008 | Trophy / medal icons, three-dot menus, archive and delete styling, British English, singular / plural |
| SPT-009-011 | Sport tab order, My Sports count, menus. Scroll position on back checked |
| SKL-012-015 | Skills and exercises rebuilt: links, photos, notes, goals, search |
| SES-016-023 | Record session order, preselection, reps and results, drafts, picker, details, history. Timer, draft resume, edit/delete, PDF export and native sharing checked by hand on 21 December |
| ANA-024-026 | Four summary cards, twelve months, full names, recorded values. Sport filters, including Last 6 Months, checked by hand |
| CMP-027-031 | Names, optional time, details layout, past events leave Upcoming. Menu, archive, restore and delete wording checked by hand on 21 December |
| REM-032-034 | Phone notifications for competitions. Delivery not tested: needs notification permission, which only you can grant; iPhone not tested |
| CAL-035-038 | Status badges, complete / delete from calendar |
| ARC-039-041 | Archive and delete wording. Competition and S&C activity archive/restore checked by hand on 21 December |

Limits: the trophy and medal are standard icons, not approved drawings. An exercise links to one skill. Skill and exercise photos stay on the device.
"One week before" and multiple reminders are not built, because the sheet says to confirm first.

