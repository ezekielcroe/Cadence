//
//  TagChipRow.swift
//  Cadence
//
//  A row of #tags, shared by notes and entries. They can't be tapped, so
//  they are plain text.
//

import SwiftUI

struct TagChipRow: View {
    let tags: [String]
    var maxVisible = 3

    var body: some View {
        HStack(spacing: 8) {
            ForEach(tags.prefix(maxVisible), id: \.self) { tag in
                Text("#\(tag)")
                    .font(.caption)
                    .foregroundStyle(.inkSoft)
            }
            if tags.count > maxVisible {
                Text("+\(tags.count - maxVisible)")
                    .font(.caption)
                    .foregroundStyle(.inkSoft)
            }
        }
    }
}
