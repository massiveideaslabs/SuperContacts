import SwiftUI
import SwiftData
import MapKit

// MARK: - Data Models

/// A cluster of meetings at the same venue/location
struct VenueCluster: Identifiable {
    let id = UUID()
    let coordinate: CLLocationCoordinate2D
    let venueName: String
    let meetings: [MeetingContact]
    
    var contactCount: Int { meetings.count }
    
    var dateRange: String {
        let dates = meetings.map(\.meetingDate).sorted()
        guard let first = dates.first, let last = dates.last else { return "" }
        if Calendar.current.isDate(first, inSameDayAs: last) {
            return first.formatted(date: .abbreviated, time: .omitted)
        }
        return "\(first.formatted(date: .abbreviated, time: .omitted)) – \(last.formatted(date: .abbreviated, time: .omitted))"
    }
}

// MARK: - Map View

struct MeetingMapView: View {
    @Query private var meetings: [MeetingContact]
    @Query(sort: \ContactGroup.createdDate, order: .reverse) private var groups: [ContactGroup]
    @EnvironmentObject private var contactsService: ContactsService
    
    // Map state
    @State private var cameraPosition: MapCameraPosition = .automatic
    @State private var selectedCluster: VenueCluster?
    @State private var mapStyle: MapStyleOption = .standard
    
    // Filters
    @State private var showDateFilter = false
    @State private var filterStartDate = Calendar.current.date(byAdding: .year, value: -1, to: Date()) ?? Date()
    @State private var filterEndDate = Date()
    @State private var isDateFilterActive = false
    @State private var searchText = ""
    @State private var activeTagFilter: String = "All"
    @State private var activeGroupFilter: String = "All"
    
    // View mode
    @State private var showListView = false
    @State private var isHeatMapMode = false
    
    // Filtered meetings
    private var filteredMeetings: [MeetingContact] {
        var result = meetings.filter { $0.coordinate != nil }
        
        // Date filter
        if isDateFilterActive {
            result = result.filter { $0.meetingDate >= filterStartDate && $0.meetingDate <= filterEndDate }
        }
        
        // Tag filter
        if activeTagFilter != "All" {
            result = result.filter { $0.tags.contains(activeTagFilter) }
        }
        
        // Group filter
        if activeGroupFilter != "All" {
            if let group = groups.first(where: { $0.name == activeGroupFilter }) {
                let ids = Set(group.contactIdentifiers)
                result = result.filter { ids.contains($0.contactIdentifier) }
            }
        }
        
        // Search filter
        if !searchText.isEmpty {
            let lowered = searchText.lowercased()
            result = result.filter {
                $0.fullName.lowercased().contains(lowered) ||
                ($0.meetingLocationName?.lowercased().contains(lowered) ?? false) ||
                ($0.locationDetails?.lowercased().contains(lowered) ?? false)
            }
        }
        
        return result
    }
    
    // Cluster meetings by venue
    private var venueClusters: [VenueCluster] {
        var clusters: [String: (coordinate: CLLocationCoordinate2D, meetings: [MeetingContact])] = [:]
        
        for meeting in filteredMeetings {
            guard let coord = meeting.coordinate else { continue }
            let key = meeting.meetingLocationName ?? "Unknown Location"
            
            if clusters[key] != nil {
                clusters[key]!.meetings.append(meeting)
            } else {
                clusters[key] = (coordinate: coord, meetings: [meeting])
            }
        }
        
        return clusters.map { key, value in
            VenueCluster(
                coordinate: value.coordinate,
                venueName: key,
                meetings: value.meetings.sorted { $0.meetingDate > $1.meetingDate }
            )
        }
    }
    
    // All unique tags
    private var allTags: [String] {
        let tags = meetings.flatMap { $0.tags }
        return Array(Set(tags)).sorted()
    }
    
    var body: some View {
        NavigationStack {
            ZStack {
                if filteredMeetings.isEmpty && !isDateFilterActive && searchText.isEmpty && activeTagFilter == "All" && activeGroupFilter == "All" {
                    emptyMapState
                } else if showListView {
                    venueLeaderboard
                } else {
                    mapContent
                }
            }
            .navigationTitle("Map")
            .searchable(text: $searchText, prompt: "Search locations or contacts")
            .toolbar { toolbarContent }
            .sheet(isPresented: $showDateFilter) {
                dateFilterSheet
            }
            .sheet(item: $selectedCluster) { cluster in
                clusterDetailSheet(cluster)
            }
        }
    }
    
