//
//  WhatsChangedView.swift
//  Cadence
//
//  Shown once, to people who were using Cadence before it had studies:
//  what's new, and where their journal is now. Several older versions lead
//  here, so it describes today's screens and leaves the old ones unnamed.
//

import SwiftUI

enum WhatsChanged {
    /// True from the launch after an update until the page is closed.
    static let key = "whatsChanged.isWaiting"
}

struct WhatsChangedView: View {
    let onNewStudy: () -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize

    private static let changes: [(symbol: String, point: GuidePoint)] = [
        ("questionmark.bubble",
         GuidePoint(title: "Studies come first",
                    text: "Ask a question about your day, log each time it happens, and see the pattern in a week or two.")),
        ("clock",
         GuidePoint(title: "Your journal has a card on Today",
                    text: "Open **Full-day journal** to label or time what you’re doing. **Journal** and **Insights** show the days you’ve logged.")),
        ("tray.full",
         GuidePoint(title: "Everything you logged is still here",
                    text: "Your entries, notes and activities came with you.")),
        ("switch.2",
         GuidePoint(title: "The journal is optional",
                    text: "You can switch it off in **Studies**. That hides it and keeps what you’ve logged.")),
    ]

    var body: some View {
        // At the largest text sizes the words need the full width.
        let row = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
            : AnyLayout(HStackLayout(alignment: .top, spacing: 12))
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 20) {
                        ForEach(Self.changes.indices, id: \.self) { index in
                            row {
                                StudyEmblem(symbol: Self.changes[index].symbol, colorIndex: index)
                                GuidePointText(point: Self.changes[index].point)
                            }
                        }
                    }
                    .card()
                    Text("The guide in **Settings** explains each part.")
                        .font(.subheadline)
                        .foregroundStyle(.inkSoft)
                        .padding(.horizontal, 4)
                }
                .foregroundStyle(Color.ink)
                .frame(maxWidth: 640)
                .padding()
                .frame(maxWidth: .infinity)
            }
            .paper()
            .navigationTitle("What’s Changed")
            .navigationBarTitleDisplayMode(.inline)
            .safeAreaInset(edge: .bottom) {
                VStack(spacing: 8) {
                    Button("New study") {
                        onNewStudy()
                        dismiss()
                    }
                    .buttonStyle(StudyButtonStyle(color: .action))
                    Button("Go to Today") { dismiss() }
                        .buttonStyle(StudyButtonStyle())
                }
                .frame(maxWidth: 640)
                .padding(.horizontal, 20)
                .padding(.vertical, 12)
                .frame(maxWidth: .infinity)
                .background(Color.canvas)
            }
        }
    }
}

#Preview {
    WhatsChangedView(onNewStudy: {})
}
