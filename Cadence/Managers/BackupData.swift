import Foundation
import SwiftData

// MARK: - Archive Models (DTOs)

struct BackupData: Codable {
    let metadata: BackupMetadata
    let activities: [ActivityDTO]
    let activitySets: [ActivitySetDTO]
    let timeBlocks: [TimeBlockDTO]
    let remarks: [RemarkDTO]
    let dayNotes: [DayNoteDTO]
    let schedules: [ScheduleDTO]?     // nil in backups older than 4.1
    let studies: [StudyDTO]?          // nil in backups older than 4.2
}

struct BackupMetadata: Codable {
    // 4.0: Activity.setID → setIDs (many-to-many sets)
    // 4.1: pauses, goals and schedules
    // 4.2: studies
    // 4.3: prompts, and which entries they logged
    var version: String = "4.3"
    let exportDate: Date
    let recordCount: Int
    let appVersion: String
}

struct ActivityDTO: Codable {
    let id:        UUID
    let name:      String
    let emoji:     String?
    let color:     String
    let setIDs:    [UUID]   // v4.0+: activity can belong to multiple sets
    let sortOrder: Int
    let goalRaw:   String
}

struct ActivitySetDTO: Codable {
    let id:           UUID
    let name:         String
    let isActive:     Bool
    let entryModeRaw: String?   // Optional for backward compatibility with older backups
}

struct TimeBlockDTO: Codable {
    let id: UUID
    let activityID: UUID
    let activityName: String
    let activityColor: String
    let activitySetID: UUID?
    let startTime: Date
    let endTime: Date?
    let switchCount: Int
    let pauseCount: Int
    let totalPauseDuration: TimeInterval
    let stopState: String
    // nil in backups older than 4.1
    let pauseSpans: [PauseSpan]?
    let targetDuration: TimeInterval?
}

struct RemarkDTO: Codable {
    let id: UUID
    let timeBlockID: UUID
    let timestamp: Date
    let text: String
    let tags: [String]
}

struct DayNoteDTO: Codable {
    let id:                  UUID
    let date:                Date
    let intention:           String
    let reflection:          String
    let intentionUpdatedAt:  Date?   // nil for older backups — decodes safely
    let reflectionUpdatedAt: Date?   // nil for older backups — decodes safely
}

struct ScheduleDTO: Codable {
    let id:          UUID
    let name:        String
    let startTime:   Date
    let endTime:     Date
    let linkedSetID: UUID?
    let isEnabled:   Bool
    let daysOfWeek:  [Int]
}

struct StudyDTO: Codable {
    let id:              UUID
    let question:        String
    let name:            String
    let buttonLabel:     String
    let cue:             String
    let guess:           String
    let kindRaw:         String
    let aimRaw:          String
    let checkTimeRaw:    String
    let targetDays:      Int
    let lengthDays:      Int
    let firstDayKey:     Int
    let checkedDays:     [Int]
    let createdAt:       Date
    let colorIndex:      Int
    let timerStartedAt:  Date?
    let stoppedAt:       Date?
    let resultSeenAt:    Date?
    let comparedStudyID: UUID?
    let prompts:         [StudyPrompt]?     // nil in backups older than 4.3
    let entries:         [StudyEntryDTO]

    init(_ study: Study) {
        id              = study.id
        question        = study.question
        name            = study.name
        buttonLabel     = study.buttonLabel
        cue             = study.cue
        guess           = study.guess
        kindRaw         = study.kindRaw
        aimRaw          = study.aimRaw
        checkTimeRaw    = study.checkTimeRaw
        targetDays      = study.targetDays
        lengthDays      = study.lengthDays
        firstDayKey     = study.firstDayKey
        checkedDays     = study.checkedDays
        createdAt       = study.createdAt
        colorIndex      = study.colorIndex
        timerStartedAt  = study.timerStartedAt
        stoppedAt       = study.stoppedAt
        resultSeenAt    = study.resultSeenAt
        comparedStudyID = study.comparedStudyID
        prompts         = study.prompts.map {
            // Chosen apps and calendars only mean something on the device
            // they were chosen on, so a restored prompt asks for them again.
            var prompt = $0
            switch prompt.trigger {
            case .use(var use) where use.apps != nil:
                use.apps = Data()
                prompt.trigger = .use(use)
            case .event(var event) where event.calendars != nil:
                event.calendars = []
                prompt.trigger = .event(event)
            default:
                break
            }
            return prompt
        }
        entries         = study.entries.map { StudyEntryDTO($0) }
    }

