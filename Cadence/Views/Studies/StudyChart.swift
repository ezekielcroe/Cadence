//
//  StudyChart.swift
//  Cadence
//
//  One row per day. A tap study puts each entry at its time of day, with
//  the busiest hour shaded; a timed study shows how long each day came to.
//

import SwiftUI

struct StudyChart: View {
    let progress: StudyProgress
    let colorIndex: Int
    @ScaledMetric(relativeTo: .caption) private var labelWidth = 54.0
    @ScaledMetric(relativeTo: .caption) private var rowHeight = 21.0

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if progress.kind == .tap {
                StudyTimeRows(progress: progress, colorIndex: colorIndex, labelWidth: labelWidth, rowHeight: rowHeight)
            } else {
                StudyDurationRows(progress: progress, colorIndex: colorIndex, labelWidth: labelWidth, rowHeight: rowHeight)
            }
            if progress.entries.contains(where: \.addedLater) {
                StudyChartKey(colorIndex: colorIndex).padding(.top, 10)
            }
        }
        .studyPanel()
    }
}

/// The hours across the bottom: whole hours around every entry, at least
/// four of them.
struct StudyHourScale: Equatable {
    let first: Int
    let last: Int

    init(minutes: [Int]) {
        var first = (minutes.min() ?? 8 * 60) / 60
        var last = (minutes.max() ?? 20 * 60 - 1) / 60 + 1
        while last - first < 4 {
            last += 1
            if last - first < 4 { first -= 1 }
        }
        self.first = first
        self.last = last
    }

    func position(ofMinutes minutes: Int) -> Double {
        (Double(minutes) / 60 - Double(first)) / Double(last - first)
    }

    var ticks: [Int] {
        Array(stride(from: first, through: last, by: Int((Double(last - first) / 4).rounded(.up))))
    }

    var alternateTicks: [Int] {
        ticks.enumerated().filter { $0.offset.isMultiple(of: 2) }.map(\.element)
    }
}

// MARK: - Taps

private struct StudyTimeRows: View {
    let progress: StudyProgress
    let colorIndex: Int
    let labelWidth: Double
    let rowHeight: Double
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let scale = StudyHourScale(minutes: progress.entries.map(\.minutes))
        let peak = progress.entryCount >= StudyProgress.fewestForPattern ? progress.peak : nil
        let color = StudyPalette.mark(colorIndex, in: scheme)

        VStack(spacing: 4) {
            VStack(spacing: 0) {
                ForEach(progress.daysSoFar) { day in
                    StudyChartRow(day: day, unitDate: day.date, labelWidth: labelWidth) {
                        ForEach(day.entries) { entry in
                            StudyDot(isHollow: entry.addedLater, color: color)
                                .modifier(AtFraction(x: scale.position(ofMinutes: entry.minutes)))
                        }
                    }
                    .frame(height: rowHeight)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(spoken(day))
                }
            }
            .padding(.top, peak == nil ? 0 : rowHeight)
            .background(alignment: .topLeading) {
                if let peak {
                    StudyPeakBand(scale: scale, peak: peak, total: progress.entryCount, color: color, labelHeight: rowHeight)
                        .padding(.leading, labelWidth)
                }
            }
            StudyHourLabels(scale: scale, height: rowHeight).padding(.leading, labelWidth)
        }
    }

    private func spoken(_ day: StudyProgress.Day) -> String {
        let date = StudyText.longDate(day.date)
        switch day.state {
        case .none:      return "\(date): none"
        case .unchecked: return "\(date): not checked"
        case .open, .upcoming: return "\(date): nothing logged yet"
        case .logged:
            let times = day.entries.map { $0.time.formatted(date: .omitted, time: .shortened) }
            return "\(date): \(times.formatted(.list(type: .and)))"
        }
    }
}

/// Places a mark along the plot, clear of both edges.
private struct AtFraction: ViewModifier {
    let x: Double
    static let inset = 8.0

    func body(content: Content) -> some View {
        GeometryReader { area in
            content.position(x: Self.inset + x * (area.size.width - 2 * Self.inset), y: area.size.height / 2)
        }
    }
}

private struct StudyDot: View {
    let isHollow: Bool
    let color: Color

    var body: some View {
        Circle()
            .fill(isHollow ? Color(.secondarySystemGroupedBackground) : color)
            .strokeBorder(isHollow ? color : Color(.secondarySystemGroupedBackground), lineWidth: isHollow ? 2 : 1.5)
            .frame(width: 12, height: 12)
    }
}

