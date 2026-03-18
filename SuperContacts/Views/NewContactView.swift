import SwiftUI
import SwiftData
import PhotosUI

struct NewContactView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var contactsService: ContactsService
    @EnvironmentObject private var locationService: LocationService
    
    // Contact info
    @State private var firstName = ""
    @State private var lastName = ""
    @State private var phoneEntries: [(label: String, value: String)] = [("Mobile", "")]
    @State private var emailEntries: [(label: String, value: String)] = [("Home", "")]
    @State private var company = ""
    @State private var jobTitle = ""
    @State private var url = ""
    @State private var hasBirthday = false
    @State private var birthday = Date()
    
    // Photo
    @State private var selectedPhoto: PhotosPickerItem?
    @State private var photoData: Data?
    
    // Meeting info
    @State private var meetingDate = Date()
    @State private var locationName = ""
    @State private var locationDetails = ""
    @State private var meetingLatitude: Double?
    @State private var meetingLongitude: Double?
    @State private var notes = ""
    @State private var hasAutoLocated = false
    @State private var introducedByContact: SimpleContact?
    @State private var showIntroducedByPicker = false
    
    @State private var isSaving = false
    @State private var showCardScanner = false
    @AppStorage("autoDetectLocation") private var autoDetectLocation = true
    
    var body: some View {
        NavigationStack {
            Form {
                photoNameSection
                phoneSection
                meetingDateSection
                locationSection
                eventSection
                additionalInfoSection
                birthdaySection
                notesSection
                introducedBySection
            }
            .navigationTitle("New Contact")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    HStack {
                        Button("Cancel") { dismiss() }
                        Button {
                            showCardScanner = true
                        } label: {
                            Image(systemName: "camera.fill")
                        }
                        .accessibilityLabel("Scan business card")
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    if isSaving {
                        ProgressView()
                    } else {
                        Button("Save") { save() }
                            .bold()
                            .disabled(firstName.isEmpty && lastName.isEmpty)
                    }
                }
            }
            .sheet(isPresented: $showCardScanner) {
                BusinessCardScannerView { scannedData in
                    if !scannedData.firstName.isEmpty { firstName = scannedData.firstName }
                    if !scannedData.lastName.isEmpty { lastName = scannedData.lastName }
                    if !scannedData.phone.isEmpty {
                        if phoneEntries.first?.value.isEmpty == true {
                            phoneEntries[0].value = scannedData.phone
                        } else {
                            phoneEntries.append(("Work", scannedData.phone))
                        }
                    }
                    if !scannedData.email.isEmpty {
                        if emailEntries.first?.value.isEmpty == true {
                            emailEntries[0].value = scannedData.email
                        } else {
                            emailEntries.append(("Work", scannedData.email))
                        }
                    }
                    if !scannedData.company.isEmpty { company = scannedData.company }
                    if !scannedData.jobTitle.isEmpty { jobTitle = scannedData.jobTitle }
                }
            }
            .task {
                if autoDetectLocation {
                    let status = locationService.authorizationStatus
                    if status == .authorizedWhenInUse || status == .authorizedAlways {
                        locationService.getCurrentLocation()
                    } else if status == .notDetermined {
                        locationService.requestPermission()
                    }
                }
            }
            .onChange(of: locationService.authorizationStatus) { _, newStatus in
                if autoDetectLocation && (newStatus == .authorizedWhenInUse || newStatus == .authorizedAlways) {
                    locationService.getCurrentLocation()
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
                    
                    // Auto-fill event name from recent memory
                    if locationDetails.isEmpty,
                       let cachedEvent = EventMemoryService.shared.recallEvent(latitude: loc.latitude, longitude: loc.longitude) {
                        locationDetails = cachedEvent
                    }
                }
                if newPlace != nil {
                    hasAutoLocated = true
                    if locationName.isEmpty, let place = newPlace {
                        locationName = place
                        // Also try to recall by location name
                        if locationDetails.isEmpty,
                           let cachedEvent = EventMemoryService.shared.recallEvent(forLocationName: place) {
                            locationDetails = cachedEvent
                        }
                    }
                }
            }
            .onChange(of: selectedPhoto) { _, newItem in
                Task {
                    if let data = try? await newItem?.loadTransferable(type: Data.self) {
                        photoData = data
                    }
                }
            }
        }
    }
    
    // MARK: - Form Sections
    
    private var photoNameSection: some View {
        Section {
            HStack {
                Spacer()
                PhotosPicker(selection: $selectedPhoto, matching: .images) {
                    if let photoData = photoData,
                       let uiImage = UIImage(data: photoData) {
                        Image(uiImage: uiImage)
                            .resizable()
                            .scaledToFill()
                            .frame(width: 80, height: 80)
                            .clipShape(Circle())
                    } else {
                        ZStack {
                            Circle()
                                .fill(.gray.opacity(0.2))
                                .frame(width: 80, height: 80)
                            VStack(spacing: 4) {
                                Image(systemName: "camera.fill")
                                    .font(.title3)
                                Text("Add Photo")
                                    .font(.caption2)
                            }
                            .foregroundStyle(.secondary)
                        }
                    }
                }
                Spacer()
            }
            .listRowBackground(Color.clear)
            
            TextField("First Name", text: $firstName)
                .textContentType(.givenName)
            TextField("Last Name", text: $lastName)
                .textContentType(.familyName)
        }
    }
    
    private var phoneSection: some View {
        Section {
            ForEach(0..<phoneEntries.count, id: \.self) { index in
                HStack {
                    Menu {
                        ForEach(["Mobile", "Home", "Work", "Main", "Other"], id: \.self) { label in
                            Button(label) { phoneEntries[index].label = label }
                        }
                    } label: {
                        Text(phoneEntries[index].label)
                            .font(.subheadline)
                            .foregroundStyle(Color.accentColor)
                            .frame(width: 60, alignment: .leading)
                    }
                    TextField("Phone", text: $phoneEntries[index].value)
                        .textContentType(.telephoneNumber)
                        .keyboardType(.phonePad)
                }
            }
            Button {
                phoneEntries.append(("Mobile", ""))
            } label: {
                Label("Add Phone", systemImage: "plus.circle.fill")
                    .font(.subheadline)
            }
        }
    }
    
    private var meetingDateSection: some View {
        Section {
            DatePicker("Date Met", selection: $meetingDate, displayedComponents: .date)
        } header: {
            Text("When did you meet?")
        }
    }
    
    private var locationSection: some View {
        Section {
            if locationService.isLocating {
                HStack {
                    ProgressView()
                    Text("Detecting location...")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            } else if !locationName.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                        Text(locationName)
                            .font(.subheadline.weight(.medium))
                    }
                    if let address = locationService.currentPlaceName, address != locationName {
                        Text(address)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                TextField("Edit venue name", text: $locationName)
                    .font(.subheadline)
            } else if hasAutoLocated {
                if let address = locationService.currentPlaceName {
                    HStack {
                        Image(systemName: "mappin.circle.fill")
                            .foregroundStyle(.orange)
                        Text(address)
                            .font(.subheadline)
                    }
                }
                TextField("Enter venue or place name", text: $locationName)
            } else {
                TextField("Venue or place name", text: $locationName)
            }
            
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
        }
    }
    
    private var eventSection: some View {
        Section {
            TextField("e.g. SXSW 2026, birthday party", text: $locationDetails, axis: .vertical)
                .lineLimit(2...3)
        } header: {
            Text("Event / Occasion (optional)")
        }
    }
    
    private var additionalInfoSection: some View {
        Section {
            ForEach(0..<emailEntries.count, id: \.self) { index in
                HStack {
                    Menu {
                        ForEach(["Home", "Work", "Other"], id: \.self) { label in
                            Button(label) { emailEntries[index].label = label }
                        }
                    } label: {
                        Text(emailEntries[index].label)
                            .font(.subheadline)
                            .foregroundStyle(Color.accentColor)
                            .frame(width: 60, alignment: .leading)
                    }
                    TextField("Email", text: $emailEntries[index].value)
                        .textContentType(.emailAddress)
                        .keyboardType(.emailAddress)
                        .textInputAutocapitalization(.never)
                }
            }
            Button {
                emailEntries.append(("Home", ""))
            } label: {
                Label("Add Email", systemImage: "plus.circle.fill")
                    .font(.subheadline)
            }
            TextField("Company", text: $company)
                .textContentType(.organizationName)
            TextField("Job Title", text: $jobTitle)
                .textContentType(.jobTitle)
            TextField("Website", text: $url)
                .textContentType(.URL)
                .keyboardType(.URL)
                .textInputAutocapitalization(.never)
        } header: {
            Text("Additional Info")
        }
    }
    
    private var birthdaySection: some View {
        Section {
            Toggle("Add Birthday", isOn: $hasBirthday)
            if hasBirthday {
                DatePicker("Birthday", selection: $birthday, displayedComponents: .date)
            }
        }
    }
    
    private var notesSection: some View {
        Section {
            TextField("Any notes about this person...", text: $notes, axis: .vertical)
                .lineLimit(3...6)
        } header: {
            Text("Notes (optional)")
        }
    }
    
    private var introducedBySection: some View {
        Section {
            if let contact = introducedByContact {
                HStack {
                    Image(systemName: "person.line.dotted.person.fill")
                        .foregroundStyle(.blue)
                    Text(contact.fullName)
                    Spacer()
                    Button {
                        introducedByContact = nil
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                }
            } else {
                Button {
                    showIntroducedByPicker = true
                } label: {
                    Label("Select a Contact", systemImage: "person.line.dotted.person")
                }
            }
        } header: {
            Text("Introduced By (optional)")
        }
        .sheet(isPresented: $showIntroducedByPicker) {
            IntroducedByPickerView(selectedContact: $introducedByContact)
                .environmentObject(contactsService)
        }
    }
    
    private func save() {
        isSaving = true
        
        Task {
            // 1. Create the system contact
            let birthdayComponents: DateComponents? = hasBirthday ? Calendar.current.dateComponents([.year, .month, .day], from: birthday) : nil
            
            let phones = phoneEntries.filter { !$0.value.isEmpty }
            let emails = emailEntries.filter { !$0.value.isEmpty }
            
            guard let contactId = await contactsService.saveNewContact(
                firstName: firstName,
                lastName: lastName,
                phones: phones.isEmpty ? nil : phones,
                emails: emails.isEmpty ? nil : emails,
                company: company.isEmpty ? nil : company,
                jobTitle: jobTitle.isEmpty ? nil : jobTitle,
                url: url.isEmpty ? nil : url,
                birthday: birthdayComponents,
                photoData: photoData
            ) else {
                isSaving = false
                return
            }
            
            // 2. Create the meeting record
            let meeting = MeetingContact(
                contactIdentifier: contactId,
                firstName: firstName,
                lastName: lastName,
                meetingDate: meetingDate,
                meetingLatitude: meetingLatitude,
                meetingLongitude: meetingLongitude,
                meetingLocationName: locationName.isEmpty ? nil : locationName,
                locationDetails: locationDetails.isEmpty ? nil : locationDetails,
                notes: notes.isEmpty ? nil : notes,
                introducedByContactId: introducedByContact?.id,
                introducedByName: introducedByContact?.fullName
            )
            modelContext.insert(meeting)
            
            // Remember event for this location
            if let details = meeting.locationDetails, !details.isEmpty,
               let lat = meetingLatitude, let lon = meetingLongitude {
                EventMemoryService.shared.rememberEvent(
                    locationName: locationName.isEmpty ? "Unknown" : locationName,
                    eventName: details,
                    latitude: lat,
                    longitude: lon
                )
            }
            
            // 3. Auto-schedule reminder if enabled
            let autoReminders = UserDefaults.standard.bool(forKey: "autoRemindersEnabled")
            if autoReminders {
                let days = UserDefaults.standard.integer(forKey: "defaultReminderDays")
                let reminderDays = days > 0 ? days : 7
                meeting.followUpDate = Calendar.current.date(byAdding: .day, value: reminderDays, to: Date())
                await ReminderService.shared.scheduleFollowUp(
                    contactName: "\(firstName) \(lastName)".trimmingCharacters(in: .whitespaces),
                    contactId: contactId,
                    inDays: reminderDays
                )
            }
            
            isSaving = false
            HapticManager.success()
            dismiss()
        }
    }
}

#Preview {
    NewContactView()
        .modelContainer(for: MeetingContact.self, inMemory: true)
        .environmentObject(ContactsService())
        .environmentObject(LocationService())
}
