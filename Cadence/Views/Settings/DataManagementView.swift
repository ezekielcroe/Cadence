import SwiftUI
import SwiftData
import UniformTypeIdentifiers
import OSLog

// MARK: - Helper Model for Sheet

struct ShareableFile: Identifiable {
    let id  = UUID()
    let urls: [URL]
    /// Runs once the share sheet has closed, if the file was saved or sent.
    var onSaved: (() -> Void)? = nil
}

struct DataManagementView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \TimeBlock.startTime, order: .reverse) private var allBlocks: [TimeBlock]
    @Query(sort: \Remark.timestamp,    order: .forward)  private var allRemarks: [Remark]

    @State private var shareableFile:          ShareableFile?
    @State private var afterSharing:           (() -> Void)?
    @State private var exportOptions           = CSVExporter.ExportOptions()
    @State private var exportRemarksAsCSV      = false   // separate remarks table

    @State private var showingFileImporter     = false
    @State private var showingPruneConfirmation = false
    @State private var pruneDate:              Date = Date()
    @State private var restoreCount:           Int? = nil
    @State private var showingRestoreSuccess   = false
    @State private var failure:                String?

    @State private var selectedArchivePeriod   = ArchivePeriod.sixMonths

    enum ArchivePeriod: Int, CaseIterable {
        case oneMonth    = 1
        case threeMonths = 3
        case sixMonths   = 6
        case oneYear     = 12

        var label: String {
            switch self {
            case .oneMonth:    return "Older than 1 Month"
            case .threeMonths: return "Older than 3 Months"
            case .sixMonths:   return "Older than 6 Months"
            case .oneYear:     return "Older than 1 Year"
            }
        }

        var date: Date {
            Calendar.current.date(byAdding: .month, value: -self.rawValue, to: Date())!
        }
    }

    var body: some View {
        Form {

            // MARK: - CSV Export
            Section {
                VStack(alignment: .leading, spacing: 8) {
                    Label("Analysis Export (CSV)", systemImage: "tablecells")
                        .font(.headline)
                    Text("Export your data to CSV for analysis in Excel, Numbers, or Python. This does not remove data from the app.")
                        .font(.caption)
                        .foregroundStyle(.inkSoft)
                }
                .padding(.vertical, 4)

                DisclosureGroup("Export Options") {
                    Toggle("Include Remarks",     isOn: $exportOptions.includeRemarks)
                    Toggle("Include Tags",        isOn: $exportOptions.includeTags)
                    Toggle("Include Durations",   isOn: $exportOptions.includeDuration)
                    Toggle("Include Exact Times", isOn: $exportOptions.includeStartTime)
                    Divider()
                    Toggle("Also export Remarks as separate file", isOn: $exportRemarksAsCSV)
                        .font(.subheadline)
                }

                Button { generateCSV() } label: {
                    Text("Generate CSV File").frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(.action)
            } header: {
                SectionTitle("Analysis")
            }

            // MARK: - Backup & Restore
            Section {
                VStack(alignment: .leading, spacing: 8) {
                    Label("Data Archive (JSON)", systemImage: "archivebox")
                        .font(.headline)
                    Text("Create a full backup of your data including studies, notes, intentions and reflections. You can restore this later.")
                        .font(.caption)
                        .foregroundStyle(.inkSoft)
                }
                .padding(.vertical, 4)

                Button { generateFullArchive() } label: {
                    Text("Backup All Data")
                }

                Button { showingFileImporter = true } label: {
                    Text("Restore from Backup")
                }
            } header: {
                SectionTitle("Backup & Restore")
            }

            // MARK: - Storage Management
            Section {
                VStack(alignment: .leading, spacing: 8) {
                    Label("Free Up Space", systemImage: "trash")
                        .font(.headline)
                        .foregroundStyle(.red)
                    Text("Save old records to a file, then remove them from the app. Their notes, intentions and reflections are also removed, and your studies are kept. Nothing is removed unless you save or send the file.")
                        .font(.caption)
                        .foregroundStyle(.inkSoft)
                }
                .padding(.vertical, 4)

                Picker("Archive Range", selection: $selectedArchivePeriod) {
                    ForEach(ArchivePeriod.allCases, id: \.self) { period in
                        Text(period.label).tag(period)
                    }
                }

                Button(role: .destructive) { preparePrune() } label: {
                    Text("Archive & Delete Old Records")
                }
            } header: {
                SectionTitle("Storage Management")
            }
        }
        .paper()
        .navigationTitle("Data Management")
        .sheet(item: $shareableFile, onDismiss: {
            afterSharing?()
            afterSharing = nil
        }) { file in
            FileShareSheet(activityItems: file.urls) { saved in
                guard saved else { return }
                // The system may report this before or after the sheet closes.
                if shareableFile == nil {
                    file.onSaved?()
                } else {
                    afterSharing = file.onSaved
                    shareableFile = nil
                }
            }
            .presentationDetents([.medium, .large])
        }
        .fileImporter(isPresented: $showingFileImporter, allowedContentTypes: [.json]) { result in
            handleImport(result: result)
        }
        .alert("Delete Archived Records?", isPresented: $showingPruneConfirmation) {
            Button("Delete from App", role: .destructive) { finalizePrune() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Check that you can find the archive file first. Records from before \(pruneDate.formatted(date: .abbreviated, time: .omitted)) will be removed from Cadence, with their notes, intentions and reflections. Only the archive file can bring them back.")
        }
        .alert("Something Went Wrong", isPresented: Binding(
            get: { failure != nil }, set: { if !$0 { failure = nil } }
        )) {
            Button("Close", role: .cancel) {}
        } message: {
            Text(failure ?? "")
        }
        .alert("Restore Complete", isPresented: $showingRestoreSuccess) {
            Button("Close") {}
        } message: {
            if let count = restoreCount {
                Text("Successfully restored \(count) records.")
            }
        }
    }

    // MARK: - Actions

    private func report(_ message: String, _ error: Error) {
        Logger.store.error("\(message, privacy: .public) \(error.localizedDescription, privacy: .public)")
        failure = "\(message) \(error.localizedDescription)"
    }

    private func generateCSV() {
        let exporter = CSVExporter()

        // Primary blocks export — passes all remarks for inline columns
        let csvString = exporter.exportTimeBlocks(allBlocks, remarks: allRemarks, options: exportOptions)
        let filename  = exporter.generateFilename()

        do {
            var urls = [try exporter.saveToFile(csv: csvString, filename: filename)]
            if exportRemarksAsCSV && !allRemarks.isEmpty {
                let remarksCSV = exporter.exportRemarks(allRemarks, blocks: allBlocks)
                urls.append(try exporter.saveToFile(csv: remarksCSV,
                                                    filename: exporter.generateFilename(prefix: "cadence_remarks")))
            }
            shareableFile = ShareableFile(urls: urls)
        } catch {
            report("The CSV file couldn't be created.", error)
        }
    }

    private func generateFullArchive() {
        let manager = DataArchiveManager(modelContext: modelContext)
        do {
            let url = try manager.createArchive(olderThan: nil)
            shareableFile = ShareableFile(urls: [url])
        } catch {
            report("The backup couldn't be created.", error)
        }
    }

    private func preparePrune() {
        let manager = DataArchiveManager(modelContext: modelContext)
        pruneDate = selectedArchivePeriod.date
        do {
            let url = try manager.createArchive(olderThan: pruneDate)
            // Deleting is offered only once the archive has left the app.
            shareableFile = ShareableFile(urls: [url]) { showingPruneConfirmation = true }
        } catch {
            report("The archive couldn't be created, so nothing was deleted.", error)
        }
    }

    private func finalizePrune() {
        let manager = DataArchiveManager(modelContext: modelContext)
        do {
            _ = try manager.deleteRecords(olderThan: pruneDate)
        } catch {
            report("The old records couldn't be deleted.", error)
        }
    }

    private func handleImport(result: Result<URL, Error>) {
        switch result {
        case .success(let url):
            let manager = DataArchiveManager(modelContext: modelContext)
            do {
                let restored = try manager.restoreFromArchive(url: url)
                if restored.hasJournal { FullDayJournal.turnOn() }
                restoreCount = restored.records
                showingRestoreSuccess = true
            } catch {
                report("That file couldn't be restored. Check that it's a Cadence backup.", error)
            }
        case .failure(let error):
            report("That file couldn't be opened.", error)
        }
    }
}

// MARK: - File Share Sheet

struct FileShareSheet: UIViewControllerRepresentable {
    let activityItems: [Any]
    /// Called when the person finishes: true if they saved or sent the files.
    /// Copying doesn't qualify, since the clipboard is soon overwritten.
    var onFinish: (Bool) -> Void = { _ in }

    func makeUIViewController(context: Context) -> UIActivityViewController {
        let controller = UIActivityViewController(activityItems: activityItems, applicationActivities: nil)
        controller.completionWithItemsHandler = { activity, completed, _, _ in
            onFinish(completed && activity != .copyToPasteboard)
        }
        if let popover = controller.popoverPresentationController {
            popover.sourceView             = UIView()
            popover.permittedArrowDirections = []
        }
        return controller
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
