//
//  TriggerList.swift
//  Cadence
//
//  Everything that can set a prompt off, to choose one from.
//

import SwiftUI

struct TriggerList: View {
    let onChoose: (PromptTrigger.Kind) -> Void

    var body: some View {
        List {
            ForEach(TriggerGroup.allCases) { group in
                Section {
                    ForEach(group.kinds) { kind in
                        Button { onChoose(kind) } label: {
                            HStack {
                                TriggerRow(title: kind.title, detail: kind.detail, symbol: kind.symbol)
                                Spacer(minLength: 8)
                                Image(systemName: "chevron.right")
                                    .font(.footnote.weight(.semibold))
                                    .foregroundStyle(.inkFaint)
                                    .accessibilityHidden(true)
                            }
                            .contentShape(.rect)
                        }
                        .foregroundStyle(Color.ink)
                    }
                } header: {
                    Text(group.title).sectionTitleStyle()
                }
            }
            Section {
                NavigationLink {
                    ShortcutsGuideView()
                } label: {
                    TriggerRow(title: "With Shortcuts", detail: "Apps, alarms, tags, the car and more",
                               symbol: "square.2.layers.3d")
                }
            } header: {
                SectionTitle("Something else")
            }
        }
        .paper()
        .navigationTitle("New Prompt")
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct TriggerRow: View {
    let title: String
    let detail: String
    let symbol: String

    var body: some View {
        Label {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                Text(detail)
                    .font(.subheadline)
                    .foregroundStyle(.inkSoft)
            }
            .multilineTextAlignment(.leading)
        } icon: {
            Image(systemName: symbol).foregroundStyle(Color.accent)
        }
    }
}

#Preview {
    NavigationStack { TriggerList { _ in } }
}