    // MARK: - Empty State
    
    private var emptyMapState: some View {
        VStack(spacing: 20) {
            Image(systemName: "map.circle")
                .font(.system(size: 80))
                .foregroundStyle(.secondary)
            
            Text("No Locations Yet")
                .font(.title2.bold())
            
            Text("Record meetings with locations\nto see them on the map")
                .font(.body)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding()
    }
    
    // MARK: - Map Content
    
    private var mapContent: some View {
        ZStack(alignment: .top) {
            Map(position: $cameraPosition) {
                if isHeatMapMode {
                    // Heat map circles
                    ForEach(venueClusters) { cluster in
                        let maxCount = venueClusters.map(\.contactCount).max() ?? 1
                        let intensity = Double(cluster.contactCount) / Double(maxCount)
                        let radius = 200 + (intensity * 600) // 200m to 800m
                        
                        MapCircle(center: cluster.coordinate, radius: radius)
                            .foregroundStyle(
                                heatColor(intensity: intensity).opacity(0.3 + intensity * 0.35)
                            )
                            .stroke(heatColor(intensity: intensity).opacity(0.6), lineWidth: 1)
                    }
                } else {
                    // Normal cluster pins
                    ForEach(venueClusters) { cluster in
                        Annotation(cluster.venueName, coordinate: cluster.coordinate) {
                            clusterPin(cluster)
                        }
                    }
                }
                UserAnnotation()
            }
            .mapStyle(mapStyle.style)
            .mapControls {
                MapUserLocationButton()
                MapCompass()
                MapScaleView()
            }
            
            // Filter chips
            if !allTags.isEmpty || !groups.isEmpty {
                filterBar
            }
            
            // Heat map legend
            if isHeatMapMode && !venueClusters.isEmpty {
                VStack {
                    Spacer()
                    HStack(spacing: 0) {
                        Text("Fewer")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                        LinearGradient(
                            colors: [.blue, .cyan, .green, .yellow, .orange, .red],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                        .frame(width: 120, height: 8)
                        .clipShape(Capsule())
                        .padding(.horizontal, 6)
                        Text("More")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(.ultraThinMaterial, in: Capsule())
                    .padding(.bottom, 8)
                }
            }
            
            // Results count
            if !isHeatMapMode && (isDateFilterActive || activeTagFilter != "All" || activeGroupFilter != "All" || !searchText.isEmpty) {
                VStack {
                    Spacer()
                    Text("\(filteredMeetings.count) meetings at \(venueClusters.count) venues")
                        .font(.caption.weight(.medium))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(.ultraThinMaterial, in: Capsule())
                        .padding(.bottom, 8)
                }
            }
        }
    }
    
    /// Returns a color from blue → red based on intensity (0.0 to 1.0)
    private func heatColor(intensity: Double) -> Color {
        let clamped = min(max(intensity, 0), 1)
        if clamped < 0.25 {
            return .blue
        } else if clamped < 0.5 {
            return .cyan
        } else if clamped < 0.7 {
            return .yellow
        } else if clamped < 0.85 {
            return .orange
        } else {
            return .red
        }
    }
    
    // MARK: - Cluster Pin
    
    private func clusterPin(_ cluster: VenueCluster) -> some View {
        Button {
            selectedCluster = cluster
        } label: {
            VStack(spacing: 2) {
                ZStack {
                    Circle()
                        .fill(.orange.gradient)
                        .frame(width: cluster.contactCount > 1 ? 40 : 32, height: cluster.contactCount > 1 ? 40 : 32)
                        .shadow(color: .orange.opacity(0.4), radius: 4, y: 2)
                    
                    if cluster.contactCount > 1 {
                        Text("\(cluster.contactCount)")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(.white)
                    } else {
                        Image(systemName: "person.fill")
                            .font(.system(size: 14))
                            .foregroundStyle(.white)
                    }
                }
                
                // Venue name label
                Text(cluster.venueName)
                    .font(.system(size: 10, weight: .medium))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(.ultraThinMaterial, in: Capsule())
                    .lineLimit(1)
            }
        }
    }
    
    // MARK: - Filter Bar
    
    private var filterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                // Tag filters
                if !allTags.isEmpty {
                    filterChip("All Tags", isActive: activeTagFilter == "All") {
                        activeTagFilter = "All"
                    }
                    ForEach(allTags, id: \.self) { tag in
                        filterChip(tag, isActive: activeTagFilter == tag) {
                            activeTagFilter = tag
                        }
                    }
                }
                
                // Group filters
                if !groups.isEmpty {
                    Divider().frame(height: 20)
                    filterChip("All Groups", isActive: activeGroupFilter == "All") {
                        activeGroupFilter = "All"
                    }
                    ForEach(groups) { group in
                        filterChip(group.name, isActive: activeGroupFilter == group.name, color: group.color) {
                            activeGroupFilter = group.name
                        }
                    }
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
        }
        .background(.ultraThinMaterial)
    }
    
    private func filterChip(_ label: String, isActive: Bool, color: Color = .accentColor, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(label)
                .font(.caption.weight(.medium))
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(isActive ? color : Color(.systemGray5), in: Capsule())
                .foregroundStyle(isActive ? .white : .primary)
        }
    }
    
    // MARK: - Toolbar
    
    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItem(placement: .primaryAction) {
            HStack(spacing: 12) {
                // Heat map toggle
                Button {
                    withAnimation { isHeatMapMode.toggle() }
                } label: {
                    Image(systemName: isHeatMapMode ? "flame.fill" : "flame")
                        .foregroundStyle(isHeatMapMode ? .orange : .accentColor)
                }
                
                // Map style toggle
                Menu {
                    ForEach(MapStyleOption.allCases, id: \.self) { style in
                        Button {
                            withAnimation { mapStyle = style }
                        } label: {
                            HStack {
                                Text(style.label)
                                if mapStyle == style { Image(systemName: "checkmark") }
                            }
                        }
                    }
                } label: {
                    Image(systemName: "map")
                }
                
                // Date filter
                Button {
                    showDateFilter = true
                } label: {
                    Image(systemName: isDateFilterActive ? "calendar.badge.checkmark" : "calendar")
                        .foregroundStyle(isDateFilterActive ? .orange : .accentColor)
                }
                
                // List/Map toggle
                Button {
                    withAnimation { showListView.toggle() }
                } label: {
                    Image(systemName: showListView ? "map.fill" : "list.bullet")
                }
            }
        }
    }
    
