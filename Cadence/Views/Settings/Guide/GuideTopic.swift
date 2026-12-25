//
//  GuideTopic.swift
//  Cadence
//
//  The words of the guide: one topic per page, each a few short points.
//  Anything said here has to be true of the app, so change it alongside
//  the feature it describes.
//

import SwiftUI

struct GuidePoint {
    let title: LocalizedStringKey
    let text: LocalizedStringKey
}

enum GuideTopic: String, CaseIterable, Identifiable {
    // Studies
    case starting, logging, check, prompts, results
    // The full-day journal
    case dayLog, notes, fixing, sets, insights, blankTime
    // Both
    case data

    var id: String { rawValue }

    static let studies: [GuideTopic] = [.starting, .logging, .check, .prompts, .results]
    static let journal: [GuideTopic] = [.dayLog, .notes, .fixing, .sets, .insights, .blankTime]

    var title: LocalizedStringKey {
        switch self {
        case .starting:  "Starting a study"
        case .logging:   "Logging"
        case .check:     "The daily check"
        case .prompts:   "Prompts"
        case .results:   "Reading a result"
        case .dayLog:    "Logging your day"
        case .notes:     "Notes and reflections"
        case .fixing:    "Fixing entries"
        case .sets:      "Activity sets"
        case .insights:  "Insights and timesheets"
        case .blankTime: "Blank time"
        case .data:      "Backups and privacy"
        }
    }

    var symbol: String {
        switch self {
        case .starting:  "questionmark.bubble"
        case .logging:   "hand.tap"
        case .check:     "checklist"
        case .prompts:   "bell"
        case .results:   "chart.dots.scatter"
        case .dayLog:    "clock"
        case .notes:     "note.text"
        case .fixing:    "pencil"
        case .sets:      "square.grid.2x2"
        case .insights:  "chart.xyaxis.line"
        case .blankTime: "circle.dashed"
        case .data:      "lock"
        }
    }

