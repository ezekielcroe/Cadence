# Deslopify report: Cadence

First pass: 24 December 2026, branch `deslopify/2026-12-24`.
Second pass: 26 December 2026, branch `studies/first-slice`, before the iPhone Duo changes were committed.

## Summary

Cadence is an iOS journal, built with SwiftUI and SwiftData, that times the activities you declare. The code is in better shape than most projects that need this treatment: the day's totals come from one place, the project had 88 passing tests, and there are no third-party packages or stored secrets.

The problems were mostly promises the interface made and the code didn't keep. I fixed 18 bugs. Two were Critical because they could lose data:

- **Backups left out pauses, timer goals and schedules.** Any backup you made before this branch has that gap, so make a new one after updating.
- **"Archive & Delete Old Records" offered to delete before the archive was saved.** The share sheet was replaced by the delete question after a second.

**Two effects of old bugs may still be in your data.** Entries added over other entries were both kept, so some past days may total too high. Any entry saved with an end time still ahead of now will block logging until that time passes.

**Scope:** the whole app. I had no answers to intake questions, so I assumed that you are the main user, that your phone holds data you want to keep, and that logging, editing, Insights and backup must not break. I made no database changes and no redesign.

**Not checked:** haptics and notification delivery on a phone, VoiceOver, dark mode, and restoring a backup through the screen itself.

### Second pass

This pass covered the iPhone Duo changes and the code around them. I looked for duplicated code, unused code and names that were hard to follow, then fixed the bugs that turned up. None of them could lose data.

The most useful find was in the new Duo code. On the small screen, and on every ordinary iPhone, stepping back inside a page could close it and leave you on the wrong one. `ListAndPage` is rebuilt so that the system does this work, and it no longer keeps any state of its own.

**Not checked:** a physical iPhone Duo, an ordinary iPhone with the final version, the fallback layout used before iOS 27.1, and merging entries with Select in the Ledger. The one-column layout an iPhone uses was checked on the folded Duo and on an iPad held upright.

## How to run and verify

Open `Cadence.xcodeproj` in Xcode and press Run, or run every test (about 16 seconds once built):

```bash
xcodebuild test -project Cadence.xcodeproj -scheme Cadence -destination 'platform=iOS Simulator,name=iPhone 17' -parallel-testing-enabled NO
```

Last run, 26 December 2026: 260 passed, 0 failed.

## Changes made

Each bug fix has its own commit, listed in the next table. These commits tidy the code without changing what the app does:

| Commit | Change |
|---|---|
| `dc143dc` | Added tests that record how day totals, editing, backup and Insights behaved, before touching them |
| `da5f1e4` | Removed views, functions and properties that nothing used |
| `77d80ec` | Replaced leftover build notes in comments with descriptions of the code |
| `8a57f77` | Moved the haptics code into its own file |
| `4d79093` | Failed saves now go to the system log; 30 places used to ignore them |

App code is about 300 lines shorter overall.

### Second pass

The tidying doesn't change what the app does.

| Commit | Change | What it covers |
|---|---|---|
| `0701495` | iPhone Duo and iPad layout | [ListAndPage.swift](Cadence/Views/Shared/ListAndPage.swift) puts a list beside its page, and [Spread.swift](Cadence/Views/Shared/Spread.swift) puts cards on two pages. Today, Studies, Journal, Insights and Settings use them |
| `7c972d9` | Tidying | One copy each of the activity form, the day switches, the activity's emoji or dot, "Show All", the banner's close button and the reminder code. Notes are now fetched in one place. Unused code and parameters are gone. About 190 fewer lines |
| `41589f0` | Small fixes | The second table below |

## Bugs found

"Seen" means I watched it happen in the simulator. "Test" means a test reproduced it. "Code" means I read it in the source.

