import SwiftUI
import SwiftData

enum ContactSortOption: String, CaseIterable {
    case nameAsc = "Name (A→Z)"
    case nameDesc = "Name (Z→A)"
    case dateAsc = "Date Met (Oldest)"
    case dateDesc = "Date Met (Newest)"
    
    var icon: String {
        switch self {
        case .nameAsc: return "textformat.abc"
        case .nameDesc: return "textformat.abc"
        case .dateAsc: return "calendar"
        case .dateDesc: return "calendar"
        }
    }
}

struct ContactsListView: View {
    @Query private var meetings: [MeetingContact]
    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject private var contactsService: ContactsService
    @EnvironmentObject private var locationService: LocationService
    @State private var searchText = ""
    @State private var sortOption: ContactSortOption = .nameAsc
    @State private var showNewContact = false
    @State private var showSettings = false
    @State private var activeFilter: String = "All"
    
    // Batch selection
    @State private var isSelectMode = false
    @State private var selectedContactIds: Set<String> = []
    @State private var showBatchTagAlert = false
    @State private var batchTagText = ""
    @State private var showBatchGroupPicker = false
    @Query(sort: \ContactGroup.createdDate, order: .reverse) private var groups: [ContactGroup]
    
    // Merge system contacts with meeting data
    private var enrichedContacts: [EnrichedContact] {
        let meetingsByIdentifier = Dictionary(grouping: meetings, by: { $0.contactIdentifier })
        
        var result: [EnrichedContact] = []
        
        for contact in contactsService.contacts {
            let meeting = meetingsByIdentifier[contact.id]?.first
            result.append(EnrichedContact(
                contact: contact,
                meeting: meeting
            ))
        }
        
        return result
    }
    
    private var filteredContacts: [EnrichedContact] {
        // Apply text search
        var result: [EnrichedContact]
        if searchText.isEmpty {
            result = enrichedContacts
        } else {
            let lowered = searchText.lowercased()
            result = enrichedContacts.filter {
                $0.contact.fullName.lowercased().contains(lowered) ||
                ($0.contact.company?.lowercased().contains(lowered) ?? false) ||
                ($0.meeting?.meetingLocationName?.lowercased().contains(lowered) ?? false) ||
                ($0.meeting?.locationDetails?.lowercased().contains(lowered) ?? false) ||
                ($0.meeting?.notes?.lowercased().contains(lowered) ?? false) ||
                ($0.meeting?.tags.contains(where: { $0.lowercased().contains(lowered) }) ?? false)
            }
        }
        
        // Apply chip filter
        if activeFilter == "⭐ Favorites" {
            result = result.filter { $0.meeting?.isFavorite == true }
        } else if activeFilter != "All" {
            result = result.filter { $0.meeting?.tags.contains(activeFilter) == true }
        }
        
        return result.sorted { a, b in
            switch sortOption {
            case .nameAsc:
                return a.contact.fullName.localizedCaseInsensitiveCompare(b.contact.fullName) == .orderedAscending
            case .nameDesc:
                return a.contact.fullName.localizedCaseInsensitiveCompare(b.contact.fullName) == .orderedDescending
            case .dateAsc:
                let dateA = a.meeting?.meetingDate ?? Date.distantFuture
                let dateB = b.meeting?.meetingDate ?? Date.distantFuture
                return dateA < dateB
            case .dateDesc:
                let dateA = a.meeting?.meetingDate ?? Date.distantPast
                let dateB = b.meeting?.meetingDate ?? Date.distantPast
                return dateA > dateB
            }
        }
    }
    
    // Sections for alphabetical sorting
    private var alphabeticalSections: [(String, [EnrichedContact])] {
        let grouped = Dictionary(grouping: filteredContacts) { contact -> String in
            let first = contact.contact.fullName.prefix(1).uppercased()
            return first.isEmpty ? "#" : first
        }
        return grouped.sorted { $0.key < $1.key }
    }
    