    var points: [GuidePoint] {
        switch self {
        case .starting:
            [
                GuidePoint(title: "Ask a question",
                           text: "Choose something you’ll notice yourself doing, such as “When do I snack at work?”. Cadence fills in the rest from your question."),
                GuidePoint(title: "Choose one tap or a timer",
                           text: "One tap suits things that happen, such as a snack. A timer suits things that last, such as email. You can choose under **Change the details**."),
                GuidePoint(title: "Decide how long to run it",
                           text: "A study runs for 7, 14 or 21 days, and up to three can run at once. It can also have an aim, such as four evenings a week."),
                GuidePoint(title: "Make a guess",
                           text: "If you write down what you expect, it’s shown beside the result."),
            ]
        case .logging:
            [
                GuidePoint(title: "When it happens",
                           text: "Tap the study’s button on **Today**. A timer starts with one tap and stops with the next, and keeps going while Cadence is closed."),
                GuidePoint(title: "If you tapped by mistake",
                           text: "Tap **Undo**, which stays for a minute. After that, tap the study’s name, then **All entries**, and swipe the entry to delete it."),
                GuidePoint(title: "Without opening Cadence",
                           text: "Use a prompt, ask Siri to “Log in Cadence”, or add **Log in a Study** to a shortcut."),
            ]
        case .check:
            [
                GuidePoint(title: "Any you missed?",
                           text: "Cadence asks once a day, at 9 PM. Studies about nights ask at 8 AM the next morning. The question also waits on **Today** until the next one is due."),
                GuidePoint(title: "Add any you forgot",
                           text: "Rough times are fine. These entries are drawn as hollow dots, so you can tell them from ones you logged as they happened."),
                GuidePoint(title: "Say when there were none",
                           text: "This tells Cadence the day was quiet. A day without an answer reads “Not checked” and is left out of the averages."),
            ]
        case .prompts:
            [
                GuidePoint(title: "Be asked at the right moment",
                           text: "Tap **Add a prompt** when you set up a study, or later on its page. Each study can have five."),
                GuidePoint(title: "Choose what sets it off",
                           text: "It can be a time, something you logged, a place, using your phone, a workout, waking up, your steps or a calendar event. Apple’s Shortcuts app adds more, such as opening an app."),
                GuidePoint(title: "Be asked, or have it logged",
                           text: "A prompt normally asks you. When it already knows something happened, you can choose **Log without asking**. Those entries say “Logged by a prompt”."),
                GuidePoint(title: "If a prompt is late",
                           text: "News of workouts, sleep, steps and places can take a while to reach Cadence. Random and repeating prompts are planned a few days ahead, so open Cadence every few days to keep them coming."),
            ]
        case .results:
            [
                GuidePoint(title: "The finding",
                           text: "The line at the top says when it mostly happened, how long it usually took, or how many weeks reached your aim. Cadence needs five entries before it names a pattern."),
                GuidePoint(title: "The chart",
                           text: "There’s a row for each day. One-tap studies place each entry at its time of day and shade the busiest hour. Timed studies show how long each day came to."),
                GuidePoint(title: "How sure it is",
                           text: "The more days you logged or checked, the more you can rely on the result. Treat a single study as a hint."),
                GuidePoint(title: "What to do next",
                           text: "**Try a change** starts a new study and compares it with this one. **Run it again** repeats the same question."),
            ]
        case .dayLog:
            [
                GuidePoint(title: "Tap to log",
                           text: "Open the journal from its card on **Today**, then tap an activity. It labels the time since your last entry."),
                GuidePoint(title: "Hold to time",
                           text: "Hold an activity and choose **Start timer**. While it runs, tapping another activity switches to that one."),
                GuidePoint(title: "Set a goal",
                           text: "Hold an activity and choose **Start with goal**. The timer stops when it gets there, and you’ll get an alert even if Cadence is closed."),
                GuidePoint(title: "Long stretches",
                           text: "If it’s been several hours, Cadence asks where the entry should start. Anything earlier stays blank, and you can fill it in later."),
            ]
        case .notes:
            [
                GuidePoint(title: "Notes",
                           text: "Every note belongs to an entry. Write one from the card that appears after a tap, or by opening an entry."),
                GuidePoint(title: "Tags",
                           text: "Put a # before a word to make it a tag. You can filter and search by tag in **Journal**."),
                GuidePoint(title: "Intentions and reflections",
                           text: "An intention opens the day and a reflection closes it. Reminders for both are in **Settings**, under **Full-Day Journal**."),
            ]
        case .fixing:
            [
                GuidePoint(title: "One entry",
                           text: "Tap it to change its notes or times, split it, or delete it."),
                GuidePoint(title: "Blank time",
                           text: "In **Journal**, switch to **Ledger** and tap **Fill** beside a blank stretch."),
                GuidePoint(title: "Several entries",
                           text: "In **Ledger**, tap **Select** to delete entries together, or to merge ones that follow each other."),
            ]
        case .sets:
            [
                GuidePoint(title: "Group your activities",
                           text: "A set is the group of activities you see when logging, such as Work or Personal. An activity can be in more than one."),
                GuidePoint(title: "Switch by schedule",
                           text: "A schedule changes the set for you at the times and on the days you choose."),
            ]
        case .insights:
            [
                GuidePoint(title: "Insights",
                           text: "Choose a period to see where the time went, with your notes and tags from the same days."),
                GuidePoint(title: "Timesheets",
                           text: "Tap the share button in **Insights**, then **Export Timesheet PDF**. It lists each entry, with daily totals and notes."),
            ]
        case .blankTime:
            [
                GuidePoint(title: "Quiet by default",
                           text: "Time you haven’t logged is left blank without comment."),
                GuidePoint(title: "Have it pointed out",
                           text: "Turn on **Call Out Unlogged Time** to mark blank time and total it up. **Accountable Hours** limits this to the hours you choose."),
                GuidePoint(title: "Be reminded",
                           text: "In **Notifications**, turn on **Inactivity Reminder** for a nudge when nothing has been logged for a while."),
            ]
        case .data:
            [
                GuidePoint(title: "Where it’s kept",
                           text: "Everything you log stays on this device, and in your phone’s own backups if you make them."),
                GuidePoint(title: "Make a backup file",
                           text: "In **Data Management**, tap **Backup All Data** and choose where to save it. **Restore from Backup** adds it back, on this phone or a new one."),
                GuidePoint(title: "Permissions",
                           text: "Cadence asks for location, Health, Screen Time or your calendar only when you choose a prompt that needs it. You can change your mind in your phone’s Settings."),
            ]
        }
    }
}