| Severity | What happened | Where | Basis | Status |
|---|---|---|---|---|
| Critical | Backups left out pauses, timer goals and schedules | [BackupData.swift](Cadence/Managers/BackupData.swift) | Test | Fixed `ce90a3b` |
| Critical | Old records could be deleted before their archive was saved. Closing the share sheet, or only copying the file, now deletes nothing | [DataManagementView.swift](Cadence/Views/Settings/DataManagementView.swift) | Seen | Fixed `413a209`, `27e87bd` |
| High | "This will delete: Cooking" deleted nothing, and the day's total rose. The app now asks first, then deletes what it named | [ConflictDetector.swift](Cadence/Services/ConflictDetector.swift) | Seen, test | Fixed `6f258d3` |
| High | The + button proposed a time ending in the future, after which tapping an activity did nothing | [AddBlockSheet.swift](Cadence/Views/Journal/AddBlockSheet.swift) | Seen | Fixed `fb40813` |
| High | Choosing a future "From" date in the timesheet export closed the app | [TimesheetExportView.swift](Cadence/Views/Reports/TimesheetExportView.swift) | Seen | Fixed `ed8abf8` |
| High | After changing the timesheet's dates or name, "Share PDF" still sent the old one | [TimesheetExportView.swift](Cadence/Views/Reports/TimesheetExportView.swift) | Code | Fixed `ed8abf8` |
| High | A new schedule forgot the activity set you chose, so it never switched anything | [SchedulesView.swift](Cadence/Views/Sets/SchedulesView.swift) | Code | Fixed `a0051c6` |
| Medium | Deleting old records also deleted a timer left running since before the cutoff | [BackupData.swift](Cadence/Managers/BackupData.swift) | Test | Fixed `03a0abf` |
| Medium | Insights showed one week's hours beside another week's notes | [ReportGenerator.swift](Cadence/Services/ReportGenerator.swift) | Seen | Fixed `33c9423` |
| Medium | Renaming an activity split its history in Insights and hid older entries from the Journal filter | [ActivityNames.swift](Cadence/Services/ActivityNames.swift) | Test | Fixed `0dd3c70` |
| Medium | The inactivity reminder was never set for people who log by tapping | [TimeTrackingManager.swift](Cadence/Managers/TimeTrackingManager.swift) | Code | Fixed `7a16527` |
| Medium | A Friday 22:00–06:00 schedule stopped at midnight and ran early on Friday instead | [Models.swift](Cadence/Models/Models.swift) | Code | Fixed `204d7a6` |
| Medium | A failed export, backup or restore said nothing | [DataManagementView.swift](Cadence/Views/Settings/DataManagementView.swift) | Code | Fixed `9189df2` |
| Medium | Exporting remarks as well replaced the first share sheet with a second | [DataManagementView.swift](Cadence/Views/Settings/DataManagementView.swift) | Code | Fixed `d00cd8c` |
| Low | Haptics were off on new installs while Settings showed them on | [HapticManager.swift](Cadence/Managers/HapticManager.swift) | Code | Fixed `60c246c` |
| Low | Choosing "None" as an entry's activity did nothing | [RecordEditSheet.swift](Cadence/Views/Journal/RecordEditSheet.swift) | Code | Fixed `182728e` |
| Low | Settings showed version 1.5.0. It now shows the project's own number, currently 2 | [SettingsView.swift](Cadence/Views/Settings/SettingsView.swift) | Seen | Fixed `d5cab91` |
| Low | Insights read "Compared to vs. 2 Weeks Ago", twice | [ReportsView.swift](Cadence/Views/Reports/ReportsView.swift) | Seen | Fixed `e14bd2d` |
| Medium | Partly overlapping entries add their shared time twice | [ConflictDetector.swift](Cadence/Services/ConflictDetector.swift) | Test | Needs decision, question 1 |
| Medium | Timers with a goal stop by themselves and lose the goal | [TimeTrackingManager.swift](Cadence/Managers/TimeTrackingManager.swift) | Code | Needs decision, question 2 |

### Second pass

| Severity | What happened | Where | Basis | Status |
|---|---|---|---|---|
| High | Stepping back inside a page closed it and showed the Guide or a blank page. This was in the new Duo code and never reached a commit | [ListAndPage.swift](Cadence/Views/Shared/ListAndPage.swift) | Seen | Fixed |
| Medium | Search results could show an entry without its activity's name | [SearchListView.swift](Cadence/Views/Journal/SearchListView.swift) | Code | Fixed |
| Low | A daily reminder set between midnight and 1 AM came at the usual hour instead | [JournalNotificationManager.swift](Cadence/Managers/JournalNotificationManager.swift) | Test | Fixed |
| Low | An entry with no length was refused with two messages for one mistake | [ConflictDetector.swift](Cadence/Services/ConflictDetector.swift) | Test | Fixed |
| Low | A long row of tags showed every tag and "+2" as well | [TagChipRow.swift](Cadence/Views/Shared/TagChipRow.swift) | Code | Fixed |
| Low | A schedule read "1 days" | [SchedulesView.swift](Cadence/Views/Sets/SchedulesView.swift) | Seen | Fixed |
| Low | On iPad, a tab with a list and a page opens a little too low the first time. Leaving the tab and returning corrects it | [ListAndPage.swift](Cadence/Views/Shared/ListAndPage.swift) | Seen | Not fixed: iPadOS does the same in a 20-line test app. See question 10 |
| Low | On iPad, a page that's open while you turn to landscape loses its right margin until you open another | [ListAndPage.swift](Cadence/Views/Shared/ListAndPage.swift) | Seen | Not fixed: iPadOS does the same in the test app |
| Low | Unfolding the Duo just after launch can leave a white strip until you change tab | System | Seen | Not fixed: it happened before these changes too |

