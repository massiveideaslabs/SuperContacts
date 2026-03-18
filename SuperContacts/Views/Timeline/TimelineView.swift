import SwiftUI
import SwiftData

struct TimelineView: View {
    @Query(sort: \MeetingContact.meetingDate, order: .reverse) private var meetings: [MeetingContact]
    @State private var searchText = ""
    
    private var filteredMeetings: [MeetingContact] {
        guard !searchText.isEmpty else { return meetings }
        let lowered = searchText.lowercased()
        return meetings.filter {
            $0.fullName.lowercased().contains(lowered) ||
            ($0.meetingLocationName?.lowercased().contains(lowered) ?? false)
        }
    }
    
    private var groupedMeetings: [(String, [MeetingContact])] {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMMM yyyy"
        
        let grouped = Dictionary(grouping: filteredMeetings) { meeting in
            formatter.string(from: meeting.meetingDate)
        }
        
        return grouped.sorted { a, b in
            guard let dateA = filteredMeetings.first(where: { formatter.string(from: $0.meetingDate) == a.key })?.meetingDate,
                  let dateB = filteredMeetings.first(where: { formatter.string(from: $0.meetingDate) == b.key })?.meetingDate else {
                return false
            }
            return dateA > dateB
        }
    }
    
    var body: some View {
        NavigationStack {
            Group {
                if meetings.isEmpty {
                    emptyStateView
                } else {
                    meetingsList
                }
            }
            .navigationTitle("Timeline")
            .searchable(text: $searchText, prompt: "Search by name or place")
        }
    }
    
    private var emptyStateView: some View {
        VStack(spacing: 20) {
            Image(systemName: "person.2.circle")
                .font(.system(size: 80))
                .foregroundStyle(.secondary)
            
            Text("No Meetings Yet")
                .font(.title2.bold())
            
            Text("Tap the + tab to record\nwhen you met someone")
                .font(.body)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding()
    }
    
    private var meetingsList: some View {
        List {
            ForEach(groupedMeetings, id: \.0) { sectionTitle, sectionMeetings in
                Section {
                    ForEach(sectionMeetings) { meeting in
                        NavigationLink(destination: MeetingDetailView(meeting: meeting)) {
                            MeetingRow(meeting: meeting)
                        }
                    }
                } header: {
                    Text(sectionTitle)
                        .font(.headline)
                        .foregroundStyle(.primary)
                }
            }
        }
        .listStyle(.insetGrouped)
    }
}

struct MeetingRow: View {
    let meeting: MeetingContact
    
    var body: some View {
        HStack(spacing: 14) {
            // Avatar
            ZStack {
                Circle()
                    .fill(avatarGradient)
                    .frame(width: 48, height: 48)
                
                Text(meeting.initials)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(.white)
            }
            
            VStack(alignment: .leading, spacing: 4) {
                Text(meeting.fullName)
                    .font(.body.weight(.medium))
                
                HStack(spacing: 4) {
                    Image(systemName: "calendar")
                        .font(.caption2)
                    Text(meeting.meetingDate, style: .date)
                        .font(.caption)
                }
                .foregroundStyle(.secondary)
                
                if let location = meeting.meetingLocationName {
                    HStack(spacing: 4) {
                        Image(systemName: "mappin")
                            .font(.caption2)
                        Text(location)
                            .font(.caption)
                            .lineLimit(1)
                    }
                    .foregroundStyle(.secondary)
                }
            }
            
            Spacer()
        }
        .padding(.vertical, 4)
    }
    
    private var avatarGradient: LinearGradient {
        let hash = abs(meeting.fullName.hashValue)
        let hue = Double(hash % 360) / 360.0
        return LinearGradient(
            colors: [
                Color(hue: hue, saturation: 0.6, brightness: 0.85),
                Color(hue: (hue + 0.1).truncatingRemainder(dividingBy: 1.0), saturation: 0.7, brightness: 0.7)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
}

#Preview {
    TimelineView()
        .modelContainer(for: MeetingContact.self, inMemory: true)
}
