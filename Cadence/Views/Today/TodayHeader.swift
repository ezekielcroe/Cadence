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
    /// With the space of a whole page, the ring goes under the greeting and
    /// is large enough to read the day from.
    var hasOwnPage = false
    @Environment(\.dynamicTypeSize) private var typeSize

    private var logged: String {
        marks.isEmpty ? "Nothing logged yet today" : "\(marks.count) logged so far today"
    }

    var body: some View {
        let layout = hasOwnPage
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 20))
            : AnyLayout(HStackLayout(alignment: .center, spacing: 16))
        layout {
            greeting
                .frame(maxWidth: .infinity, alignment: .leading)
            if !typeSize.isAccessibilitySize {
                DayDial(now: now, marks: marks, size: hasOwnPage ? 200 : DayDial.usualSize)
                    .frame(maxWidth: hasOwnPage ? .infinity : nil)
            }
        }
        .padding(.horizontal, 4)
        .padding(.bottom, hasOwnPage ? 20 : 8)
    }

    private var greeting: some View {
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
    let size: Double
    @Environment(\.colorScheme) private var scheme

    /// Beside the greeting. The parts are drawn for this size, and grow with it.
    static let usualSize = 92.0
    private var scale: Double { size / Self.usualSize }
    private var width: Double { 10 * scale }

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
                .stroke(Color.ink.opacity(0.08), lineWidth: width)
            Circle()
                .trim(from: 0, to: done)
                .stroke(Self.day, style: StrokeStyle(lineWidth: width, lineCap: .round))
                .rotationEffect(.degrees(90))
            Circle()
                .fill(.white)
                .frame(width: 5 * scale, height: 5 * scale)
                .modifier(OnDial(fraction: done, radius: size / 2))
            ForEach(marks) { mark in
                Circle()
                    .fill(StudyPalette.mark(mark.colorIndex, in: scheme))
                    // Grow less than the ring, so close ones can be told apart.
                    .frame(width: 6 + scale, height: 6 + scale)
                    .modifier(OnDial(fraction: mark.fraction, radius: size / 2 - 13 * scale))
            }
            Image(systemName: symbol)
                .font(.system(size: 20 * scale))
                .foregroundStyle(DayLight(now) == .night ? Color.dusk : .amber)
        }
        .frame(width: size, height: size)
        .padding(width / 2)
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
