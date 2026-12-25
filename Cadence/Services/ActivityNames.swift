//
//  ActivityNames.swift
//  Cadence
//
//  Each entry keeps the activity's name as it was when logged. This gives
//  the name to group and filter by, so renaming an activity doesn't split
//  its history in two.
//

import Foundation

struct ActivityNames {

    private var byID: [UUID: String] = [:]

    /// The activity's current name; for a deleted activity, the name on its
    /// latest entry in `blocks`.
    init(activities: [Activity], blocks: [TimeBlock] = []) {
        for block in blocks.sorted(by: { $0.startTime < $1.startTime }) {
            if let id = block.activityID { byID[id] = block.activityName }
        }
        for activity in activities { byID[activity.id] = activity.name }
    }

    func name(for block: TimeBlock) -> String {
        block.activityID.flatMap { byID[$0] } ?? block.activityName
    }
}
