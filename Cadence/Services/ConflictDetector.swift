//
//  ConflictDetector.swift
//  Cadence
//
//  Checks an entry's times before it is saved.
//

import Foundation
import SwiftData

// MARK: - Conflict Types

enum TimeConflict: Identifiable, Equatable {
    case overlap(with: TimeBlock, overlapMinutes: Int)
    case completeOverwrite(victims: [TimeBlock])
    case endBeforeStart
    case zeroOrNegativeDuration
    case endsInFuture

    var id: String {
        switch self {
        case .overlap(let block, _):          return "overlap-\(block.id)"
        case .completeOverwrite(let victims): return "overwrite-\(victims.map { $0.id.uuidString }.joined())"
        case .endBeforeStart:                 return "invalid-range"
        case .zeroOrNegativeDuration:         return "zero-duration"
        case .endsInFuture:                   return "ends-in-future"
        }
    }

    var severity: ConflictSeverity {
        switch self {
        case .endBeforeStart, .zeroOrNegativeDuration, .endsInFuture: return .blocking
        case .completeOverwrite:                                      return .destructive
        case .overlap:                                                return .warning
        }
    }

    var description: String {
        switch self {
        case .overlap(let block, let minutes):
            return "Overlaps with \"\(block.activityName)\" by \(minutes) minutes"
        case .completeOverwrite(let victims):
            return "This will delete: \(victims.map { $0.activityName }.joined(separator: ", ")), with any notes"
        case .endBeforeStart:
            return "End time must be after start time"
        case .zeroOrNegativeDuration:
            return "Block must have a positive duration"
        case .endsInFuture:
            return "End time can't be in the future"
        }
    }
}

// MARK: - Conflict Severity

enum ConflictSeverity {
    case warning
    case destructive
    case blocking
}

// MARK: - Validation Result

struct ValidationResult {
    let isValid: Bool
    let conflicts: [TimeConflict]
    let canProceedWithConfirmation: Bool


    /// Entries that saving replaces. Delete them when the save goes ahead.
    var replacedBlocks: [TimeBlock] {
        conflicts.flatMap { conflict -> [TimeBlock] in
            if case .completeOverwrite(let victims) = conflict { return victims }
            return []
        }
    }

    static var valid: ValidationResult {
        ValidationResult(isValid: true, conflicts: [], canProceedWithConfirmation: true)
    }
}

// MARK: - Conflict Detector

@MainActor
class ConflictDetector {
    private let modelContext: ModelContext

    init(modelContext: ModelContext) {
        self.modelContext = modelContext
    }

    // MARK: - Edit Validation

    func validateEdit(block: TimeBlock, newStart: Date, newEnd: Date, now: Date = Date()) -> ValidationResult {
        var conflicts: [TimeConflict] = []

        if newEnd <= newStart { conflicts.append(.endBeforeStart) }
        if newEnd.timeIntervalSince(newStart) <= 0 { conflicts.append(.zeroOrNegativeDuration) }

        // Logging runs from the end of the last entry, so one that ends
        // later than now would stop every tap until that time arrived.
        if newEnd > now { conflicts.append(.endsInFuture) }

        // Cross-midnight blocks are explicitly allowed.

        if conflicts.contains(where: { $0.severity == .blocking }) {
            return ValidationResult(isValid: false, conflicts: conflicts, canProceedWithConfirmation: false)
        }

        let overlaps = findOverlappingBlocks(
            excluding: block.id,
            proposedStart: newStart,
            proposedEnd: newEnd
        )

        // Finished entries that are covered completely are replaced. A
        // running timer is only ever reported as an overlap.
        func isReplaced(_ other: TimeBlock) -> Bool {
            guard let otherEnd = other.endTime else { return false }
            return newStart <= other.startTime && newEnd >= otherEnd
        }

        let replaced = overlaps.filter(isReplaced)
        if !replaced.isEmpty { conflicts.append(.completeOverwrite(victims: replaced)) }

        for other in overlaps where !isReplaced(other) {
            let overlapStart   = max(newStart, other.startTime)
            let overlapEnd     = min(newEnd, other.endTime ?? Date())
            let overlapMinutes = Int(overlapEnd.timeIntervalSince(overlapStart) / 60)
            if overlapMinutes > 0 {
                conflicts.append(.overlap(with: other, overlapMinutes: overlapMinutes))
            }
        }

        let unique = deduplicateConflicts(conflicts)
        return ValidationResult(
            isValid: unique.isEmpty,
            conflicts: unique,
            canProceedWithConfirmation: !unique.contains { $0.severity == .blocking }
        )
    }

    // MARK: - Private Helpers

    /// Exact interval-overlap query against the proposed range. A block
    /// overlaps [proposedStart, proposedEnd) iff it starts before the end
    /// and (its end, or infinity if ongoing) is after the start.
    private func findOverlappingBlocks(
        excluding blockID: UUID,
        proposedStart: Date,
        proposedEnd: Date
    ) -> [TimeBlock] {
        let distantFuture = Date.distantFuture
        let descriptor = FetchDescriptor<TimeBlock>(
            predicate: #Predicate { block in
                block.id != blockID &&
                block.startTime < proposedEnd &&
                (block.endTime ?? distantFuture) > proposedStart
            },
            sortBy: [SortDescriptor(\.startTime)]
        )
        return (try? modelContext.fetch(descriptor)) ?? []
    }

    private func deduplicateConflicts(_ conflicts: [TimeConflict]) -> [TimeConflict] {
        var seen = Set<String>()
        return conflicts.filter { seen.insert($0.id).inserted }
    }
}
