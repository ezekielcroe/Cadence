//
//  ShortcutsGuideView.swift
//  Cadence
//
//  How to have Apple's Shortcuts app set off a study, for the things only
//  Shortcuts can notice.
//

import SwiftUI

struct ShortcutsGuideView: View {
    @Environment(\.openURL) private var openURL

    private static let examples: [(text: String, symbol: String)] = [
        ("Opening or closing an app", "app"),
        ("Stopping your alarm", "alarm"),
        ("Tapping an NFC tag, on a medicine box or a door", "wave.3.right"),
        ("Getting in the car", "car"),
        ("Putting your phone on to charge", "bolt"),
        ("Joining a Wi-Fi network or connecting headphones", "wifi"),
        ("Turning on Do Not Disturb", "moon"),
    ]

    /// iOS 27 moved automations from a tab of their own into each shortcut.
    private static var opening: [LocalizedStringKey] {
        if #available(iOS 27, *) {
            [
                "In Shortcuts, tap **+**. If it offers to have you describe a shortcut, tap **Edit**.",
                "Tap **Automation** and choose what sets it off.",
                "Search for **Cadence**.",
            ]
        } else {
            [
                "In Shortcuts, open **Automation** and add a new one.",
                "Choose what sets it off, and choose **Run Immediately** so it doesn’t check with you first.",
                "Add an action, and search for **Cadence**.",
            ]
        }
    }

    private static let steps = opening + [
        "Pick **Ask About a Study** to be prompted, or **Log in a Study** to add an entry without being asked.",
        "Choose your study.",
    ]

    var body: some View {
        List {
            Section {
                ForEach(Self.examples, id: \.text) { example in
                    Label(example.text, systemImage: example.symbol)
                }
            } header: {
                SectionTitle("What Shortcuts can notice")
            } footer: {
                Text("These are set up in Apple’s Shortcuts app and don’t show in Cadence’s list of prompts.")
                    .foregroundStyle(.inkSoft)
            }
            Section {
                ForEach(Self.steps.indices, id: \.self) { index in
                    Label {
                        Text(Self.steps[index])
                    } icon: {
                        Image(systemName: "\(index + 1).circle.fill")
                    }
                }
            } header: {
                SectionTitle("Setting one up")
            }
            Section {
                Button("Open Shortcuts") { openURL(URL(string: "shortcuts://")!) }
            } footer: {
                Text("Studies that time how long something lasts can start their timer with one automation and stop it with another. Choose which under **Timer** in Log in a Study.")
                    .foregroundStyle(.inkSoft)
            }
        }
        .paper()
        .navigationTitle("With Shortcuts")
        .navigationBarTitleDisplayMode(.inline)
    }
}

#Preview {
    NavigationStack { ShortcutsGuideView() }
}