    /// Adds the study and its entries to `context`.
    func restore(into context: ModelContext) {
        let study = Study(question: question, name: name, buttonLabel: buttonLabel,
                          targetDays: targetDays, lengthDays: lengthDays, cue: cue, guess: guess,
                          firstDayKey: firstDayKey, createdAt: createdAt, colorIndex: colorIndex)
        study.id              = id
        study.kindRaw         = kindRaw
        study.aimRaw          = aimRaw
        study.checkTimeRaw    = checkTimeRaw
        study.checkedDays     = checkedDays
        study.timerStartedAt  = timerStartedAt
        study.stoppedAt       = stoppedAt
        study.resultSeenAt    = resultSeenAt
        study.comparedStudyID = comparedStudyID
        study.prompts         = prompts ?? []
        context.insert(study)
        for dto in entries {
            let entry = StudyEntry(time: dto.time, duration: dto.duration, addedLater: dto.addedLater,
                                   isAutomatic: dto.isAutomatic ?? false)
            entry.id = dto.id
            context.insert(entry)
            entry.study = study
        }
    }
}

struct StudyEntryDTO: Codable {
    let id:         UUID
    let time:       Date
    let duration:   TimeInterval?
    let addedLater: Bool
    let isAutomatic: Bool?     // nil in backups older than 4.3

    init(_ entry: StudyEntry) {
        id          = entry.id
        time        = entry.time
        duration    = entry.duration
        addedLater  = entry.addedLater
        isAutomatic = entry.isAutomatic
    }
}

// MARK: - Manager Class

class DataArchiveManager {
    let modelContext: ModelContext

    init(modelContext: ModelContext) {
        self.modelContext = modelContext
    }

    // MARK: - Export

