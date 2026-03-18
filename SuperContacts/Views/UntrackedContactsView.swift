import SwiftUI
import SwiftData

struct UntrackedContactsView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var contactsService: ContactsService
    @EnvironmentObject private var locationService: LocationService
    
    let untrackedContacts: [SimpleContact]
    
    @State private var selectedContact: SimpleContact?
    @State private var showAddSheet = false
    @State private var dismissed: Set<String> = []
    
    private var visibleContacts: [SimpleContact] {
        untrackedContacts.filter { !dismissed.contains($0.id) }
    }
    
    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // Header
                headerSection
                
                if visibleContacts.isEmpty {
                    allDoneView
                } else {
                    contactList
                }
            }
            .navigationTitle("New Contacts")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Skip All") {
                        dismiss()
                    }
                }
            }
            .sheet(item: $selectedContact) { contact in
                QuickAddMeetingView(contact: contact) {
                    dismissed.insert(contact.id)
                    selectedContact = nil
                    if visibleContacts.isEmpty {
                        dismiss()
                    }
                }
                .environmentObject(locationService)
            }
        }
    }
    
    private var headerSection: some View {
        VStack(spacing: 8) {
            Image(systemName: "person.badge.plus")
                .font(.system(size: 36))
                .foregroundStyle(.blue)
            
            Text("You've added \(untrackedContacts.count) new contact\(untrackedContacts.count == 1 ? "" : "s")")
                .font(.headline)
            
            Text("Want to record when you met them?")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 20)
        .frame(maxWidth: .infinity)
        .background(Color(.systemGroupedBackground))
    }
    
    private var allDoneView: some View {
        VStack(spacing: 16) {
            Spacer()
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 60))
                .foregroundStyle(.green)
            Text("All caught up!")
                .font(.title3.bold())
            Button("Done") { dismiss() }
                .buttonStyle(.borderedProminent)
            Spacer()
        }
        .padding()
    }
    
    private var contactList: some View {
        List {
            ForEach(visibleContacts) { contact in
                HStack(spacing: 14) {
                    ZStack {
                        Circle()
                            .fill(avatarGradient(for: contact.fullName))
                            .frame(width: 44, height: 44)
                        Text(contact.initials)
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(.white)
                    }
                    
                    VStack(alignment: .leading, spacing: 2) {
                        Text(contact.fullName)
                            .font(.body.weight(.medium))
                        if let phone = contact.phoneNumber {
                            Text(phone)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    
                    Spacer()
                    
                    HStack(spacing: 12) {
                        Button {
                            selectedContact = contact
                        } label: {
                            Text("Log")
                                .font(.subheadline.weight(.semibold))
                                .padding(.horizontal, 16)
                                .padding(.vertical, 6)
                                .background(.blue)
                                .foregroundStyle(.white)
                                .clipShape(Capsule())
                        }
                        
                        Button {
                            withAnimation {
                                dismissed.insert(contact.id)
                                if visibleContacts.isEmpty {
                                    dismiss()
                                }
                            }
                        } label: {
                            Image(systemName: "xmark")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
                        }
                    }
                    .buttonStyle(.plain)
                }
                .padding(.vertical, 4)
            }
        }
        .listStyle(.insetGrouped)
    }
    
    private func avatarGradient(for name: String) -> LinearGradient {
        let hash = abs(name.hashValue)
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

// MARK: - Quick Add Meeting Sheet

struct QuickAddMeetingView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var locationService: LocationService
    
    let contact: SimpleContact
    let onSave: () -> Void
    
    @State private var meetingDate: Date = Date()
    @State private var locationName: String = ""
    @State private var locationDetails: String = ""
    @State private var notes: String = ""
    
    var body: some View {
        NavigationStack {
            Form {
                // Contact header
                Section {
                    HStack(spacing: 12) {
                        ZStack {
                            Circle()
                                .fill(.blue.gradient)
                                .frame(width: 48, height: 48)
                            Text(contact.initials)
                                .font(.system(size: 18, weight: .semibold))
                                .foregroundStyle(.white)
                        }
                        VStack(alignment: .leading) {
                            Text(contact.fullName)
                                .font(.headline)
                            if let phone = contact.phoneNumber {
                                Text(phone)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
                
                Section {
                    DatePicker("When?", selection: $meetingDate, displayedComponents: .date)
                }
                
                Section {
                    TextField("Where did you meet?", text: $locationName)
                } header: {
                    Text("Where?")
                }
                
                Section {
                    TextField("e.g. SXSW 2026, birthday party", text: $locationDetails, axis: .vertical)
                        .lineLimit(2...3)
                } header: {
                    Text("Location Details (optional)")
                }
                
                Section {
                    TextField("How did you meet?", text: $notes, axis: .vertical)
                        .lineLimit(2...4)
                } header: {
                    Text("Notes (optional)")
                }
            }
            .navigationTitle("Log Meeting")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                        .bold()
                }
            }
        }
    }
    
    private func save() {
        let meeting = MeetingContact(
            contactIdentifier: contact.id,
            firstName: contact.firstName,
            lastName: contact.lastName,
            meetingDate: meetingDate,
            meetingLocationName: locationName.isEmpty ? nil : locationName,
            locationDetails: locationDetails.isEmpty ? nil : locationDetails,
            notes: notes.isEmpty ? nil : notes
        )
        modelContext.insert(meeting)
        dismiss()
        onSave()
    }
}
