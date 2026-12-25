//
//  PlacePickerView.swift
//  Cadence
//
//  Picking a place by moving the map under a pin, or by searching.
//

import MapKit
import SwiftUI

struct PlacePickerView: View {
    let onPick: (PromptPlace) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var place: PromptPlace
    @State private var camera: MapCameraPosition
    @State private var centre: CLLocationCoordinate2D?
    @State private var search = ""
    @State private var results: [MKMapItem] = []

    init(place: PromptPlace?, onPick: @escaping (PromptPlace) -> Void) {
        self.onPick = onPick
        _place = State(initialValue: place ?? PromptPlace(name: "", latitude: 0, longitude: 0))
        let centre = place.map { CLLocationCoordinate2D(latitude: $0.latitude, longitude: $0.longitude) }
        _centre = State(initialValue: centre)
        _camera = State(initialValue: centre.map { .region(Self.region(around: $0)) }
                        ?? .userLocation(fallback: .automatic))
    }

    private var trimmedName: String { place.name.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        VStack(spacing: 0) {
            PlaceMap(camera: $camera, centre: $centre, radius: place.radius)
                .overlay { if !results.isEmpty { PlaceResults(results: results, onPick: show) } }

            VStack(spacing: 12) {
                LabeledContent("Name") {
                    TextField("Home, work, the gym", text: $place.name)
                        .multilineTextAlignment(.trailing)
                }
                Divider()
                LabeledContent("Within") {
                    Picker("Within", selection: $place.radius) {
                        ForEach([100.0, 200, 500], id: \.self) { metres in
                            Text(Measurement(value: metres, unit: UnitLength.meters)
                                .formatted(.measurement(width: .abbreviated, usage: .asProvided)))
                        }
                    }
                    .pickerStyle(.segmented)
                    .frame(maxWidth: 240)
                }
            }
            .padding(16)
            .background(Color.canvas)
        }
        .navigationTitle("Choose a Place")
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $search, placement: .navigationBarDrawer(displayMode: .always), prompt: "Address or place")
        .onSubmit(of: .search) { Task { await find() } }
        .onChange(of: search) { _, text in if text.isEmpty { results = [] } }
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Use this place", action: pick).disabled(trimmedName.isEmpty || centre == nil)
            }
        }
    }

    private func find() async {
        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = search
        if let centre { request.region = Self.region(around: centre) }
        results = (try? await MKLocalSearch(request: request).start())?.mapItems ?? []
    }

    private func show(_ item: MKMapItem) {
        camera = .region(Self.region(around: item.placemark.coordinate))
        if trimmedName.isEmpty { place.name = item.name ?? "" }
        search = ""
        results = []
    }

    private func pick() {
        guard let centre else { return }
        place.name      = trimmedName
        place.latitude  = centre.latitude
        place.longitude = centre.longitude
        onPick(place)
        dismiss()
    }

    private static func region(around centre: CLLocationCoordinate2D) -> MKCoordinateRegion {
        MKCoordinateRegion(center: centre, latitudinalMeters: 1200, longitudinalMeters: 1200)
    }
}

/// The map moves under a pin that stays in the middle.
private struct PlaceMap: View {
    @Binding var camera: MapCameraPosition
    @Binding var centre: CLLocationCoordinate2D?
    let radius: Double

    @State private var size = CGSize.zero
    @State private var pointsPerMetre = 0.0

    var body: some View {
        MapReader { map in
            Map(position: $camera) { UserAnnotation() }
                .mapControls { MapUserLocationButton() }
                .onMapCameraChange(frequency: .continuous) { _ in measure(map) }
        }
        .onGeometryChange(for: CGSize.self) { $0.size } action: { size = $0 }
        // Drawn over the map and not in it. A circle in the map that follows
        // the map makes it report another move each time, without end.
        .overlay {
            ZStack {
                Circle()
                    .fill(Color.action.opacity(0.15))
                    .stroke(Color.action, lineWidth: 1.5)
                    .frame(width: radius * 2 * pointsPerMetre)
                Image(systemName: "mappin")
                    .font(.largeTitle)
                    .foregroundStyle(.red)
                    .offset(y: -17)     // its point sits on the centre
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
        .clipped()
    }

    /// Where the pin is, and how big the circle should be at this zoom.
    private func measure(_ map: MapProxy) {
        let middle = CGPoint(x: size.width / 2, y: size.height / 2)
        guard size.width > 0,
              let under = map.convert(middle, from: .local),
              let edge = map.convert(CGPoint(x: size.width, y: middle.y), from: .local) else { return }
        centre = under
        let metres = CLLocation(latitude: under.latitude, longitude: under.longitude)
            .distance(from: CLLocation(latitude: edge.latitude, longitude: edge.longitude))
        pointsPerMetre = metres > 0 ? size.width / 2 / metres : 0
    }
}

private struct PlaceResults: View {
    let results: [MKMapItem]
    let onPick: (MKMapItem) -> Void

    var body: some View {
        List(results, id: \.self) { item in
            Button { onPick(item) } label: {
                VStack(alignment: .leading) {
                    Text(item.name ?? "Unnamed place")
                    if let address = item.placemark.title {
                        Text(address).font(.caption).foregroundStyle(.inkSoft)
                    }
                }
            }
            .foregroundStyle(Color.ink)
        }
        .paper()
    }
}
