//
//  PromptPlaceFields.swift
//  Cadence
//
//  A place, and which side of its edge a prompt is about.
//

import SwiftUI

struct PromptPlaceFields: View {
    @Binding var place: PromptPlace
    /// Something that has to hold, as opposed to something that happens.
    let isLimit: Bool

    var body: some View {
        NavigationLink {
            PlacePickerView(place: place.isChosen ? place : nil) { picked in
                var picked = picked
                picked.moment = place.moment
                place = picked
            }
        } label: {
            LabeledContent("Place", value: place.isChosen ? place.name : "Choose")
        }
        Picker("When I’m", selection: $place.moment) {
            Text(isLimit ? "There" : "Arriving").tag(PromptPlace.Moment.arriving)
            Text(isLimit ? "Somewhere else" : "Leaving").tag(PromptPlace.Moment.leaving)
        }
    }
}
