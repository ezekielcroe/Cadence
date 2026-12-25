//
//  GuideView.swift
//  Cadence
//
//  How Cadence works, a page per topic. The journal's pages are listed
//  only while the journal is switched on.
//

import SwiftUI
import SwiftData

struct GuideView: View {
    let onNew: (StudyDraft) -> Void
    @AppStorage(FullDayJournal.key) private var journalOn = true

    var body: some View {
        List {
            Section {
                GuideLinks(topics: GuideTopic.studies, onNew: onNew)
            } header: {
                SectionTitle("Studies")
            }
            if journalOn {
                Section {
                    GuideLinks(topics: GuideTopic.journal, onNew: onNew)
                } header: {
                    SectionTitle("Full-day journal")
                }
            }
            Section {
                GuideLinks(topics: [.data], onNew: onNew)
            } header: {
                SectionTitle("Your data")
            } footer: {
                if !journalOn {
                    Text("Cadence also has a full-day journal, for labelling all of your time. You can switch it on in Studies, and its guide will appear here.")
                        .foregroundStyle(.inkSoft)
                }
            }
        }
        .labelStyle(WarmIconLabelStyle())
        .paper()
        .navigationTitle("Guide")
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct GuideLinks: View {
    let topics: [GuideTopic]
    let onNew: (StudyDraft) -> Void

    var body: some View {
        ForEach(topics) { topic in
            NavigationLink {
                GuidePage(topic: topic, onNew: onNew)
            } label: {
                Label(topic.title, systemImage: topic.symbol)
            }
        }
    }
}

private struct GuidePage: View {
    let topic: GuideTopic
    let onNew: (StudyDraft) -> Void

    var body: some View {
        let points = topic.points
        List {
            if topic == .logging { GuideStripSection() }
            Section {
                ForEach(points.indices, id: \.self) { GuidePointRow(point: points[$0]) }
            }
            if topic == .results {
                Section {
                    NavigationLink("See an example result") { ExampleResultView(onNew: onNew) }
                }
            }
        }
        .paper()
        .navigationTitle(topic.title)
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct GuidePointRow: View {
    let point: GuidePoint

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(point.title).font(.headline)
            Text(point.text).foregroundStyle(.inkSoft)
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - The strip of days

/// The strip on a study's card, part way through, and what its marks mean.
private struct GuideStripSection: View {
    @State private var example = ExampleStudy.make(daysIn: 10)

    private static let key: [(mark: StudyStripMark.Meaning, text: LocalizedStringKey)] = [
        (.logged, "Logged as it happened"),
        (.addedLater, "Added at the daily check"),
        (.quiet, "Checked, and there were none"),
        (.unchecked, "Not checked"),
        (.upcoming, "Still to come"),
    ]

    var body: some View {
        Section {
            StudyStrip(progress: StudyProgress(example), colorIndex: example.colorIndex)
                .padding(.vertical, 4)
            VStack(alignment: .leading, spacing: 8) {
                ForEach(Self.key.indices, id: \.self) { index in
                    HStack(spacing: 10) {
                        StudyStripMark(meaning: Self.key[index].mark, colorIndex: example.colorIndex)
                            .frame(width: 16)
                        Text(Self.key[index].text)
                    }
                }
            }
            .font(.subheadline)
            .foregroundStyle(.inkSoft)
            .padding(.vertical, 4)
            .accessibilityElement(children: .combine)
        } header: {
            SectionTitle("The days on a study’s card")
        } footer: {
            Text("The outlined day is today.")
                .foregroundStyle(.inkSoft)
        }
    }
}

#Preview {
    NavigationStack { GuideView(onNew: { _ in }) }
        .modelContainer(for: Study.self, inMemory: true)
}
