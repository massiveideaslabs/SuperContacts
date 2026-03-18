import SwiftUI
import SwiftData
import MapKit

struct ContactDetailView: View {
    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject private var contactsService: ContactsService
    @Query private var meetings: [MeetingContact]
    
    @State private var contact: SimpleContact
    
    init(contact: SimpleContact) {
        _contact = State(initialValue: contact)
    }
    
    // Find meeting for this contact
    private var meeting: MeetingContact? {
        meetings.first { $0.contactIdentifier == contact.id }
    }
    
    // Editing state
    @State private var isEditingMeeting = false
    @State private var editDate: Date = Date()
    @State private var editLocationName: String = ""
    @State private var editLocationDetails: String = ""
    @State private var editNotes: String = ""
    
    // Adding meeting for untracked contact
    @State private var showAddMeeting = false
    @State private var addDate: Date = Date()
    @State private var addLocationName: String = ""
    @State private var addLocationDetails: String = ""
    @State private var addNotes: String = ""
    
    @State private var showDeleteAlert = false
    @State private var showAddTag = false
    @State private var newTagText = ""
    @State private var showReminderMenu = false
    @State private var hasPendingReminder = false
    @State private var showEditContact = false
    @State private var shareURL: URL?
    
    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                headerSection
                contactInfoSection
                
