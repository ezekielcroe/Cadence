# Cadence: small studies of your own day

Cadence is an iOS journal built around **studies**. You ask a question about your day, log each time the thing happens, and read what was found after one to three weeks.

> When do I snack at work?
> Can I cook four evenings a week?
> How long do I spend on email?

A full-day journal, which labels all of your time, is included as an optional extra.

## Features

### Studies
* **One question to start.** Everything else has a default you can change.
* **One tap or a timer.** Log that something happened, or how long it lasted.
* **A daily check.** "Any you missed?" at the end of the day, or the next morning for studies about nights.
* **A result.** A finding in words, a chart with one row per day, and how sure it is. From there you can try a change and compare the two.

### Prompts
Each study can ask you to log, or log by itself where the trigger is enough to go by.

| Group | Triggers |
|---|---|
| Time | At a set time, at random times, every so often |
| What you log | After an entry, if nothing's logged |
| Places | At a place, anywhere you stop |
| Your phone | After using it, or chosen apps, for a while |
| Health | After a workout, when you wake up, after enough steps |
| Calendar | Before events start or after they end |
| Shortcuts | Opening an app, alarms, NFC tags, the car and more |

Prompts appear in the Dynamic Island, on the Lock Screen or as a notification.

### Full-day journal
* Tap an activity to label the time since your last entry, or hold it to run a timer.
* Notes with #tags, a morning intention and an evening reflection.
* Activity sets that switch on a schedule.
* Insights, a PDF timesheet and CSV export.

## Privacy

Everything you log is stored on your device. There is no account, server, analytics or third-party code. See the [privacy policy](Privacy_policy.md).

## Building it

**Requirements:** Xcode 27 or later. The app runs on iOS 17.6 or later.

1. Clone the repository and open `Cadence.xcodeproj`.
2. Set your own signing team and bundle identifiers.
3. Press Run.

The Health, App Groups, Time Sensitive Notifications and Family Controls capabilities have to be available to your team. Apple has to approve Family Controls before an app that uses it can be distributed.

**Tests:**

```bash
xcodebuild test -project Cadence.xcodeproj -scheme Cadence -destination 'platform=iOS Simulator,name=iPhone 17' -parallel-testing-enabled NO
```

Places, visits, phone use and the timing of Health updates can only be tried on an iPhone.

## Project structure

```text
Cadence/
├── App/           Entry point, database schema and tabs
├── Models/        SwiftData models and small stores
├── Services/      Results, prompt planning, reports and export
├── Managers/      Timers, notifications, places, Health, calendar, backups
├── Shortcuts/     Actions for Shortcuts and Siri
└── Views/         Today, Studies, Journal, Reports, Sets, Settings

PromptRules/       What sets a prompt off, shared with the extensions
PromptIsland/      The Live Activity's data and colours
CadenceWidgets/    The Dynamic Island and Lock Screen prompt
CadenceUseMonitor/ Runs when phone use reaches a set time
CadenceTests/      Tests
```

The app is written in SwiftUI and SwiftData and has no package dependencies.

## License & Usage

© 2026. All Rights Reserved.

This source code is provided for portfolio/evaluation purposes only. Redistribution, modification, or commercial use of this codebase is strictly prohibited without a valid license.
