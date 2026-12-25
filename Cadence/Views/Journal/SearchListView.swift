//
//  SearchListView.swift
//  Cadence
//
//  Created by Zhi Zheng Yeo on 14/2/26.
//
//  Notes that contain what's typed in the Journal's search field.
//

import SwiftUI
import SwiftData

struct SearchListView: View {
    @Environment(\.modelContext) private var modelContext

    @Query private var matches: [Remark]

    /// The entries the matches were written on, by id.
    @State private var blocks: [UUID: TimeBlock] = [:]

    private let searchText: String
    private let highlightedID: UUID?
    private let onOpen: (EntryRoute) -> Void

    init(searchText: String, highlightedID: UUID?, onOpen: @escaping (EntryRoute) -> Void) {
        self.searchText = searchText
        self.highlightedID = highlightedID
        self.onOpen = onOpen

        _matches = Query(
            filter: #Predicate {
                $0.text.localizedStandardContains(searchText)
            },
            sort: \.timestamp,
            order: .reverse
        )
    }

    private func loadBlocks(_ ids: [UUID]) {
        let descriptor = FetchDescriptor<TimeBlock>(predicate: #Predicate { ids.contains($0.id) })
        let found = (try? modelContext.fetch(descriptor)) ?? []
        blocks = Dictionary(found.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    }

    var body: some View {
        List {
            if matches.isEmpty {
                ContentUnavailableView.search(text: searchText)
                    .cardRow()
            } else {
                Section(header: Text("\(matches.count) note\(matches.count == 1 ? "" : "s")").sectionTitleStyle()) {
                    ForEach(matches) { remark in
                        Button { onOpen(EntryRoute(blockID: remark.timeBlockID)) } label: {
                            SearchResultRow(remark: remark, block: blocks[remark.timeBlockID])
                        }
                        .buttonStyle(.plain)
                        .cardRow(isHighlighted: remark.timeBlockID == highlightedID)
                    }
                }
            }
        }
        .paper()
        .listStyle(.insetGrouped)
        .onChange(of: matches.map(\.timeBlockID), initial: true) { _, ids in loadBlocks(ids) }
    }
}

private struct SearchResultRow: View {
    let remark: Remark
    let block: TimeBlock?

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(remark.timestamp.formatted(date: .abbreviated, time: .shortened))
                    .font(.caption)
                    .foregroundStyle(.inkSoft)
                Spacer()
                if let block {
                    HStack(spacing: 4) {
                        Circle()
                            .fill(Color(hex: block.activityColor))
                            .frame(width: 8, height: 8)
                        Text(block.activityName)
                            .font(.caption)
                            .foregroundStyle(.inkSoft)
                    }
                }
                CardChevron()
            }
            Text(remark.text)
            if !remark.tags.isEmpty {
                TagChipRow(tags: remark.tags)
            }
        }
        .padding(.vertical, 4)
        .contentShape(.rect)
    }
}
