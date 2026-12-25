//
//  StudyReport.swift
//  Cadence
//
//  What a study has found: the question, the finding, the chart, and the
//  facts under it. A study's own page shows it, and so does the example.
//

import SwiftUI

struct StudyReport: View {
    let question: String
    let finding: String
    let progress: StudyProgress
    let symbol: String
    let colorIndex: Int
    let facts: [StudyFact]
    var entriesRoute: StudyEntriesRoute?

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            StudyHeadline(question: question, finding: finding, symbol: symbol, colorIndex: colorIndex)
            if progress.entryCount > 0 {
                StudyChart(progress: progress, colorIndex: colorIndex)
            }
            StudyFactList(facts: facts, entriesRoute: entriesRoute)
        }
        .foregroundStyle(Color.ink)
    }
}

private struct StudyHeadline: View {
    let question: String
    let finding: String
    let symbol: String
    let colorIndex: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 12) {
                StudyEmblem(symbol: symbol, colorIndex: colorIndex)
                Text(question)
                    .foregroundStyle(.inkSoft)
            }
            Text(finding)
                .font(.title.weight(.semibold))
                .accessibilityAddTraits(.isHeader)
        }
        .padding(.horizontal, 4)
    }
}

private struct StudyFactList: View {
    let facts: [StudyFact]
    let entriesRoute: StudyEntriesRoute?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(facts) { fact in
                VStack(alignment: .leading, spacing: 2) {
                    Text(fact.title).font(.headline)
                    Text(fact.text).foregroundStyle(.inkSoft)
                }
                .padding(.vertical, 12)
                .accessibilityElement(children: .combine)
                if fact.id != facts.last?.id || entriesRoute != nil { Divider() }
            }
            if let entriesRoute {
                NavigationLink(value: entriesRoute) {
                    HStack {
                        Text("All entries")
                        Spacer()
                        CardChevron()
                    }
                    .padding(.vertical, 16)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 16)
        .card(padding: 0)
    }
}