                if let meeting = meeting {
                    favoriteAndTagsSection(meeting)
                    meetingSection(meeting)
                    
                    if meeting.coordinate != nil {
                        miniMapSection(meeting)
                    }
                    
                    if let notes = meeting.notes, !notes.isEmpty {
                        notesSection(notes)
                    }
                    
                    reminderSection(meeting)
                    introducedToSection
                    deleteButton
                } else {
                    noMeetingSection
                }
            }
            .padding()
        }
        .navigationTitle("Contact")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                HStack(spacing: 16) {
                    Button {
                        shareURL = ExportService.shared.exportSingleVCard(contact: contact)
                    } label: {
                        Image(systemName: "square.and.arrow.up")
                    }
                    .accessibilityLabel("Share contact")
                    Button {
                        showEditContact = true
                    } label: {
                        Text("Edit")
                    }
                    .accessibilityLabel("Edit contact")
                }
            }
        }
        .sheet(isPresented: $showEditContact, onDismiss: {
            // Refresh contact data after editing
            Task {
                await contactsService.fetchContacts()
                if let updated = contactsService.contacts.first(where: { $0.id == contact.id }) {
                    contact = updated
                }
            }
        }) {
            EditContactView(contact: contact)
                .environmentObject(contactsService)
        }
        .sheet(isPresented: .init(
            get: { shareURL != nil },
            set: { if !$0 { shareURL = nil } }
        )) {
            if let url = shareURL {
                ShareSheet(activityItems: [url])
            }
        }
    }
    
    // MARK: - Header
    
    private var headerSection: some View {
        VStack(spacing: 12) {
            if let photoData = contact.thumbnailData,
               let uiImage = UIImage(data: photoData) {
                Image(uiImage: uiImage)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 80, height: 80)
                    .clipShape(Circle())
                    .shadow(color: .primary.opacity(0.1), radius: 8, y: 4)
            } else {
                ZStack {
                    Circle()
                        .fill(avatarGradient)
                        .frame(width: 80, height: 80)
                    Text(contact.initials)
                        .font(.system(size: 32, weight: .bold))
                        .foregroundStyle(.white)
                }
                .shadow(color: .primary.opacity(0.1), radius: 8, y: 4)
            }
            
            Text(contact.fullName)
                .font(.title.bold())
            
            if let company = contact.company {
                Text(company)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.top, 8)
    }
    
    // MARK: - Contact Info
    
    private var contactInfoSection: some View {
        VStack(spacing: 12) {
            ForEach(contact.phoneNumbers, id: \.value) { phone in
                infoCard(icon: "phone.fill", iconColor: .green, title: phone.label, value: phone.value)
            }
            ForEach(contact.emails, id: \.value) { email in
                infoCard(icon: "envelope.fill", iconColor: .blue, title: email.label, value: email.value)
            }
            if let company = contact.company {
                infoCard(icon: "building.2.fill", iconColor: .indigo, title: "Company", value: company)
            }
            if let jobTitle = contact.jobTitle {
                infoCard(icon: "briefcase.fill", iconColor: .orange, title: "Job Title", value: jobTitle)
            }
            if let url = contact.urlString {
                infoCard(icon: "globe", iconColor: .teal, title: "Website", value: url)
            }
            if let birthday = contact.birthday,
               let month = birthday.month, let day = birthday.day {
                let year = birthday.year
                let dateStr = year != nil
                    ? "\(DateFormatter().monthSymbols[month - 1]) \(day), \(year!)"
                    : "\(DateFormatter().monthSymbols[month - 1]) \(day)"
                infoCard(icon: "gift.fill", iconColor: .pink, title: "Birthday", value: dateStr)
            }
        }
    }
    // MARK: - Favorites & Tags
    
    private func favoriteAndTagsSection(_ meeting: MeetingContact) -> some View {
        VStack(spacing: 12) {
            // Favorite toggle
            Button {
                withAnimation { meeting.isFavorite.toggle() }
                HapticManager.light()
            } label: {
                HStack {
                    Image(systemName: meeting.isFavorite ? "star.fill" : "star")
                        .foregroundStyle(meeting.isFavorite ? .yellow : .secondary)
                        .font(.title3)
                    Text(meeting.isFavorite ? "Favorited" : "Add to Favorites")
                        .font(.subheadline.weight(.medium))
                    Spacer()
                }
                .padding()
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
            }
            .buttonStyle(.plain)
            
            // Tags
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Tags")
                        .font(.headline)
                    Spacer()
                    Button {
                        showAddTag = true
                    } label: {
                        Image(systemName: "plus.circle.fill")
                            .font(.title3)
                    }
                }
                
                if meeting.tags.isEmpty {
                    Text("No tags yet")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                        .italic()
                } else {
                    FlowLayout(spacing: 8) {
                        ForEach(meeting.tags, id: \.self) { tag in
                            HStack(spacing: 4) {
                                Text(tag)
                                    .font(.subheadline)
                                Button {
                                    var tags = meeting.tags
                                    tags.removeAll { $0 == tag }
                                    meeting.tags = tags
                                } label: {
                                    Image(systemName: "xmark.circle.fill")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(Capsule().fill(Color.accentColor.opacity(0.15)))
                        }
                    }
                }
            }
        }
        .alert("Add Tag", isPresented: $showAddTag) {
            TextField("Tag name", text: $newTagText)
            Button("Add") {
                let tag = newTagText.trimmingCharacters(in: .whitespaces)
                if !tag.isEmpty {
                    var current = meeting.tags
                    if !current.contains(tag) {
                        current.append(tag)
                        meeting.tags = current
                    }
                }
                newTagText = ""
            }
            Button("Cancel", role: .cancel) { newTagText = "" }
        }
    }
    
    // MARK: - Meeting Section
    
    private func meetingSection(_ meeting: MeetingContact) -> some View {
        VStack(spacing: 12) {
            HStack {
                Text("Meeting Info")
                    .font(.headline)
                Spacer()
                Button(isEditingMeeting ? "Done" : "Edit") {
                    if isEditingMeeting {
                        saveMeetingEdits(meeting)
                    } else {
                        startEditingMeeting(meeting)
                    }
                    isEditingMeeting.toggle()
                }
            }
            
            if isEditingMeeting {
                // Editable fields
                VStack(spacing: 12) {
                    HStack {
                        Image(systemName: "calendar")
                            .foregroundStyle(.blue)
                            .frame(width: 28)
                        DatePicker("", selection: $editDate, displayedComponents: .date)
                    }
                    .padding()
                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
                    
                    HStack {
                        Image(systemName: "mappin.circle.fill")
                            .foregroundStyle(.orange)
                            .frame(width: 28)
                        TextField("Location name", text: $editLocationName)
                    }
                    .padding()
                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
                    
                    HStack {
                        Image(systemName: "text.bubble")
                            .foregroundStyle(.purple)
                            .frame(width: 28)
                        TextField("Event / occasion", text: $editLocationDetails)
                    }
                    .padding()
                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
                    
                    HStack(alignment: .top) {
                        Image(systemName: "note.text")
                            .foregroundStyle(.indigo)
                            .frame(width: 28)
                        TextField("Notes", text: $editNotes, axis: .vertical)
                            .lineLimit(3...6)
                    }
                    .padding()
                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
                }
            } else {
                // Display cards
                infoCard(
                    icon: "calendar",
                    iconColor: .blue,
                    title: "Date Met",
                    value: meeting.meetingDate.formatted(date: .long, time: .omitted)
                )
                
                if let locationName = meeting.meetingLocationName {
                    infoCard(
                        icon: "mappin.circle.fill",
                        iconColor: .orange,
                        title: "Location",
                        value: locationName
                    )
                }
                
                if let details = meeting.locationDetails, !details.isEmpty {
                    infoCard(
                        icon: "text.bubble",
                        iconColor: .purple,
                        title: "Event / Occasion",
                        value: details
                    )
                }
                
                if let introducedBy = meeting.introducedByName, !introducedBy.isEmpty {
                    infoCard(
                        icon: "person.line.dotted.person.fill",
                        iconColor: .cyan,
                        title: "Introduced By",
                        value: introducedBy
                    )
                }
                
                infoCard(
                    icon: "clock",
                    iconColor: .green,
                    title: "Time Since",
                    value: timeSince(meeting.meetingDate)
                )
            }
        }
    }
    
    // MARK: - No Meeting Data
    
    private var noMeetingSection: some View {
        VStack(spacing: 16) {
            if showAddMeeting {
                VStack(spacing: 12) {
                    HStack {
                        Text("Add Meeting Info")
                            .font(.headline)
                        Spacer()
                    }
                    
                    HStack {
                        Image(systemName: "calendar")
                            .foregroundStyle(.blue)
                            .frame(width: 28)
                        DatePicker("", selection: $addDate, displayedComponents: .date)
                    }
                    .padding()
                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
                    
                    HStack {
                        Image(systemName: "mappin.circle.fill")
                            .foregroundStyle(.orange)
                            .frame(width: 28)
                        TextField("Where did you meet?", text: $addLocationName)
                    }
                    .padding()
                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
                    
                    HStack {
                        Image(systemName: "text.bubble")
                            .foregroundStyle(.purple)
                            .frame(width: 28)
                        TextField("Event / occasion", text: $addLocationDetails)
                    }
                    .padding()
                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
                    
                    HStack(alignment: .top) {
                        Image(systemName: "note.text")
                            .foregroundStyle(.indigo)
                            .frame(width: 28)
                        TextField("Notes", text: $addNotes, axis: .vertical)
                            .lineLimit(3...6)
                    }
                    .padding()
                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
                    
                    HStack(spacing: 12) {
                        Button("Cancel") {
                            showAddMeeting = false
                        }
                        .buttonStyle(.bordered)
                        
                        Button("Save") {
                            saveNewMeeting()
                            showAddMeeting = false
                        }
                        .buttonStyle(.borderedProminent)
                    }
                    .padding(.top, 4)
                }
            } else {
                VStack(spacing: 12) {
                    Image(systemName: "questionmark.circle")
                        .font(.system(size: 40))
                        .foregroundStyle(.secondary)
                    
                    Text("No meeting info recorded")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    
                    Button {
                        showAddMeeting = true
                    } label: {
                        Label("Add Meeting Details", systemImage: "plus.circle.fill")
                    }
                    .buttonStyle(.borderedProminent)
                }
                .padding(.vertical, 20)
            }
        }
    }
    
    // MARK: - Mini Map
    
    @ViewBuilder
    private func miniMapSection(_ meeting: MeetingContact) -> some View {
        if let coord = meeting.coordinate {
            VStack(alignment: .leading, spacing: 8) {
                Text("Meeting Location")
                    .font(.headline)
                
                Map(initialPosition: .region(MKCoordinateRegion(
                    center: coord,
                    latitudinalMeters: 1000,
                    longitudinalMeters: 1000
                ))) {
                    Marker(meeting.fullName, coordinate: coord)
                        .tint(.orange)
                }
                .frame(height: 200)
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .allowsHitTesting(false)
                
                Button {
                    let mapItem = MKMapItem(placemark: MKPlacemark(coordinate: coord))
                    mapItem.name = meeting.meetingLocationName ?? meeting.fullName
                    mapItem.openInMaps()
                } label: {
                    Label("Open in Apple Maps", systemImage: "arrow.up.right.square")
                        .font(.subheadline)
                }
            }
        }
    }
    
    // MARK: - Notes
    
    private func notesSection(_ notes: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Notes")
                .font(.headline)
            Text(notes)
                .font(.body)
                .foregroundStyle(.secondary)
                .padding()
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
        }
    }
    
    // MARK: - Reminders
    
    private func reminderSection(_ meeting: MeetingContact) -> some View {
        VStack(spacing: 12) {
            HStack {
                Text("Follow Up")
                    .font(.headline)
                Spacer()
            }
            
            if meeting.followUpCompleted {
                HStack {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                    Text("Followed up ✓")
                        .font(.subheadline)
                    Spacer()
                    Button("Reset") {
                        meeting.followUpCompleted = false
                        meeting.followUpDate = nil
                    }
                    .font(.caption)
                }
                .padding()
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
            } else if hasPendingReminder, let date = meeting.followUpDate {
                HStack {
                    Image(systemName: "bell.fill")
                        .foregroundStyle(.orange)
                    VStack(alignment: .leading) {
                        Text("Reminder set")
                            .font(.subheadline.weight(.medium))
                        Text(date.formatted(date: .abbreviated, time: .omitted))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button("Cancel") {
                        ReminderService.shared.cancelReminder(for: meeting.contactIdentifier)
                        meeting.followUpDate = nil
                        hasPendingReminder = false
                    }
                    .font(.caption)
                    .foregroundStyle(.red)
                }
                .padding()
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
                
                Button {
                    meeting.followUpCompleted = true
                    ReminderService.shared.cancelReminder(for: meeting.contactIdentifier)
                    hasPendingReminder = false
                } label: {
                    Label("Mark as Followed Up", systemImage: "checkmark")
                        .font(.subheadline)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(.green)
            } else {
                HStack(spacing: 8) {
                    ForEach([1, 3, 7, 30], id: \.self) { days in
                        Button {
                            setReminder(for: meeting, days: days)
                        } label: {
                            VStack(spacing: 2) {
                                Text("\(days)")
                                    .font(.headline)
                                Text(days == 1 ? "day" : "days")
                                    .font(.caption2)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                        }
                        .buttonStyle(.bordered)
                    }
                }
                
                Text("Set a reminder to follow up")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }
        }
        .task {
            hasPendingReminder = await ReminderService.shared.hasPendingReminder(for: meeting.contactIdentifier)
        }
    }
    
    private func setReminder(for meeting: MeetingContact, days: Int) {
        let followUpDate = Calendar.current.date(byAdding: .day, value: days, to: Date())!
        meeting.followUpDate = followUpDate
        
        Task {
            await ReminderService.shared.scheduleFollowUp(
                contactName: meeting.fullName,
                contactId: meeting.contactIdentifier,
                inDays: days
            )
            hasPendingReminder = true
        }
    }
    
    // MARK: - Delete
    
    // MARK: - Introduced To
    
    @ViewBuilder
    private var introducedToSection: some View {
        let introduced = meetings.filter { $0.introducedByContactId == contact.id }
        
        if !introduced.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Image(systemName: "person.3.fill")
                        .foregroundStyle(.cyan)
                    Text("Introduced You To")
                        .font(.headline)
                }
                
                ForEach(introduced, id: \.contactIdentifier) { meeting in
                    let matchedContact = contactsService.contacts.first { $0.id == meeting.contactIdentifier }
                    
                    Button {
                        if matchedContact != nil {
                            // Navigate by pushing to that contact
                            // For now, show inline info
                        }
                    } label: {
                        HStack(spacing: 12) {
                            if let matched = matchedContact,
                               let photoData = matched.thumbnailData,
                               let uiImage = UIImage(data: photoData) {
                                Image(uiImage: uiImage)
                                    .resizable()
                                    .scaledToFill()
                                    .frame(width: 36, height: 36)
                                    .clipShape(Circle())
                            } else {
                                Circle()
                                    .fill(Color.cyan.opacity(0.15))
                                    .frame(width: 36, height: 36)
                                    .overlay {
                                        Text(String(meeting.firstName.prefix(1)) + String(meeting.lastName.prefix(1)))
                                            .font(.caption.bold())
                                            .foregroundStyle(.cyan)
                                    }
                            }
                            
                            VStack(alignment: .leading, spacing: 2) {
                                Text(meeting.fullName)
                                    .font(.subheadline.weight(.medium))
                                    .foregroundStyle(.primary)
                                Text(meeting.meetingDate.formatted(date: .abbreviated, time: .omitted))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            
                            Spacer()
                            
                            if let venue = meeting.meetingLocationName {
                                Text(venue)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                    
                    if meeting.contactIdentifier != introduced.last?.contactIdentifier {
                        Divider()
                    }
                }
            }
            .padding()
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
        }
    }
    
    private var deleteButton: some View {
        Button(role: .destructive) {
            showDeleteAlert = true
        } label: {
            Label("Remove Meeting Data", systemImage: "trash")
                .font(.body)
                .frame(maxWidth: .infinity)
                .padding()
        }
        .buttonStyle(.bordered)
        .tint(.red)
        .padding(.top, 8)
        .alert("Remove Meeting Data?", isPresented: $showDeleteAlert) {
            Button("Remove", role: .destructive) {
                if let meeting = meeting {
                    modelContext.delete(meeting)
                }
            }
            Button("Cancel", role: .cancel) { }
        } message: {
            Text("This will remove the meeting info for this contact. The contact itself will remain.")
        }
    }
    
    // MARK: - Helpers
    
    private func infoCard(icon: String, iconColor: Color, title: String, value: String) -> some View {
        HStack(spacing: 14) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundStyle(iconColor)
                .frame(width: 32)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(value)
                    .font(.body.weight(.medium))
            }
            Spacer()
        }
        .padding()
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
    }
    
    private var avatarGradient: LinearGradient {
        let hash = abs(contact.fullName.hashValue)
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
    
    private func timeSince(_ date: Date) -> String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .full
        return formatter.localizedString(for: date, relativeTo: Date())
    }
    
    private func startEditingMeeting(_ meeting: MeetingContact) {
        editDate = meeting.meetingDate
        editLocationName = meeting.meetingLocationName ?? ""
        editLocationDetails = meeting.locationDetails ?? ""
        editNotes = meeting.notes ?? ""
    }
    
    private func saveMeetingEdits(_ meeting: MeetingContact) {
        meeting.meetingDate = editDate
        meeting.meetingLocationName = editLocationName.isEmpty ? nil : editLocationName
        meeting.locationDetails = editLocationDetails.isEmpty ? nil : editLocationDetails
        meeting.notes = editNotes.isEmpty ? nil : editNotes
    }
    
    private func saveNewMeeting() {
        let meeting = MeetingContact(
            contactIdentifier: contact.id,
            firstName: contact.firstName,
            lastName: contact.lastName,
            meetingDate: addDate,
            meetingLocationName: addLocationName.isEmpty ? nil : addLocationName,
            locationDetails: addLocationDetails.isEmpty ? nil : addLocationDetails,
            notes: addNotes.isEmpty ? nil : addNotes
        )
        modelContext.insert(meeting)
    }
}

#Preview {
    NavigationStack {
        ContactDetailView(contact: SimpleContact(
            id: "preview",
            firstName: "John",
            lastName: "Doe",
            phoneNumbers: [LabeledValue(label: "Mobile", value: "+1 555-0123")],
            emails: [LabeledValue(label: "Home", value: "john@example.com")],
            company: "Acme Inc.",
            jobTitle: "Engineer",
            birthday: nil,
            urlString: nil,
            thumbnailData: nil
        ))
    }
    .modelContainer(for: MeetingContact.self, inMemory: true)
}