    // Sections for date sorting
    private var dateSections: [(String, [EnrichedContact])] {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMMM yyyy"
        
        let grouped = Dictionary(grouping: filteredContacts) { contact -> String in
            guard let date = contact.meeting?.meetingDate else { return "Not Logged" }
            return formatter.string(from: date)
        }
        
        if sortOption == .dateDesc {
            return grouped.sorted { a, b in
                if a.key == "Not Logged" { return false }
                if b.key == "Not Logged" { return true }
                let dateA = filteredContacts.first { c in
                    guard let d = c.meeting?.meetingDate else { return false }
                    return formatter.string(from: d) == a.key
                }?.meeting?.meetingDate ?? Date.distantPast
                let dateB = filteredContacts.first { c in
                    guard let d = c.meeting?.meetingDate else { return false }
                    return formatter.string(from: d) == b.key
                }?.meeting?.meetingDate ?? Date.distantPast
                return dateA > dateB
            }
        } else {
            return grouped.sorted { a, b in
                if a.key == "Not Logged" { return false }
                if b.key == "Not Logged" { return true }
                let dateA = filteredContacts.first { c in
                    guard let d = c.meeting?.meetingDate else { return false }
                    return formatter.string(from: d) == a.key
                }?.meeting?.meetingDate ?? Date.distantFuture
                let dateB = filteredContacts.first { c in
                    guard let d = c.meeting?.meetingDate else { return false }
                    return formatter.string(from: d) == b.key
                }?.meeting?.meetingDate ?? Date.distantFuture
                return dateA < dateB
            }
        }
    }
    
    var body: some View {
        NavigationStack {
            Group {
                if contactsService.authorizationStatus != .authorized {
                    permissionView
                } else if contactsService.contacts.isEmpty {
                    emptyView
                } else {
                    contactsList
                }
            }
            .navigationTitle("Contacts")
            .searchable(text: $searchText, prompt: "Search by name, place, or tag")
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    HStack(spacing: 12) {
                        Button {
                            showSettings = true
                        } label: {
                            Image(systemName: "gearshape")
                        }
                        .accessibilityLabel("Settings")
                        if isSelectMode {
                            Button {
                                withAnimation {
                                    isSelectMode = false
                                    selectedContactIds.removeAll()
                                }
                            } label: {
                                Text("Cancel")
                            }
                            .accessibilityLabel("Cancel selection")
                        }
                    }
                }
                ToolbarItem(placement: .primaryAction) {
                    if !isSelectMode {
                        HStack(spacing: 12) {
                            Menu {
                                ForEach(ContactSortOption.allCases, id: \.self) { option in
                                    Button {
                                        withAnimation { sortOption = option }
                                    } label: {
                                        HStack {
                                            Text(option.rawValue)
                                            if sortOption == option {
                                                Image(systemName: "checkmark")
                                            }
                                        }
                                    }
                                }
                            } label: {
                                Image(systemName: "arrow.up.arrow.down.circle")
                            }
                            
                            Button {
                                showNewContact = true
                            } label: {
                                Image(systemName: "plus")
                            }
                        }
                    } else if !selectedContactIds.isEmpty {
                        Text("\(selectedContactIds.count) selected")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .safeAreaInset(edge: .bottom) {
                if isSelectMode && !selectedContactIds.isEmpty {
                    batchActionBar
                }
            }
            .sheet(isPresented: $showNewContact) {
                NewContactView()
                    .environmentObject(contactsService)
                    .environmentObject(locationService)
            }
            .sheet(isPresented: $showSettings) {
                SettingsView()
                    .environmentObject(contactsService)
                    .environmentObject(locationService)
            }
            .alert("Tag Selected Contacts", isPresented: $showBatchTagAlert) {
                TextField("Tag name", text: $batchTagText)
                Button("Cancel", role: .cancel) { batchTagText = "" }
                Button("Add Tag") { applyBatchTag() }
            } message: {
                Text("This tag will be added to \(selectedContactIds.count) contacts.")
            }
            .sheet(isPresented: $showBatchGroupPicker) {
                BatchGroupPicker(groups: groups, selectedCount: selectedContactIds.count) { group in
                    applyBatchGroup(group)
                }
            }
        }
    }
    
    private var permissionView: some View {
        VStack(spacing: 20) {
            Image(systemName: "person.crop.circle.badge.questionmark")
                .font(.system(size: 80))
                .foregroundStyle(.secondary)
            
            Text("Contacts Access Required")
                .font(.title2.bold())
            
            Text("Contact Clue needs access to your contacts to show them here.")
                .font(.body)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            
            Button("Grant Access") {
                Task { await contactsService.requestAccess() }
            }
            .buttonStyle(.borderedProminent)
        }
        .padding(40)
    }
    
    private var emptyView: some View {
        VStack(spacing: 20) {
            Image(systemName: "person.2.circle")
                .font(.system(size: 80))
                .foregroundStyle(.secondary)
            Text("No Contacts")
                .font(.title2.bold())
        }
        .padding()
    }
    
    private var contactsList: some View {
        VStack(spacing: 0) {
            filterChipBar
            List {
                let sections = (sortOption == .nameAsc || sortOption == .nameDesc) ? alphabeticalSections : dateSections
                
                ForEach(sections, id: \.0) { sectionTitle, sectionContacts in
                    Section {
                        ForEach(sectionContacts) { enriched in
                            if isSelectMode {
                                Button {
                                    if selectedContactIds.contains(enriched.contact.id) {
                                        selectedContactIds.remove(enriched.contact.id)
                                    } else {
                                        selectedContactIds.insert(enriched.contact.id)
                                    }
                                } label: {
                                    HStack {
                                        Image(systemName: selectedContactIds.contains(enriched.contact.id) ? "checkmark.circle.fill" : "circle")
                                            .foregroundStyle(selectedContactIds.contains(enriched.contact.id) ? Color.accentColor : .secondary)
                                            .font(.title3)
                                        ContactRow(enriched: enriched)
                                    }
                                }
                                .tint(.primary)
                            } else {
                                NavigationLink(destination: ContactDetailView(contact: enriched.contact)) {
                                    ContactRow(enriched: enriched)
                                }
                                .swipeActions(edge: .leading) {
                                    if let meeting = enriched.meeting {
                                        Button {
                                            withAnimation { meeting.isFavorite.toggle() }
                                            HapticManager.light()
                                        } label: {
                                            Label(meeting.isFavorite ? "Unfavorite" : "Favorite", systemImage: meeting.isFavorite ? "star.slash" : "star.fill")
                                        }
                                        .tint(.yellow)
                                    }
                                }
                                .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                    if let meeting = enriched.meeting {
                                        Button(role: .destructive) {
                                            modelContext.delete(meeting)
                                        } label: {
                                            Label("Delete", systemImage: "trash")
                                        }
                                        
                                        Button {
                                            let followUpDate = Calendar.current.date(byAdding: .day, value: 7, to: Date())!
                                            meeting.followUpDate = followUpDate
                                            Task {
                                                await ReminderService.shared.scheduleFollowUp(
                                                    contactName: meeting.fullName,
                                                    contactId: meeting.contactIdentifier,
                                                    inDays: 7
                                                )
                                            }
                                        } label: {
                                            Label("Remind", systemImage: "bell.fill")
                                        }
                                        .tint(.orange)
                                    }
                                }
                                .onLongPressGesture {
                                    if !isSelectMode {
                                        HapticManager.medium()
                                        withAnimation {
                                            isSelectMode = true
                                            selectedContactIds.insert(enriched.contact.id)
                                        }
                                    }
                                }
                            }
                        }
                    } header: {
                        Text(sectionTitle)
                            .font(.headline)
                    }
                }
            }
            .listStyle(.insetGrouped)
        }
    }
    