private struct StudyPeakBand: View {
    let scale: StudyHourScale
    let peak: StudyProgress.Peak
    let total: Int
    let color: Color
    let labelHeight: Double

    var body: some View {
        GeometryReader { area in
            let width = area.size.width - 2 * AtFraction.inset
            let start = AtFraction.inset + scale.position(ofMinutes: peak.hour * 60) * width
            let band = width / Double(scale.last - scale.first)
            RoundedRectangle(cornerRadius: 8)
                .fill(color.opacity(0.16))
                .frame(width: band, height: max(0, area.size.height - labelHeight))
                .offset(x: start, y: labelHeight)
            Text("\(peak.entryCount) of \(total)")
                .font(.caption.weight(.semibold))
                .fixedSize()
                .position(x: min(max(start + band / 2, labelHeight * 1.2), area.size.width - labelHeight * 1.2), y: labelHeight * 0.4)
        }
        .accessibilityHidden(true)
    }
}

private struct StudyHourLabels: View {
    let scale: StudyHourScale
    let height: Double
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        ZStack {
            if typeSize.isAccessibilitySize {
                // Only the two ends fit at these sizes.
                HStack {
                    Text(StudyText.hour(scale.first))
                    Spacer()
                    Text(StudyText.hour(scale.last))
                }
            } else {
                ForEach(typeSize >= .xxLarge ? scale.alternateTicks : scale.ticks, id: \.self) { hour in
                    Text(StudyText.hour(hour))
                        .fixedSize()
                        .modifier(AtFraction(x: scale.position(ofMinutes: hour * 60)))
                }
            }
        }
        .font(.caption)
        .foregroundStyle(.secondary)
        .lineLimit(1)
        .minimumScaleFactor(0.6)
        .frame(height: height)
        .accessibilityHidden(true)
    }
}

// MARK: - Timed

private struct StudyDurationRows: View {
    let progress: StudyProgress
    let colorIndex: Int
    let labelWidth: Double
    let rowHeight: Double
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let longest = max(3600, progress.days.map(\.duration).max() ?? 0)
        let color = StudyPalette.mark(colorIndex, in: scheme)
        VStack(spacing: 0) {
            ForEach(progress.daysSoFar) { day in
                StudyChartRow(day: day, unitDate: day.date, labelWidth: labelWidth) {
                    GeometryReader { area in
                        HStack(spacing: 6) {
                            RoundedRectangle(cornerRadius: 4)
                                .fill(color.opacity(day.entries.allSatisfy(\.addedLater) ? 0.25 : 1))
                                .strokeBorder(color, lineWidth: 1.5)
                                // Leaves room for the figure after the longest bar.
                                .frame(width: max(4, day.duration / longest * (area.size.width - 64)), height: 12)
                            Text(StudyText.duration(day.duration))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .fixedSize()
                        }
                        .frame(maxHeight: .infinity)
                    }
                    .background(Color(.secondarySystemGroupedBackground))
                }
                .frame(height: rowHeight)
                .accessibilityElement(children: .combine)
            }
        }
    }
}

// MARK: - Shared

private struct StudyChartRow<Marks: View>: View {
    let day: StudyProgress.Day
    let unitDate: Date
    let labelWidth: Double
    @ViewBuilder let marks: Marks

    var body: some View {
        HStack(spacing: 0) {
            Text("\(unitDate.formatted(.dateTime.weekday(.abbreviated))) \(unitDate.formatted(.dateTime.day()))")
                .frame(width: labelWidth, alignment: .leading)
            switch day.state {
            case .none, .unchecked:
                Text(day.state == .none ? "None" : "Not checked")
                    .padding(.leading, AtFraction.inset)
                Spacer(minLength: 0)
            case .logged, .open, .upcoming:
                ZStack {
                    Rectangle().fill(.quaternary).frame(height: 1)
                    if day.state == .logged { marks }
                }
            }
        }
        .font(.caption)
        .foregroundStyle(.secondary)
        .lineLimit(1)
    }
}

private struct StudyChartKey: View {
    let colorIndex: Int
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let color = StudyPalette.mark(colorIndex, in: scheme)
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 16) { rows(color) }
            VStack(alignment: .leading, spacing: 4) { rows(color) }
        }
        .font(.caption)
        .foregroundStyle(.secondary)
    }

    @ViewBuilder
    private func rows(_ color: Color) -> some View {
        HStack(spacing: 4) { StudyDot(isHollow: false, color: color); Text("Logged as it happened") }
        HStack(spacing: 4) { StudyDot(isHollow: true, color: color); Text("Added at the check") }
    }
}
