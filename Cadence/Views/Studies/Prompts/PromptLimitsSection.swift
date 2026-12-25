//
//  PromptLimitsSection.swift
//  Cadence
//
//  What must also be true when a prompt's trigger goes off. Only the
//  limits that make sense for the trigger are offered.
//

import SwiftUI

struct PromptLimitsSection: View {
    @Binding var prompt: StudyPrompt
    let access: PromptAccess

    var body: some View {
        Section {
            PromptDaysField(days: $prompt.limits.days)
        } header: {
            SectionTitle("Only on these days")
        }
        if !prompt.trigger.hasOwnTime || prompt.trigger.canBeLimitedToPlace {
            Section {
                if !prompt.trigger.hasOwnTime {
                    Toggle("It’s between certain hours", isOn: isOn(\.hours, start: PromptWindow(start: 9 * 60, end: 21 * 60)))
                    if let hours = Binding($prompt.limits.hours) { PromptHoursFields(hours: hours) }
                }
                if prompt.trigger.canBeLimitedToPlace {
                    Toggle("I’m at a place, or away from it", isOn: isOn(\.place, start: .unset))
                        .onChange(of: prompt.limits.place != nil) { _, isOn in
                            if isOn { access.requestLocation() }
                        }
                    if let place = Binding($prompt.limits.place) {
                        PromptPlaceFields(place: place, isLimit: true)
                    }
                }
            } header: {
                SectionTitle("Only when")
            }
        }
    }

    private func isOn<Limit>(_ limit: WritableKeyPath<PromptLimits, Limit?>, start: Limit) -> Binding<Bool> {
        Binding {
            prompt.limits[keyPath: limit] != nil
        } set: {
            prompt.limits[keyPath: limit] = $0 ? start : nil
        }
    }
}
