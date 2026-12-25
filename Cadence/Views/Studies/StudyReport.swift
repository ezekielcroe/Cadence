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
    let colorIndex: Int
    let facts: [StudyFact]
    var entriesRoute: StudyEntriesRoute?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            StudyHeadline(question: question, finding: finding)
            if progress.entryCount > 0 {
                StudyChart(progress: progress, colorIndex: colorIndex)
            }
            StudyFactList(facts: facts, entriesRoute: entriesRoute)
        }
    }
}

private struct StudyHeadline: View {
    let question: String
    let finding: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(question)
                .foregroundStyle(.secondary)
            Text(finding)
                .font(.title.bold())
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
                    Text(fact.text).foregroundStyle(.secondary)
                }
                .padding(.vertical, 11)
                .accessibilityElement(children: .combine)
                if fact.id != facts.last?.id || entriesRoute != nil { Divider() }
            }
            if let entriesRoute {
                NavigationLink(value: entriesRoute) {
                    HStack {
                        Text("All entries")
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.tertiary)
                            .accessibilityHidden(true)
                    }
                    .padding(.vertical, 13)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 16)
        .studyPanel(padding: 0)
    }
}
