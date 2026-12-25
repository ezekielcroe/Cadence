//
//  TodayHeader.swift
//  Cadence
//
//  The top of Today: a greeting, the date, and the day as a ring. The ring
//  is the app's icon put to use. It fills from midnight at the bottom, past
//  noon at the top, and holds a dot for everything logged so far.
//

import SwiftUI

struct TodayHeader: View {
    let now: Date
    let marks: [DayDial.Mark]
    let isStudying: Bool
    @Environment(\.dynamicTypeSize) private var typeSize

    private var logged: String {
        marks.isEmpty ? "Nothing logged yet today" : "\(marks.count) logged so far today"
    }

    var body: some View {
        HStack(alignment: .center, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text(DayLight.greeting(at: now))
                    .font(.title.weight(.semibold))
                    .accessibilityAddTraits(.isHeader)
                Text(now, format: .dateTime.weekday(.wide).day().month(.wide))
                    .foregroundStyle(.inkSoft)
                if isStudying {
                    Text(logged)
                        .foregroundStyle(.inkSoft)
                }
            }
            Spacer(minLength: 0)
            if !typeSize.isAccessibilitySize {
                DayDial(now: now, marks: marks)
            }
        }
        .padding(.horizontal, 4)
        .padding(.bottom, 8)
    }
}

struct DayDial: View {
    /// Something logged today, at its place on the dial.
    struct Mark: Identifiable {
        let id: UUID
        let fraction: Double
        let colorIndex: Int
    }

    let now: Date
    let marks: [Mark]
    @Environment(\.colorScheme) private var scheme

    private static let size = 92.0
    private static let width = 10.0

    /// Night blue, through apricot, to coral, and back into the night.
    private static let day = AngularGradient(stops: [
        .init(color: Color(hex: "#2B5AA0"), location: 0),
        .init(color: Color(hex: "#5C82BD"), location: 0.2),
        .init(color: Color(hex: "#FFC58F"), location: 0.32),
        .init(color: Color(hex: "#FFA869"), location: 0.55),
        .init(color: Color(hex: "#FF7F5C"), location: 0.78),
        .init(color: Color(hex: "#5C5CA8"), location: 0.92),
        .init(color: Color(hex: "#2B5AA0"), location: 1),
    ], center: .center)

    private var symbol: String {
        switch DayLight(now) {
        case .morning:   "sun.horizon.fill"
        case .afternoon: "sun.max.fill"
        case .evening:   "sunset.fill"
        case .night:     "moon.stars.fill"
        }
    }

    var body: some View {
        let done = DayLight.fraction(of: now)
        ZStack {
            Circle()
                .stroke(Color.ink.opacity(0.08), lineWidth: Self.width)
            Circle()
                .trim(from: 0, to: done)
                .stroke(Self.day, style: StrokeStyle(lineWidth: Self.width, lineCap: .round))
                .rotationEffect(.degrees(90))
            Circle()
                .fill(.white)
                .frame(width: 5, height: 5)
                .modifier(OnDial(fraction: done, radius: Self.size / 2))
            ForEach(marks) { mark in
                Circle()
                    .fill(StudyPalette.mark(mark.colorIndex, in: scheme))
                    .frame(width: 7, height: 7)
                    .modifier(OnDial(fraction: mark.fraction, radius: Self.size / 2 - 13))
            }
            Image(systemName: symbol)
                .font(.system(size: 20))
                .foregroundStyle(DayLight(now) == .night ? Color.dusk : .amber)
        }
        .frame(width: Self.size, height: Self.size)
        .padding(Self.width / 2)
        // The greeting beside it says the same.
        .accessibilityHidden(true)
    }
}

/// Puts something on the ring: midnight at the bottom, then clockwise.
private struct OnDial: ViewModifier {
    let fraction: Double
    let radius: Double

    func body(content: Content) -> some View {
        let angle = Angle.degrees(90 + fraction * 360).radians
        content.offset(x: cos(angle) * radius, y: sin(angle) * radius)
    }
}

/// The light behind the header, fading into the canvas.
struct TodayBackdrop: View {
    let now: Date

    private var sky: Color {
        switch DayLight(now) {
        case .morning:   .skyMorning
        case .afternoon: .skyAfternoon
        case .evening:   .skyEvening
        case .night:     .skyNight
        }
    }

    var body: some View {
        Color.canvas
            .overlay(alignment: .top) {
                LinearGradient(colors: [sky, sky.opacity(0)], startPoint: .top, endPoint: .bottom)
                    .frame(height: 380)
            }
            .ignoresSafeArea()
    }
}

#Preview {
    TodayHeader(now: Date(), marks: [.init(id: UUID(), fraction: 0.4, colorIndex: 0)], isStudying: true)
        .padding()
        .background { TodayBackdrop(now: Date()) }
        .cadenceLook()
}