    // MARK: - Date Filter Sheet
    
    private var dateFilterSheet: some View {
        NavigationStack {
            Form {
                Section {
                    Toggle("Filter by Date", isOn: $isDateFilterActive)
                }
                
                if isDateFilterActive {
                    Section {
                        DatePicker("From", selection: $filterStartDate, displayedComponents: .date)
                        DatePicker("To", selection: $filterEndDate, displayedComponents: .date)
                    }
                    
                    Section {
                        // Quick date range buttons
                        Button("Past Week") { setDateRange(days: 7) }
                        Button("Past Month") { setDateRange(days: 30) }
                        Button("Past 3 Months") { setDateRange(days: 90) }
                        Button("Past Year") { setDateRange(days: 365) }
                    }
                }
            }
            .navigationTitle("Date Filter")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { showDateFilter = false }
                }
            }
        }
        .presentationDetents([.medium])
    }
    
    private func setDateRange(days: Int) {
        filterStartDate = Calendar.current.date(byAdding: .day, value: -days, to: Date()) ?? Date()
        filterEndDate = Date()
        isDateFilterActive = true
    }
    
    // MARK: - Cluster Detail Sheet
    
    private func clusterDetailSheet(_ cluster: VenueCluster) -> some View {
        NavigationStack {
            List {
                // Venue header
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        Label(cluster.venueName, systemImage: "mappin.circle.fill")
                            .font(.headline)
                        Text("\(cluster.contactCount) contacts · \(cluster.dateRange)")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 4)
                }
                
                // Contacts grouped by date
                let byDate = Dictionary(grouping: cluster.meetings) { meeting in
                    meeting.meetingDate.formatted(date: .abbreviated, time: .omitted)
                }
                let sortedDates = byDate.keys.sorted { a, b in
                    // Reverse chronological
                    let dateA = byDate[a]!.first!.meetingDate
                    let dateB = byDate[b]!.first!.meetingDate
                    return dateA > dateB
                }
                
                ForEach(sortedDates, id: \.self) { dateStr in
                    Section {
                        ForEach(byDate[dateStr]!, id: \.id) { meeting in
                            NavigationLink {
                                if let contact = contactsService.contacts.first(where: { $0.id == meeting.contactIdentifier }) {
                                    ContactDetailView(contact: contact)
                                }
                            } label: {
                                meetingRow(meeting)
                            }
                        }
                    } header: {
                        Text(dateStr)
                    }
                }
                
                // Meet again button
                Section {
                    Button {
                        setRemindersForCluster(cluster)
                    } label: {
                        Label("Remind to Meet Again (7 days)", systemImage: "bell.badge")
                    }
                }
            }
            .navigationTitle(cluster.venueName)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { selectedCluster = nil }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
    
    private func meetingRow(_ meeting: MeetingContact) -> some View {
        HStack(spacing: 12) {
            // Contact avatar
            let contact = contactsService.contacts.first(where: { $0.id == meeting.contactIdentifier })
            if let photoData = contact?.thumbnailData,
               let uiImage = UIImage(data: photoData) {
                Image(uiImage: uiImage)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 36, height: 36)
                    .clipShape(Circle())
            } else {
                ZStack {
                    Circle()
                        .fill(.gray.opacity(0.3))
                        .frame(width: 36, height: 36)
                    Text(String(meeting.fullName.prefix(2)).uppercased())
                        .font(.system(size: 12, weight: .semibold))
                }
            }
            
            VStack(alignment: .leading, spacing: 2) {
                Text(meeting.fullName)
                    .font(.body)
                if let event = meeting.locationDetails {
                    Text(event)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            
            Spacer()
            
            // Tags
            if !meeting.tags.isEmpty {
                Text(meeting.tags.first!)
                    .font(.caption2)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Color.accentColor.opacity(0.15), in: Capsule())
            }
        }
    }
    
    // MARK: - Venue Leaderboard (List View)
    
    private var venueLeaderboard: some View {
        List {
            let sorted = venueClusters.sorted { $0.contactCount > $1.contactCount }
            
            ForEach(Array(sorted.enumerated()), id: \.element.id) { index, cluster in
                Button {
                    selectedCluster = cluster
                } label: {
                    HStack(spacing: 14) {
                        // Rank badge
                        ZStack {
                            Circle()
                                .fill(rankColor(index))
                                .frame(width: 32, height: 32)
                            Text("\(index + 1)")
                                .font(.system(size: 14, weight: .bold))
                                .foregroundStyle(.white)
                        }
                        
                        VStack(alignment: .leading, spacing: 2) {
                            Text(cluster.venueName)
                                .font(.body.weight(.medium))
                                .foregroundStyle(.primary)
                            Text(cluster.dateRange)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        
                        Spacer()
                        
                        VStack(alignment: .trailing, spacing: 2) {
                            Text("\(cluster.contactCount)")
                                .font(.title3.weight(.bold))
                                .foregroundStyle(.orange)
                            Text("contacts")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
        }
        .listStyle(.plain)
    }
    
    private func rankColor(_ index: Int) -> Color {
        switch index {
        case 0: return .orange
        case 1: return .gray
        case 2: return .brown
        default: return Color(.systemGray3)
        }
    }
    
    // MARK: - Actions
    
    private func setRemindersForCluster(_ cluster: VenueCluster) {
        for meeting in cluster.meetings {
            meeting.followUpDate = Calendar.current.date(byAdding: .day, value: 7, to: Date())
            Task {
                await ReminderService.shared.scheduleFollowUp(
                    contactName: meeting.fullName,
                    contactId: meeting.contactIdentifier,
                    inDays: 7
                )
            }
        }
        selectedCluster = nil
    }
}

// MARK: - Map Style

enum MapStyleOption: String, CaseIterable {
    case standard = "Standard"
    case satellite = "Satellite"
    case hybrid = "Hybrid"
    
    var label: String { rawValue }
    
    var style: MapStyle {
        switch self {
        case .standard: return .standard(elevation: .realistic)
        case .satellite: return .imagery(elevation: .realistic)
        case .hybrid: return .hybrid(elevation: .realistic)
        }
    }
}

#Preview {
    MeetingMapView()
        .modelContainer(for: [MeetingContact.self, ContactGroup.self], inMemory: true)
        .environmentObject(ContactsService())
}
