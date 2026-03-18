import WidgetKit
import SwiftUI
import SwiftData

// MARK: - Timeline Entry

struct ContactWidgetEntry: TimelineEntry {
    let date: Date
    let recentMeetings: [WidgetMeeting]
    let upcomingFollowUps: [WidgetMeeting]
}

struct WidgetMeeting: Identifiable {
    let id: String
    let name: String
    let location: String?
    let date: Date
    let isFollowUp: Bool
}

// MARK: - Timeline Provider

struct ContactWidgetProvider: TimelineProvider {
    func placeholder(in context: Context) -> ContactWidgetEntry {
        ContactWidgetEntry(
            date: Date(),
            recentMeetings: [
                WidgetMeeting(id: "1", name: "Jane Smith", location: "Coffee Shop", date: Date(), isFollowUp: false),
                WidgetMeeting(id: "2", name: "John Doe", location: "SXSW", date: Date(), isFollowUp: false)
            ],
            upcomingFollowUps: []
        )
    }
    
    func getSnapshot(in context: Context, completion: @escaping (ContactWidgetEntry) -> Void) {
        let entry = fetchEntry()
        completion(entry)
    }
    
    func getTimeline(in context: Context, completion: @escaping (Timeline<ContactWidgetEntry>) -> Void) {
        let entry = fetchEntry()
        // Refresh every hour
        let nextUpdate = Calendar.current.date(byAdding: .hour, value: 1, to: Date())!
        let timeline = Timeline(entries: [entry], policy: .after(nextUpdate))
        completion(timeline)
    }
    
    private func fetchEntry() -> ContactWidgetEntry {
        do {
            let container = try ModelContainer(for: MeetingContact.self)
            let context = ModelContext(container)
            
            // Recent meetings (past 7 days)
            let weekAgo = Calendar.current.date(byAdding: .day, value: -7, to: Date())!
            let recentDescriptor = FetchDescriptor<MeetingContact>(
                predicate: #Predicate { $0.meetingDate >= weekAgo },
                sortBy: [SortDescriptor(\.meetingDate, order: .reverse)]
            )
            let recent = (try? context.fetch(recentDescriptor)) ?? []
            
            // Upcoming follow-ups
            let now = Date()
            let nextWeek = Calendar.current.date(byAdding: .day, value: 7, to: now)!
            let followUpDescriptor = FetchDescriptor<MeetingContact>(
                predicate: #Predicate { meeting in
                    meeting.followUpDate != nil && meeting.followUpCompleted == false
                },
                sortBy: [SortDescriptor(\.followUpDate)]
            )
            let followUps = (try? context.fetch(followUpDescriptor))?.filter {
                guard let followDate = $0.followUpDate else { return false }
                return followDate >= now && followDate <= nextWeek
            } ?? []
            
            return ContactWidgetEntry(
                date: Date(),
                recentMeetings: recent.prefix(5).map {
                    WidgetMeeting(id: $0.contactIdentifier, name: $0.fullName, location: $0.meetingLocationName, date: $0.meetingDate, isFollowUp: false)
                },
                upcomingFollowUps: followUps.prefix(3).map {
                    WidgetMeeting(id: $0.contactIdentifier, name: $0.fullName, location: nil, date: $0.followUpDate ?? Date(), isFollowUp: true)
                }
            )
        } catch {
            return ContactWidgetEntry(date: Date(), recentMeetings: [], upcomingFollowUps: [])
        }
    }
}

// MARK: - Small Widget View

struct SmallWidgetView: View {
    let entry: ContactWidgetEntry
    
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Image(systemName: "person.2.fill")
                    .font(.caption2)
                    .foregroundStyle(.orange)
                Text("Recent")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
            
            if entry.recentMeetings.isEmpty {
                Spacer()
                Text("No recent\nmeetings")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                Spacer()
            } else {
                ForEach(entry.recentMeetings.prefix(3)) { meeting in
                    VStack(alignment: .leading, spacing: 1) {
                        Text(meeting.name)
                            .font(.caption.weight(.medium))
                            .lineLimit(1)
                        if let location = meeting.location {
                            Text(location)
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                    }
                }
            }
            
            Spacer(minLength: 0)
        }
        .padding(2)
    }
}

// MARK: - Medium Widget View

struct MediumWidgetView: View {
    let entry: ContactWidgetEntry
    
    var body: some View {
        HStack(spacing: 12) {
            // Recent meetings
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Image(systemName: "person.2.fill")
                        .font(.caption2)
                        .foregroundStyle(.orange)
                    Text("Recent")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
                
                if entry.recentMeetings.isEmpty {
                    Text("No recent meetings")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(entry.recentMeetings.prefix(3)) { meeting in
                        HStack(spacing: 4) {
                            Text(meeting.name)
                                .font(.caption.weight(.medium))
                                .lineLimit(1)
                            Spacer()
                            if let location = meeting.location {
                                Text(location)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                        }
                    }
                }
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity)
            
            Divider()
            
            // Follow-ups
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Image(systemName: "bell.fill")
                        .font(.caption2)
                        .foregroundStyle(.blue)
                    Text("Follow Up")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
                
                if entry.upcomingFollowUps.isEmpty {
                    Text("No upcoming\nfollow-ups")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(entry.upcomingFollowUps.prefix(3)) { followUp in
                        HStack(spacing: 4) {
                            Text(followUp.name)
                                .font(.caption.weight(.medium))
                                .lineLimit(1)
                            Spacer()
                            Text(followUp.date, style: .relative)
                                .font(.caption2)
                                .foregroundStyle(.orange)
                                .lineLimit(1)
                        }
                    }
                }
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity)
        }
        .padding(2)
    }
}

// MARK: - Widget Definition

struct SuperContactsWidget: Widget {
    let kind = "SuperContactsWidget"
    
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: ContactWidgetProvider()) { entry in
            Group {
                if #available(iOSApplicationExtension 17.0, *) {
                    WidgetContentView(entry: entry)
                        .containerBackground(.fill.tertiary, for: .widget)
                } else {
                    WidgetContentView(entry: entry)
                        .padding()
                        .background()
                }
            }
        }
        .configurationDisplayName("Contact Clue")
        .description("See recent contacts and upcoming follow-ups")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

struct WidgetContentView: View {
    @Environment(\.widgetFamily) var family
    let entry: ContactWidgetEntry
    
    var body: some View {
        switch family {
        case .systemSmall:
            SmallWidgetView(entry: entry)
        case .systemMedium:
            MediumWidgetView(entry: entry)
        default:
            SmallWidgetView(entry: entry)
        }
    }
}

// MARK: - Widget Bundle

@main
struct SuperContactsWidgetBundle: WidgetBundle {
    var body: some Widget {
        SuperContactsWidget()
    }
}
