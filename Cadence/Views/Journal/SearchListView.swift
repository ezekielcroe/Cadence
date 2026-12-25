//
//  SearchListView.swift
//  Cadence
//
//  Created by Zhi Zheng Yeo on 14/2/26.
//


import SwiftUI
import SwiftData

struct SearchListView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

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

    private func block(for remark: Remark) -> TimeBlock? {
        blockCache[remark.timeBlockID]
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
                        VStack(alignment: .leading, spacing: 6) {
                            
                            // Context Header (Date + Activity)
                            HStack {
                                Text(remark.timestamp.formatted(date: .abbreviated, time: .shortened))
                                    .font(.caption)
                                    .foregroundStyle(.inkSoft)
                                
                                Spacer()
                                
                                if let b = block(for: remark) {
                                    HStack(spacing: 4) {
                                        Circle()
                                            .fill(Color(hex: b.activityColor))
                                            .frame(width: 8, height: 8)
                                        Text(b.activityName)
                                            .font(.caption)
                                            .foregroundStyle(.inkSoft)
                                    }
                                }
                                CardChevron()
                            }
                            
                            // The Remark Content
                            Text(highlightedText(remark.text))
                                .font(.body)
                            
                            // Tags
                            if !remark.tags.isEmpty {
                                TagChipRow(tags: remark.tags)
                            }
                        }
                        .padding(.vertical, 4)
                        .contentShape(.rect)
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
    
    // Optional: Highlight the search term in results
    private func highlightedText(_ text: String) -> AttributedString {
        let attributed = AttributedString(text)
        // A simple highlighting implementation would go here.
        // For Phase 3, standard text is sufficient.
        return attributed
    }
}
