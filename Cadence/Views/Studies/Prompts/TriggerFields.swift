//
//  TriggerFields.swift
//  Cadence
//
//  The choices each kind of trigger needs.
//

import FamilyControls
import SwiftData
import SwiftUI

struct TriggerFields: View {
    @Binding var trigger: PromptTrigger
    /// Nil while the study is still being set up.
    let studyID: UUID?
    let access: PromptAccess

    var body: some View {
        switch trigger {
        case .hours(let hours):
            PromptHoursFields(hours: binding(hours) { .hours($0) })
        case .random(let random):
            RandomFields(random: binding(random) { .random($0) })
        case .every(let every):
            RepeatFields(every: binding(every) { .every($0) })
        case .nothingLogged(let clock):
            PromptClockField(title: "By", minutes: binding(clock) { .nothingLogged(by: $0) })
        case .logged(let followUp):
            FollowUpFields(followUp: binding(followUp) { .logged($0) }, studyID: studyID)
        case .place(let place):
            PromptPlaceFields(place: binding(place) { .place($0) }, isLimit: false)
        case .visit(let moment):
            Picker("When I’m", selection: binding(moment) { .visit($0) }) {
                Text("Arriving").tag(PromptPlace.Moment.arriving)
                Text("Leaving").tag(PromptPlace.Moment.leaving)
            }
        case .use(let use):
            PhoneUseFields(use: binding(use) { .use($0) }, access: access)
        case .steps(let steps):
            Stepper("\(steps.formatted()) steps", value: binding(steps) { .steps($0) }, in: 1_000...40_000, step: 1_000)
        case .event(let event):
            EventFields(event: binding(event) { .event($0) }, access: access)
        case .workout, .wakeUp:
            Text(trigger.kind.detail)
        }
    }

    private func binding<Value>(_ value: Value, _ make: @escaping (Value) -> PromptTrigger) -> Binding<Value> {
        Binding { value } set: { trigger = make($0) }
    }
}

// MARK: - Time

private struct RandomFields: View {
    @Binding var random: PromptRandom

    var body: some View {
        Stepper(random.times == 1 ? "Once a day" : "\(random.times) times a day",
                value: $random.times, in: 1...PromptRandom.mostTimes)
        PromptHoursFields(hours: $random.hours)
    }
}

private struct RepeatFields: View {
    @Binding var every: PromptRepeat

    var body: some View {
        PromptLengthPicker(title: "Every", minutes: $every.minutes, choices: [30, 45, 60, 90, 120, 180, 240, 360])
        PromptHoursFields(hours: $every.hours)
    }
}

// MARK: - Entries

private struct FollowUpFields: View {
    @Binding var followUp: PromptFollowUp
    let studyID: UUID?
    @Query(sort: \Study.createdAt) private var studies: [Study]

    private var others: [Study] { StudyStore.running(studies).filter { $0.id != studyID } }

    var body: some View {
        PromptLengthPicker(title: "Wait", minutes: $followUp.minutes,
                           choices: [5, 10, 15, 30, 45, 60, 90, 120, 180, 240, 360])
        Picker("After an entry in", selection: Binding {
            followUp.studyID
        } set: { id in
            followUp.studyID = id
            followUp.studyName = studies.first { $0.id == id }?.name
        }) {
            Text("This study").tag(UUID?.none)
            ForEach(others) { Text($0.name).tag(UUID?.some($0.id)) }
            // The study it follows has finished.
            if let id = followUp.studyID, !others.contains(where: { $0.id == id }) {
                Text(followUp.studyName ?? "Another study").tag(UUID?.some(id))
            }
        }
    }
}

// MARK: - Phone use

private struct PhoneUseFields: View {
    @Binding var use: PromptUse
    let access: PromptAccess
    @State private var isChoosing = false
    @State private var selection = FamilyActivitySelection()

    var body: some View {
        PromptLengthPicker(title: "For", minutes: $use.minutes, choices: [1, 5, 10, 15, 20, 30, 45, 60, 90, 120])
        Picker("In", selection: Binding(
            get: { use.apps != nil },
            set: { use.apps = $0 ? PhoneUseMonitor.data(from: selection) : nil }
        )) {
            Text("Any app").tag(false)
            Text("Chosen apps").tag(true)
        }
        if use.apps != nil {
            Button { isChoosing = true } label: {
                LabeledContent("Apps") {
                    Text(selection.chosenCount == 0 ? "Choose" : "\(selection.chosenCount) chosen")
                }
            }
            .foregroundStyle(Color.ink)
            .disabled(!access.allowsPhoneUse)
            .familyActivityPicker(isPresented: $isChoosing, selection: $selection)
            .onChange(of: selection) { use.apps = PhoneUseMonitor.data(from: selection) }
            .onAppear { selection = PhoneUseMonitor.selection(from: use.apps) }
            ChosenApps(selection: selection)
        }
    }
}

/// The names come straight from iOS. Cadence can show them but not read them.
private struct ChosenApps: View {
    let selection: FamilyActivitySelection

    var body: some View {
        ForEach(Array(selection.applicationTokens), id: \.self) { Label($0) }
        ForEach(Array(selection.categoryTokens), id: \.self) { Label($0) }
        ForEach(Array(selection.webDomainTokens), id: \.self) { Label($0) }
    }
}

// MARK: - Calendar

private struct EventFields: View {
    @Binding var event: PromptEvent
    let access: PromptAccess

    var body: some View {
        Picker("When one", selection: $event.edge) {
            Text("Starts").tag(PromptEvent.Edge.starts)
            Text("Ends").tag(PromptEvent.Edge.ends)
        }
        PromptLengthPicker(title: event.edge == .starts ? "Ask before it" : "Ask after it", minutes: $event.minutes,
                           choices: [0, 5, 10, 15, 30, 60, 120], zeroText: "At that moment")
        LabeledContent("Named") {
            TextField("Any name", text: $event.title).multilineTextAlignment(.trailing)
        }
        if access.allowsCalendar {
            NavigationLink {
                CalendarChoice(chosen: $event.calendars, sources: CalendarMonitor.sources())
            } label: {
                LabeledContent("Calendars", value: calendarsText)
            }
        }
    }

    private var calendarsText: String {
        guard let chosen = event.calendars else { return "All" }
        return chosen.isEmpty ? "Choose" : "\(chosen.count) chosen"
    }
}

private struct CalendarChoice: View {
    @Binding var chosen: Set<String>?
    let sources: [CalendarMonitor.Source]

    var body: some View {
        List {
            Section {
                Toggle("All calendars", isOn: Binding(get: { chosen == nil }, set: { chosen = $0 ? nil : [] }))
            }
            if chosen != nil {
                Section {
                    ForEach(sources) { source in
                        Toggle(source.name, isOn: Binding {
                            chosen?.contains(source.id) ?? true
                        } set: { isOn in
                            if isOn { chosen?.insert(source.id) } else { chosen?.remove(source.id) }
                        })
                    }
                }
            }
        }
        .paper()
        .navigationTitle("Calendars")
        .navigationBarTitleDisplayMode(.inline)
    }
}
