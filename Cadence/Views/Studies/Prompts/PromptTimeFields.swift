//
//  PromptTimeFields.swift
//  Cadence
//
//  Clock times, lengths of time and weekdays, as a prompt's form asks for
//  them.
//

import SwiftUI

/// A start and an end. Moving either too close to the other pushes the
/// other along.
struct PromptHoursFields: View {
    @Binding var hours: PromptWindow

    var body: some View {
        PromptClockField(title: "From", minutes: end(\.start))
        PromptClockField(title: "To", minutes: end(\.end))
    }

    private func end(_ end: WritableKeyPath<PromptWindow, Int>) -> Binding<Int> {
        Binding { hours[keyPath: end] } set: { minutes in
            var changed = hours
            changed[keyPath: end] = minutes
            if changed.start == changed.end || changed.length < PromptWindow.shortest {
                let day = 24 * 60
                if end == \.start { changed.end = (changed.start + PromptWindow.shortest) % day }
                else { changed.start = (changed.end - PromptWindow.shortest + day) % day }
            }
            hours = changed
        }
    }
}

/// A clock time, kept as minutes after midnight.
struct PromptClockField: View {
    let title: LocalizedStringKey
    @Binding var minutes: Int

    var body: some View {
        DatePicker(title, selection: Binding {
            PromptWindow.moment(minutes, on: Date())
        } set: { date in
            let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
            minutes = (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
        }, displayedComponents: .hourAndMinute)
    }
}

/// A length of time from a short list. One that isn't in the list, from a
/// backup say, is added to it.
struct PromptLengthPicker: View {
    let title: LocalizedStringKey
    @Binding var minutes: Int
    let choices: [Int]
    var zeroText = "At once"

    var body: some View {
        Picker(title, selection: $minutes) {
            ForEach(Set(choices + [minutes]).sorted(), id: \.self) { choice in
                Text(choice == 0 ? zeroText : PromptTrigger.duration(choice)).tag(choice)
            }
        }
    }
}

/// Seven letters to switch on and off. All of them is every day, and is
/// kept as nil.
struct PromptDaysField: View {
    @Binding var days: Set<Int>?

    var body: some View {
        HStack(spacing: 6) {
            ForEach(PromptLimits.inOrder(), id: \.self) { day in
                PromptDayButton(day: day, isOn: days?.contains(day) ?? true) { toggle(day) }
            }
        }
        .frame(maxWidth: .infinity)
        .buttonStyle(.plain)
    }

    private func toggle(_ day: Int) {
        let changed = (days ?? Set(1...7)).symmetricDifference([day])
        days = changed.count == 7 ? nil : changed
    }
}

private struct PromptDayButton: View {
    let day: Int
    let isOn: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(Calendar.current.veryShortStandaloneWeekdaySymbols[day - 1])
                .font(.subheadline.weight(.semibold))
                .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                .foregroundStyle(isOn ? AnyShapeStyle(.white) : AnyShapeStyle(.primary))
                .frame(maxWidth: 40, minHeight: 40)
                .background(isOn ? AnyShapeStyle(.blue) : AnyShapeStyle(Color(.tertiarySystemFill)), in: .circle)
                .frame(maxWidth: .infinity, minHeight: 44)
                .contentShape(.rect)
        }
        .accessibilityLabel(Calendar.current.standaloneWeekdaySymbols[day - 1])
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}
