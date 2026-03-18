import SwiftUI
import SwiftData
import MapKit

struct AddMeetingView: View {
    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject private var contactsService: ContactsService
    @EnvironmentObject private var locationService: LocationService
    
    @State private var selectedContact: SimpleContact?
    @State private var meetingDate: Date = Date()
    @State private var locationName: String = ""
    @State private var locationDetails: String = ""
    @State private var meetingLatitude: Double?
    @State private var meetingLongitude: Double?
    @State private var notes: String = ""
    @State private var showContactPicker: Bool = false
    @State private var showSavedAlert: Bool = false
    @State private var isSaving: Bool = false
    @State private var hasAutoLocated: Bool = false
    
    var body: some View {
        NavigationStack {
            Form {
                // Contact Selection
                Section {
                    Button {
                        showContactPicker = true
                    } label: {
                        HStack {
                            if let contact = selectedContact {
                                ZStack {
                                    Circle()
                                        .fill(.blue.gradient)
                                        .frame(width: 40, height: 40)
                                    Text(contact.initials)
                                        .font(.system(size: 16, weight: .semibold))
                                        .foregroundStyle(.white)
                                }
                                
                                VStack(alignment: .leading) {
                                    Text(contact.fullName)
                                        .font(.body.weight(.medium))
                                        .foregroundStyle(.primary)
                                    if let phone = contact.phoneNumber {
                                        Text(phone)
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                }
                            } else {
                                Image(systemName: "person.crop.circle.badge.plus")
                                    .font(.title2)
                                    .foregroundStyle(.blue)
                                Text("Select Contact")
                                    .foregroundStyle(.blue)
                            }
                        }
                    }
                } header: {
                    Text("Who did you meet?")
                }
                
                // Date
                Section {
                    DatePicker("Meeting Date", selection: $meetingDate, displayedComponents: [.date])
                } header: {
                    Text("When did you meet?")
                }
                
                // Location — auto-detected
                Section {
                    // Auto-detected venue
                    if locationService.isLocating {
                        HStack {
                            ProgressView()
                            Text("Detecting your location...")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    } else if !locationName.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(.green)
                                Text(locationName)
                                    .font(.subheadline.weight(.medium))
                            }
                            
                            if let address = locationService.currentPlaceName, address != locationName {
                                HStack {
                                    Image(systemName: "mappin")
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                    Text(address)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                        
                        // Allow editing the auto-detected name
                        TextField("Edit venue name", text: $locationName)
                            .font(.subheadline)
                    } else if hasAutoLocated {
                        // Location found but no venue nearby
                        VStack(alignment: .leading, spacing: 6) {
                            if let address = locationService.currentPlaceName {
                                HStack {
                                    Image(systemName: "mappin.circle.fill")
                                        .foregroundStyle(.orange)
                                    Text(address)
                                        .font(.subheadline)
                                }
                            }
                            TextField("Enter venue or place name", text: $locationName)
                                .font(.subheadline)
                        }
                    }
                    
                    // Manual re-detect button
                    if hasAutoLocated {
                        Button {
                            locationService.getCurrentLocation()
                        } label: {
                            Label("Re-detect Location", systemImage: "location.fill")
                                .font(.subheadline)
                        }
                    }
                } header: {
                    Text("Where did you meet?")
                } footer: {
                    if !hasAutoLocated {
                        Text("Location will be auto-detected when you save.")
                    }
                }
                
                // Location Details
                Section {
                    TextField("e.g. SXSW 2026, Mike's birthday party", text: $locationDetails, axis: .vertical)
                        .lineLimit(2...4)
                } header: {
                    Text("Location Details (optional)")
                } footer: {
                    Text("Add context like an event name or occasion.")
                }
                
                // Notes
                Section {
                    TextField("How did you meet? Any context...", text: $notes, axis: .vertical)
                        .lineLimit(3...6)
                } header: {
                    Text("Notes (optional)")
                }
                
                // Save Button
                Section {
                    Button {
                        saveMeeting()
                    } label: {
                        HStack {
                            Spacer()
                            if isSaving {
                                ProgressView()
                            } else {
                                Label("Save Meeting", systemImage: "checkmark.circle.fill")
                                    .font(.headline)
                            }
                            Spacer()
                        }
                    }
                    .disabled(selectedContact == nil || isSaving)
                }
            }
            .navigationTitle("Add Meeting")
            .sheet(isPresented: $showContactPicker) {
                ContactPickerView(selectedContact: $selectedContact)
                    .environmentObject(contactsService)
            }
            .alert("Meeting Saved!", isPresented: $showSavedAlert) {
                Button("OK") { resetForm() }
            } message: {
                if let name = selectedContact?.fullName {
                    Text("Your meeting with \(name) has been recorded.")
                }
            }
            .task {
                // Auto-detect location on load
                if !hasAutoLocated {
                    if locationService.authorizationStatus == .notDetermined {
                        locationService.requestPermission()
                    }
                    if locationService.authorizationStatus == .authorizedWhenInUse || locationService.authorizationStatus == .authorizedAlways {
                        locationService.getCurrentLocation()
                    }
                }
            }
            .onChange(of: locationService.nearbyPlaceName) { _, newVenue in
                if let venue = newVenue {
                    locationName = venue
                    hasAutoLocated = true
                }
            }
            .onChange(of: locationService.currentPlaceName) { _, newPlace in
                if let loc = locationService.currentLocation {
                    meetingLatitude = loc.latitude
                    meetingLongitude = loc.longitude
                }
                if newPlace != nil {
                    hasAutoLocated = true
                    // If no venue was found, use the address
                    if locationName.isEmpty, let place = newPlace {
                        locationName = place
                    }
                }
            }
        }
    }
    
    private func saveMeeting() {
        guard let contact = selectedContact else { return }
        isSaving = true
        
        let meeting = MeetingContact(
            contactIdentifier: contact.id,
            firstName: contact.firstName,
            lastName: contact.lastName,
            meetingDate: meetingDate,
            meetingLatitude: meetingLatitude,
            meetingLongitude: meetingLongitude,
            meetingLocationName: locationName.isEmpty ? nil : locationName,
            locationDetails: locationDetails.isEmpty ? nil : locationDetails,
            notes: notes.isEmpty ? nil : notes
        )
        
        modelContext.insert(meeting)
        
        isSaving = false
        showSavedAlert = true
    }
    
    private func resetForm() {
        selectedContact = nil
        meetingDate = Date()
        locationName = ""
        locationDetails = ""
        meetingLatitude = nil
        meetingLongitude = nil
        notes = ""
        hasAutoLocated = false
    }
}

// MARK: - Contact Picker Sheet

struct ContactPickerView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var contactsService: ContactsService
    @Binding var selectedContact: SimpleContact?
    @State private var searchText = ""
    
    private var displayedContacts: [SimpleContact] {
        contactsService.searchContacts(query: searchText)
    }
    
    var body: some View {
        NavigationStack {
            Group {
                if contactsService.authorizationStatus != .authorized {
                    permissionView
                } else if contactsService.contacts.isEmpty {
                    VStack(spacing: 16) {
                        Image(systemName: "person.slash")
                            .font(.system(size: 60))
                            .foregroundStyle(.secondary)
                        Text("No Contacts Found")
                            .font(.title3.bold())
                    }
                } else {
                    contactsList
                }
            }
            .navigationTitle("Select Contact")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
            .searchable(text: $searchText, prompt: "Search contacts")
        }
    }
    
    private var permissionView: some View {
        VStack(spacing: 20) {
            Image(systemName: "person.crop.circle.badge.questionmark")
                .font(.system(size: 60))
                .foregroundStyle(.orange)
            
            Text("Contacts Access Required")
                .font(.title3.bold())
            
            Text("Contact Clue needs access to your contacts so you can record who you've met.")
                .font(.body)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            
            Button("Grant Access") {
                Task {
                    await contactsService.requestAccess()
                }
            }
            .buttonStyle(.borderedProminent)
        }
        .padding(40)
    }
    
    private var contactsList: some View {
        List(displayedContacts) { contact in
            Button {
                selectedContact = contact
                dismiss()
            } label: {
                HStack(spacing: 12) {
                    ZStack {
                        Circle()
                            .fill(.gray.opacity(0.2))
                            .frame(width: 40, height: 40)
                        
                        Text(contact.initials)
                            .font(.system(size: 15, weight: .medium))
                            .foregroundStyle(.primary)
                    }
                    
                    VStack(alignment: .leading, spacing: 2) {
                        Text(contact.fullName)
                            .font(.body)
                            .foregroundStyle(.primary)
                        
                        if let phone = contact.phoneNumber {
                            Text(phone)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
        .listStyle(.plain)
    }
}

#Preview {
    AddMeetingView()
        .modelContainer(for: MeetingContact.self, inMemory: true)
        .environmentObject(ContactsService())
        .environmentObject(LocationService())
}
