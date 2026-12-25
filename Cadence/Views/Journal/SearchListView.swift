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

    // Block cache — populated lazily from the matched remark set.
    @State private var blockCache: [UUID: TimeBlock] = [:]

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

    // Build a cache of only the blocks we actually need to display.
    private func populateBlockCache() {
        let neededIDs = Set(matches.map { $0.timeBlockID })
            .subtracting(blockCache.keys)

        guard !neededIDs.isEmpty else { return }

        for id in neededIDs {
            let descriptor = FetchDescriptor<TimeBlock>(
                predicate: #Predicate<TimeBlock> { $0.id == id }
            )
            if let block = try? modelContext.fetch(descriptor).first {
                blockCache[id] = block
            }
        }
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
                            SearchResultRow(remark: remark, block: blockCache[remark.timeBlockID])
                        }
                        .buttonStyle(.plain)
                        .cardRow(isHighlighted: remark.timeBlockID == highlightedID)
                    }
                }
            }
        }
        .paper()
        .listStyle(.insetGrouped)
        .onAppear { populateBlockCache() }
        .onChange(of: matches.count) { _, _ in populateBlockCache() }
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
