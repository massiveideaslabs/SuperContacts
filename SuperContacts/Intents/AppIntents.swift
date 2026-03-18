import AppIntents
import SwiftData
import Foundation

// MARK: - "Who did I meet recently?" Intent

struct RecentMeetingsIntent: AppIntent {
    static var title: LocalizedStringResource = "Who Did I Meet Recently?"
    static var description = IntentDescription("Shows contacts you met in the past week")
    static var openAppWhenRun: Bool = false
    
    @Parameter(title: "Number of Days", default: 7)
    var days: Int
    
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let container = try ModelContainer(for: MeetingContact.self)
        let context = ModelContext(container)
        
        let cutoff = Calendar.current.date(byAdding: .day, value: -days, to: Date()) ?? Date()
        let descriptor = FetchDescriptor<MeetingContact>(
            predicate: #Predicate { $0.meetingDate >= cutoff },
            sortBy: [SortDescriptor(\.meetingDate, order: .reverse)]
        )
        
        let meetings = try context.fetch(descriptor)
        
        guard !meetings.isEmpty else {
            return .result(dialog: "You haven't met anyone in the past \(days) days.")
        }
        
        let names = meetings.prefix(10).map { meeting in
            let location = meeting.meetingLocationName.map { " at \($0)" } ?? ""
            let date = meeting.meetingDate.formatted(date: .abbreviated, time: .omitted)
            return "• \(meeting.fullName)\(location) (\(date))"
        }.joined(separator: "\n")
        
        let count = meetings.count
        let header = count == 1
            ? "You met 1 person in the past \(days) days:"
            : "You met \(count) people in the past \(days) days:"
        
        return .result(dialog: "\(header)\n\(names)")
    }
}

// MARK: - "Who did I meet at [location]?" Intent

struct MeetingsAtLocationIntent: AppIntent {
    static var title: LocalizedStringResource = "Who Did I Meet At a Location?"
    static var description = IntentDescription("Shows contacts you met at a specific place or event")
    static var openAppWhenRun: Bool = false
    
    @Parameter(title: "Location or Event")
    var location: String
    
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let container = try ModelContainer(for: MeetingContact.self)
        let context = ModelContext(container)
        
        let descriptor = FetchDescriptor<MeetingContact>(
            sortBy: [SortDescriptor(\.meetingDate, order: .reverse)]
        )
        
        let allMeetings = try context.fetch(descriptor)
        let lowered = location.lowercased()
        
        let matches = allMeetings.filter {
            ($0.meetingLocationName?.lowercased().contains(lowered) ?? false) ||
            ($0.locationDetails?.lowercased().contains(lowered) ?? false)
        }
        
        guard !matches.isEmpty else {
            return .result(dialog: "I couldn't find anyone you met at \"\(location).\"")
        }
        
        let names = matches.prefix(10).map { meeting in
            let date = meeting.meetingDate.formatted(date: .abbreviated, time: .omitted)
            return "• \(meeting.fullName) (\(date))"
        }.joined(separator: "\n")
        
        let venue = matches.first?.meetingLocationName ?? location
        return .result(dialog: "You met \(matches.count) people at \(venue):\n\(names)")
    }
}

// MARK: - "How many contacts do I have?" Intent

struct ContactStatsIntent: AppIntent {
    static var title: LocalizedStringResource = "My Contact Stats"
    static var description = IntentDescription("Shows your Contact Clue statistics")
    static var openAppWhenRun: Bool = false
    
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let container = try ModelContainer(for: MeetingContact.self)
        let context = ModelContext(container)
        
        let descriptor = FetchDescriptor<MeetingContact>()
        let meetings = try context.fetch(descriptor)
        
        let venues = Set(meetings.compactMap { $0.meetingLocationName }).count
        let startOfMonth = Calendar.current.date(from: Calendar.current.dateComponents([.year, .month], from: Date()))!
        let thisMonth = meetings.filter { $0.meetingDate >= startOfMonth }.count
        
        let upcoming = meetings.filter {
            guard let followUp = $0.followUpDate else { return false }
            return followUp > Date() && !$0.followUpCompleted
        }.count
        
        return .result(dialog: """
        📊 Your Contact Clue Stats:
        • \(meetings.count) meetings logged
        • \(venues) unique venues
        • \(thisMonth) contacts met this month
        • \(upcoming) upcoming follow-ups
        """)
    }
}

// MARK: - Open App Intent

struct OpenSuperContactsIntent: AppIntent {
    static var title: LocalizedStringResource = "Open Contact Clue"
    static var description = IntentDescription("Opens the Contact Clue app")
    static var openAppWhenRun: Bool = true
    
    func perform() async throws -> some IntentResult {
        return .result()
    }
}

// MARK: - App Shortcuts Provider

struct SuperContactsShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: RecentMeetingsIntent(),
            phrases: [
                "Who did I meet recently in \(.applicationName)?",
                "Who did I meet this week in \(.applicationName)?",
                "Recent contacts in \(.applicationName)",
                "Show recent meetings in \(.applicationName)"
            ],
            shortTitle: "Recent Meetings",
            systemImageName: "person.2.fill"
        )
        
        AppShortcut(
            intent: MeetingsAtLocationIntent(),
            phrases: [
                "Who did I meet at a location in \(.applicationName)?",
                "Contacts from a place in \(.applicationName)",
                "People I met at a venue in \(.applicationName)"
            ],
            shortTitle: "Meetings at Location",
            systemImageName: "mappin.circle.fill"
        )
        
        AppShortcut(
            intent: ContactStatsIntent(),
            phrases: [
                "My contact stats in \(.applicationName)",
                "How many contacts in \(.applicationName)?",
                "Show my stats in \(.applicationName)"
            ],
            shortTitle: "Contact Stats",
            systemImageName: "chart.bar.fill"
        )
        
        AppShortcut(
            intent: OpenSuperContactsIntent(),
            phrases: [
                "Open \(.applicationName)",
                "Launch \(.applicationName)"
            ],
            shortTitle: "Open App",
            systemImageName: "app"
        )
    }
}