    // MARK: - Filter Chips
    
    private var allTags: [String] {
        let tagSets = meetings.map { $0.tags }
        let allTags = tagSets.flatMap { $0 }
        return Array(Set(allTags)).sorted()
    }
    
    private var filterOptions: [String] {
        var options = ["All", "⭐ Favorites"]
        options.append(contentsOf: allTags)
        return options
    }
    
    private var filterChipBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(filterOptions, id: \.self) { option in
                    Button {
                        withAnimation(.snappy) { activeFilter = option }
                    } label: {
                        Text(option)
                            .font(.subheadline.weight(.medium))
                            .padding(.horizontal, 14)
                            .padding(.vertical, 7)
                            .background(
                                Capsule().fill(activeFilter == option ? Color.accentColor : Color(.systemGray5))
                            )
                            .foregroundStyle(activeFilter == option ? .white : .primary)
                    }
                }
            }
            .padding(.horizontal)
            .padding(.vertical, 8)
        }
    }
    
    // MARK: - Batch Action Bar
    
    private var batchActionBar: some View {
        HStack(spacing: 0) {
            batchButton(icon: "tag.fill", label: "Tag", color: .blue) {
                showBatchTagAlert = true
            }
            batchButton(icon: "folder.fill", label: "Group", color: .indigo) {
                showBatchGroupPicker = true
            }
            batchButton(icon: "bell.fill", label: "Remind", color: .orange) {
                applyBatchRemind()
            }
            batchButton(icon: "trash.fill", label: "Delete", color: .red) {
                applyBatchDelete()
            }
        }
        .padding(.vertical, 8)
        .background(.ultraThinMaterial)
    }
    
    private func batchButton(icon: String, label: String, color: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 18))
                Text(label)
                    .font(.caption2)
            }
            .foregroundStyle(color)
            .frame(maxWidth: .infinity)
        }
    }
    
    // MARK: - Batch Methods
    
    /// Find existing meeting or create a new one for the contact
    private func findOrCreateMeeting(for contactId: String) -> MeetingContact {
        if let existing = meetings.first(where: { $0.contactIdentifier == contactId }) {
            return existing
        }
        let contact = contactsService.contacts.first(where: { $0.id == contactId })
        let meeting = MeetingContact(
            contactIdentifier: contactId,
            firstName: contact?.firstName ?? "",
            lastName: contact?.lastName ?? "",
            meetingDate: Date(),
            meetingLatitude: nil,
            meetingLongitude: nil,
            meetingLocationName: nil,
            locationDetails: nil,
            notes: nil
        )
        modelContext.insert(meeting)
        return meeting
    }
    
    private func applyBatchTag() {
        let tag = batchTagText.trimmingCharacters(in: .whitespaces)
        guard !tag.isEmpty else { return }
        
        for contactId in selectedContactIds {
            let meeting = findOrCreateMeeting(for: contactId)
            if !meeting.tags.contains(tag) {
                var tags = meeting.tags
                tags.append(tag)
                meeting.tags = tags
            }
        }
        
        batchTagText = ""
        HapticManager.success()
        withAnimation {
            isSelectMode = false
            selectedContactIds.removeAll()
        }
    }
    
    private func applyBatchGroup(_ group: ContactGroup) {
        for id in selectedContactIds {
            group.addContact(id)
        }
        withAnimation {
            isSelectMode = false
            selectedContactIds.removeAll()
        }
    }
    
    private func applyBatchRemind() {
        for contactId in selectedContactIds {
            let meeting = findOrCreateMeeting(for: contactId)
            meeting.followUpDate = Calendar.current.date(byAdding: .day, value: 7, to: Date())
            Task {
                await ReminderService.shared.scheduleFollowUp(
                    contactName: meeting.fullName,
                    contactId: meeting.contactIdentifier,
                    inDays: 7
                )
            }
        }
        withAnimation {
            isSelectMode = false
            selectedContactIds.removeAll()
        }
    }
    
    private func applyBatchDelete() {
        let toDelete = meetings.filter { selectedContactIds.contains($0.contactIdentifier) }
        for meeting in toDelete {
            modelContext.delete(meeting)
        }
        HapticManager.medium()
        withAnimation {
            isSelectMode = false
            selectedContactIds.removeAll()
        }
    }
}

