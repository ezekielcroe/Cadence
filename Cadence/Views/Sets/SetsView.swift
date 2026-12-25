//
//  SetsView.swift
//  Cadence
//
//  A hub with three destinations: activity sets, the library and schedules.
//

import SwiftUI
import SwiftData

struct SetsView: View {
    @Query private var activitySets:      [ActivitySet]
    @Query(sort: \Activity.sortOrder) private var allActivities: [Activity]
    @Query private var schedules:         [TimeBlockRule]

    var body: some View {
        NavigationStack {
            List {

                // MARK: - Activity Sets
                NavigationLink {
                    ActivitySetsView()
                } label: {
                    HStack(spacing: 14) {
                        Image(systemName: "square.stack.3d.up.fill")
                            .font(.title3)
                            .foregroundStyle(Color.accent)
                            .frame(width: 32)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Activity Sets")
                                .font(.body)
                            Text("\(activitySets.count) set\(activitySets.count == 1 ? "" : "s")")
                                .font(.caption)
                                .foregroundStyle(.inkSoft)
                        }
                    }
                }

                // MARK: - Schedules
                NavigationLink {
                    SchedulesView()
                } label: {
                    HStack(spacing: 14) {
                        Image(systemName: "calendar.badge.clock")
                            .font(.title3)
                            .foregroundStyle(Color.amber)
                            .frame(width: 32)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Schedules")
                                .font(.body)
                            Text(schedules.isEmpty
                                 ? "No schedules"
                                 : "\(schedules.count) schedule\(schedules.count == 1 ? "" : "s")")
                                .font(.caption)
                                .foregroundStyle(.inkSoft)
                        }
                    }
                }

                // MARK: - Activity Library
                NavigationLink {
                    ActivityLibraryView()
                } label: {
                    HStack(spacing: 14) {
                        Image(systemName: "list.bullet.rectangle.portrait.fill")
                            .font(.title3)
                            .foregroundStyle(Color.dusk)
                            .frame(width: 32)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Activity Library")
                                .font(.body)
                            Text("\(allActivities.count) activit\(allActivities.count == 1 ? "y" : "ies")")
                                .font(.caption)
                                .foregroundStyle(.inkSoft)
                        }
                    }
                }
            }
            .paper()
            .listStyle(.insetGrouped)
            .navigationTitle("Sets & Schedules")
        }
    }
}

#Preview {
    SetsView().modelContainer(try! CadenceSchema.makeContainer(inMemory: true))
}
