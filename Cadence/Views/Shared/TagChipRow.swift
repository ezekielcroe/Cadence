//
//  TagChipRow.swift
//  Cadence
//
//  A row of #tag chips, shared by notes and entries.
//

import SwiftUI

struct TagChipRow: View {
    let tags: [String]
    var maxVisible: Int = 3
    
    var body: some View {
        HStack(spacing: 6) {
            ForEach(tags, id: \.self) { tag in
                Text("#\(tag)")
                    .font(.caption)
                    .foregroundStyle(.blue)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Color.blue.opacity(0.1))
                    .cornerRadius(6)
            }
            if tags.count > maxVisible {
                Text("+\(tags.count - maxVisible)")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
    }
}