// MARK: - Batch Group Picker

struct BatchGroupPicker: View {
    @Environment(\.dismiss) private var dismiss
    let groups: [ContactGroup]
    let selectedCount: Int
    let onSelect: (ContactGroup) -> Void
    
    var body: some View {
        NavigationStack {
            List(groups) { group in
                Button {
                    onSelect(group)
                    dismiss()
                } label: {
                    HStack(spacing: 12) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 6)
                                .fill(group.color)
                                .frame(width: 28, height: 28)
                            Image(systemName: group.iconName)
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(.white)
                        }
                        Text(group.name)
                            .foregroundStyle(.primary)
                    }
                }
            }
            .navigationTitle("Add to Group")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
    }
}

// MARK: - Enriched Contact (system contact + meeting data)

struct EnrichedContact: Identifiable {
    let contact: SimpleContact
    let meeting: MeetingContact?
    
    var id: String { contact.id }
}

// MARK: - Contact Row

struct ContactRow: View {
    let enriched: EnrichedContact
    
    var body: some View {
        HStack(spacing: 14) {
            // Avatar - show photo if available
            if let photoData = enriched.contact.thumbnailData,
               let uiImage = UIImage(data: photoData) {
                Image(uiImage: uiImage)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 44, height: 44)
                    .clipShape(Circle())
            } else {
                ZStack {
                    Circle()
                        .fill(avatarGradient)
                        .frame(width: 44, height: 44)
                    Text(enriched.contact.initials)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(.white)
                }
            }
            
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(enriched.contact.fullName)
                        .font(.body.weight(.medium))
                    if enriched.meeting?.isFavorite == true {
                        Image(systemName: "star.fill")
                            .font(.caption)
                            .foregroundStyle(.yellow)
                    }
                }
                if let meeting = enriched.meeting {
                    HStack(spacing: 4) {
                        Image(systemName: "calendar")
                            .font(.caption2)
                        Text("Met \(meeting.meetingDate.formatted(date: .abbreviated, time: .omitted))")
                            .font(.caption)
                    }
                    .foregroundStyle(.secondary)
                    
                    if let location = meeting.displayLocation {
                        HStack(spacing: 4) {
                            Image(systemName: "mappin")
                                .font(.caption2)
                            Text(location)
                                .font(.caption)
                                .lineLimit(1)
                        }
                        .foregroundStyle(.secondary)
                    }
                } else {
                    Text("Not logged yet")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                        .italic()
                }
            }
            
            Spacer()
        }
        .padding(.vertical, 2)
    }
    
    private var avatarGradient: LinearGradient {
        let hash = abs(enriched.contact.fullName.hashValue)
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
    ContactsListView()
        .modelContainer(for: MeetingContact.self, inMemory: true)
        .environmentObject(ContactsService())
}