    func createArchive(olderThan date: Date? = nil) throws -> URL {
        let blockDescriptor = FetchDescriptor<TimeBlock>(
            predicate: date != nil ? #Predicate<TimeBlock> { $0.startTime < date! } : nil
        )
        let blocks     = try modelContext.fetch(blockDescriptor)
        let activities = try modelContext.fetch(FetchDescriptor<Activity>())
        let sets       = try modelContext.fetch(FetchDescriptor<ActivitySet>())
        let allRemarks = try modelContext.fetch(FetchDescriptor<Remark>())
        let allNotes   = try modelContext.fetch(FetchDescriptor<DayNote>())
        let rules      = try modelContext.fetch(FetchDescriptor<TimeBlockRule>())
        let studies    = try modelContext.fetch(FetchDescriptor<Study>())

        let blockIDs = Set(blocks.map { $0.id })

        let blockDTOs: [TimeBlockDTO] = blocks.compactMap { block in
            guard let activityID = block.activityID else { return nil }
            return TimeBlockDTO(
                id:                  block.id,
                activityID:          activityID,
                activityName:        block.activityName,
                activityColor:       block.activityColor,
                activitySetID:       block.activitySetID,
                startTime:           block.startTime,
                endTime:             block.endTime,
                switchCount:         block.switchCount,
                pauseCount:          block.pauseCount,
                totalPauseDuration:  block.totalPauseDuration,
                stopState:           block.stopState,
                pauseSpans:          block.pauseSpans,
                targetDuration:      block.targetDuration
            )
        }

        // Only archive remarks that belong to blocks being archived
        let remarkDTOs: [RemarkDTO] = allRemarks
            .filter { blockIDs.contains($0.timeBlockID) }
            .map { r in
                RemarkDTO(id: r.id, timeBlockID: r.timeBlockID,
                          timestamp: r.timestamp, text: r.text, tags: r.tags)
            }

        // Archive day notes within the same date range if filtered
        let noteDTOs: [DayNoteDTO]
        if let cutoff = date {
            noteDTOs = allNotes
                .filter { $0.date < cutoff }
                .map { n in
                    DayNoteDTO(
                        id: n.id, date: n.date,
                        intention: n.intention, reflection: n.reflection,
                        intentionUpdatedAt:  n.intentionUpdatedAt,
                        reflectionUpdatedAt: n.reflectionUpdatedAt
                    )
                }
        } else {
            noteDTOs = allNotes.map { n in
                DayNoteDTO(
                    id: n.id, date: n.date,
                    intention: n.intention, reflection: n.reflection,
                    intentionUpdatedAt:  n.intentionUpdatedAt,
                    reflectionUpdatedAt: n.reflectionUpdatedAt
                )
            }
        }

        let activityDTOs = activities.map { act in
            ActivityDTO(id: act.id, name: act.name, emoji: act.emoji,
                        color: act.color, setIDs: act.sets.map { $0.id },
                        sortOrder: act.sortOrder, goalRaw: act.goalRaw)
        }
        let setDTOs = sets.map { ActivitySetDTO(id: $0.id, name: $0.name, isActive: $0.isActive, entryModeRaw: nil) }

        let scheduleDTOs = rules.map {
            ScheduleDTO(id: $0.id, name: $0.name, startTime: $0.startTime, endTime: $0.endTime,
                        linkedSetID: $0.linkedSetID, isEnabled: $0.isEnabled, daysOfWeek: $0.daysOfWeek)
        }

        let metadata = BackupMetadata(
            exportDate:  Date(),
            recordCount: blockDTOs.count,
            appVersion:  Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        )

        let backup = BackupData(
            metadata: metadata, activities: activityDTOs, activitySets: setDTOs,
            timeBlocks: blockDTOs, remarks: remarkDTOs, dayNotes: noteDTOs,
            schedules: scheduleDTOs, studies: studies.map { StudyDTO($0) }
        )

        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting     = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(backup)

        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd_HHmm"
        let filename = "Cadence_Archive_\(formatter.string(from: Date())).json"
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(filename)
        try data.write(to: url)
        return url
    }

    // MARK: - Import

    /// What a restore added. Anything already in the app is skipped.
    struct Restored {
        var blocks = 0
        var dayNotes = 0
        var studyRecords = 0

        var records: Int { blocks + studyRecords }
        var hasJournal: Bool { blocks + dayNotes > 0 }
    }

