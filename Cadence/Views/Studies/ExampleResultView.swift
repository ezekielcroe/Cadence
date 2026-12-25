//
//  ExampleResultView.swift
//  Cadence
//
//  The result of a made-up study, on the page a finished one uses. It
//  shows what a study leads to before anyone has spent a week on one.
//

import SwiftUI
import SwiftData

struct ExampleRoute: Hashable {}

struct ExampleResultView: View {
    let onNew: (StudyDraft) -> Void

    @Query private var studies: [Study]
    @State private var example = ExampleStudy.make()

    var body: some View {
        let progress = StudyProgress(example)
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Label("An example with made-up entries. Nothing here is saved.", systemImage: "info.circle")
                    .font(.subheadline)
                    .foregroundStyle(.inkSoft)
                    .padding(.horizontal, 4)
                StudyReport(question: example.question, finding: progress.finding(), progress: progress,
                            symbol: example.symbol, colorIndex: example.colorIndex,
                            facts: progress.facts(cue: example.cue, guess: example.guess, buttonLabel: example.buttonLabel))
                ExampleStartButton(canStart: StudyStore.running(studies).count < StudyStore.maximumRunning) {
                    onNew(ExampleStudy.draft)
                }
            }
            .foregroundStyle(Color.ink)
            .frame(maxWidth: 640)
            .padding()
            .frame(maxWidth: .infinity)
        }
        .paper()
        .navigationTitle("Example Result")
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct ExampleStartButton: View {
    let canStart: Bool
    let onStart: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Button("Start one like this", action: onStart)
                .buttonStyle(StudyButtonStyle(color: .action))
                .disabled(!canStart)
            if !canStart {
                Text(StudyText.allRunning)
                    .font(.footnote)
                    .foregroundStyle(.inkSoft)
            }
        }
        .padding(.top, 8)
        .padding(.horizontal, 4)
    }
}

#Preview {
    NavigationStack { ExampleResultView(onNew: { _ in }) }
        .modelContainer(for: Study.self, inMemory: true)
}