### Checks after the first pass

After fixing, I rechecked these in the simulator: adding over an entry, logging straight afterwards, archive and delete (closing the sheet, and saving to Files), a new schedule, Insights' "Last Week", and the timesheet dates. The rest are covered by tests or by reading the code.

## Questions for you

1. **What should happen when entries partly overlap?** Today the app warns you, saves both, and adds the shared minutes to each. I suggest trimming the older entry to make room, and saying so in the warning.
2. **Should a timer stop at its goal?** It does now, and the goal is erased, although Settings says "nothing is auto-stopped". I suggest letting it run on and keeping the goal, so you can see planned against taken time.
3. **After a rename, which name should old entries show?** Insights and the Journal filter now use the new name. Journal entries, the CSV and the PDF still show the old one. I suggest the new name everywhere.
4. **Should restoring a backup merge or replace?** It merges. On a new phone I expect duplicate Work and Personal sets, because each install creates its own; I haven't tried it. I suggest offering both choices.
5. **Can I remove the saved daily summaries?** The app writes one on every change and never reads it. Removing them needs a database migration, so I left them.
6. **Should long notes wrap in the timesheet PDF?** Each note, intention and reflection is cut to one line. I suggest wrapping.
7. **What should a new schedule start with?** Start and end both default to the current time, and a schedule like that never applies. I suggest 9:00–17:00, and refusing equal times.
8. **Do you use the "Switches" column in the CSV?** It is always 0. I suggest removing it.

9. **What should happen when you turn on the morning or evening reminder with notifications refused?** The switch goes back to off without a word. The main notifications switch explains itself in the same case. I suggest the same message here.
10. **Should iPad show the button that hides the list?** I hid it to keep the Duo's title bar clear. Hiding it is what makes a tab open too low on iPad, so showing it there would remove most of that gap.

## Tests added

The second pass added `DailyReminderTests`, which covers when reminders are due, and a test for entries with no length. The project now has 260 tests.

The first pass took the project from 88 tests to 133. New files:

| File | Covers |
|---|---|
| `DayLedgerTests` | Day totals, gaps, pauses, entries crossing midnight |
| `EntryEditingTests` | Overlaps, replaced entries, future end times |
| `BackupTests` | Backup and restore, older backup files, deleting old records |
| `ReportGeneratorTests` | Insights totals, periods, renamed activities |
| `ScheduleTests` | When a schedule applies, including overnight |
| `HapticManagerTests`, `TimesheetExportTests` | The haptics default, and timesheet dates |

## Remaining cleanup

| Item | Why it was left | Effort |
|---|---|---|
| Tell the user when a save fails | Failures are now logged but still not shown; needs a design choice | Small |
| Split `TimeTrackingManager` (853 lines), `ReportsView` (692) and `JournalView` (684) | Worth a branch of its own, so the Duo changes stay easy to review | Medium |
| Compiler warnings about main-thread code, in `DayLedger` and `TagIndex` | Harmless now; an error in Swift 6 | Small |
| One shared view for a note and its tags, in entry pages and Insights | The two differ slightly, so merging them would change how one looks | Small |
| One share sheet instead of two | Used by the exports, which this pass left alone | Small |
| CSV exports pile up in the app's Files folder | Deleting them could surprise you | Small |
| Add a `.gitignore`; stop tracking `xcuserdata` and `FullProjectSource.txt` | Your files. `FullProjectSource.txt` is also out of date after these changes | Small |

I left your changes to `FullProjectSource.txt`, along with `mergecode.py`, `App Store/` and `UX Review/`, out of the commits.

## UX/UI recommendations

The full review, with screenshots, is in [UX Review.md](UX%20Review/UX%20Review.md). Whether the concept itself works is in [Does the concept work.md](UX%20Review/Does%20the%20concept%20work.md), which includes a two-week test I'd run before the larger items here.

| Order | Recommendation | Effort | Status |
|---|---|---|---|
| 1 | Pin the clock and a bar of the day at the top of Today, with smaller tiles | Medium | Open |
| 2 | Ask "What were you doing since 10:02 PM?" above the grid, so a tap's meaning is clear | Small | Open |
| 3 | Adjust the time or split from the card shown after logging | Medium | Open |
| 4 | Open Insights on "This Week", with a 24-hour bar for each day | Medium | Open |
| 5 | Keep planned time beside time taken | Medium | Depends on question 2 |
| 6 | Log from a widget, Control Centre or Shortcuts | Large | Open |
| 7 | Small wording batch: "Month (MTD)", and one name each for entry/block and note/remark | Small | Open |