    func restoreFromArchive(url: URL) throws -> Restored {
        let accessing = url.startAccessingSecurityScopedResource()
        defer { if accessing { url.stopAccessingSecurityScopedResource() } }

        let data    = try Data(contentsOf: url)
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let backup = try decoder.decode(BackupData.self, from: data)

        var restored = Restored()

        // Restore sets first, then build a lookup for relationship wiring
        let existingSetIDs = try Set(modelContext.fetch(FetchDescriptor<ActivitySet>()).map { $0.id })
        for dto in backup.activitySets where !existingSetIDs.contains(dto.id) {
            let set    = ActivitySet(name: dto.name, isActive: dto.isActive)
            set.id     = dto.id
            modelContext.insert(set)
        }
        // Flush so the sets are queryable for relationship wiring below
        try modelContext.save()

        // Build set lookup from everything now in the store
        let allSets     = try modelContext.fetch(FetchDescriptor<ActivitySet>())
        let setByID     = Dictionary(uniqueKeysWithValues: allSets.map { ($0.id, $0) })

        // Restore activities and wire set memberships
        let existingActivityIDs = try Set(modelContext.fetch(FetchDescriptor<Activity>()).map { $0.id })
        for dto in backup.activities where !existingActivityIDs.contains(dto.id) {
            let act        = Activity(name: dto.name, color: dto.color,
                                      sortOrder: dto.sortOrder, emoji: dto.emoji)
            act.id         = dto.id
            act.goalRaw    = dto.goalRaw
            act.sets       = dto.setIDs.compactMap { setByID[$0] }
            modelContext.insert(act)
        }

        // Restore time blocks
        let existingBlockIDs = try Set(modelContext.fetch(FetchDescriptor<TimeBlock>()).map { $0.id })
        for dto in backup.timeBlocks where !existingBlockIDs.contains(dto.id) {
            let block = TimeBlock(activityID: dto.activityID, activityName: dto.activityName,
                                  activityColor: dto.activityColor, activitySetID: dto.activitySetID,
                                  startTime: dto.startTime)
            block.id                 = dto.id
            block.endTime            = dto.endTime
            block.switchCount        = dto.switchCount
            block.pauseCount         = dto.pauseCount
            block.totalPauseDuration = dto.totalPauseDuration
            block.stopState          = dto.stopState
            block.pauseSpans         = dto.pauseSpans ?? []
            block.targetDuration     = dto.targetDuration
            if dto.endTime == nil, let open = block.pauseSpans.last, open.end == nil {
                block.isPaused       = true
                block.pauseStartTime = open.start
            }
            modelContext.insert(block)
            restored.blocks += 1
        }

        // Restore remarks
        let existingRemarkIDs = try Set(modelContext.fetch(FetchDescriptor<Remark>()).map { $0.id })
        for dto in backup.remarks where !existingRemarkIDs.contains(dto.id) {
            let remark = Remark(timeBlockID: dto.timeBlockID, text: dto.text, timestamp: dto.timestamp)
            remark.id  = dto.id
            modelContext.insert(remark)
        }

        // Restore day notes
        let existingNoteIDs = try Set(modelContext.fetch(FetchDescriptor<DayNote>()).map { $0.id })
        for dto in backup.dayNotes where !existingNoteIDs.contains(dto.id) {
            let note = DayNote(date: dto.date, intention: dto.intention, reflection: dto.reflection)
            note.id                  = dto.id
            note.intentionUpdatedAt  = dto.intentionUpdatedAt
            note.reflectionUpdatedAt = dto.reflectionUpdatedAt
            modelContext.insert(note)
            restored.dayNotes += 1
        }

        // Restore schedules
        let existingRuleIDs = try Set(modelContext.fetch(FetchDescriptor<TimeBlockRule>()).map { $0.id })
        for dto in backup.schedules ?? [] where !existingRuleIDs.contains(dto.id) {
            let rule = TimeBlockRule(name: dto.name, startTime: dto.startTime, endTime: dto.endTime,
                                     linkedSetID: dto.linkedSetID, daysOfWeek: dto.daysOfWeek)
            rule.id        = dto.id
            rule.isEnabled = dto.isEnabled
            modelContext.insert(rule)
        }

        // Restore studies with their entries
        let existingStudyIDs = try Set(modelContext.fetch(FetchDescriptor<Study>()).map { $0.id })
        for dto in backup.studies ?? [] where !existingStudyIDs.contains(dto.id) {
            dto.restore(into: modelContext)
            restored.studyRecords += 1 + dto.entries.count
        }

        try modelContext.save()
        return restored
    }

    // MARK: - Prune

    func deleteRecords(olderThan date: Date) throws -> Int {
        // Fetch block IDs being pruned so we can also prune their remarks.
        // A timer that is still running is never pruned.
        let descriptor = FetchDescriptor<TimeBlock>(
            predicate: #Predicate<TimeBlock> { $0.startTime < date && $0.endTime != nil }
        )
        let blocksToDelete = try modelContext.fetch(descriptor)
        let blockIDs = Set(blocksToDelete.map { $0.id })
        let count = blocksToDelete.count

        // Delete associated remarks
        for blockID in blockIDs {
            let descriptor = FetchDescriptor<Remark>(
                predicate: #Predicate<Remark> { $0.timeBlockID == blockID }
            )
            if let remarks = try? modelContext.fetch(descriptor) {
                for remark in remarks {
                    modelContext.delete(remark)
                }
            }
        }

        // Delete day notes in range
        try modelContext.delete(model: DayNote.self, where: #Predicate<DayNote> { $0.date < date })

        // Delete time blocks
        for block in blocksToDelete { modelContext.delete(block) }

        try modelContext.save()
        return count
    }
}
