//
//  ActivityMark.swift
//  Cadence
//
//  What stands for an activity in a list: its emoji, or a dot of its colour.
//

import SwiftUI

struct ActivityMark: View {
    let activity: Activity

    var body: some View {
        Group {
            if let emoji = activity.emoji {
                Text(emoji).font(.title3)
            } else {
                Circle()
                    .fill(Color(hex: activity.color))
                    .frame(width: 20, height: 20)
            }
        }
        .frame(width: 32)
    }
}
