import SwiftUI
import SwiftData
import PhotosUI

struct EditContactView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var contactsService: ContactsService
    
    let contact: SimpleContact
    
    // Editable fields
    @State private var firstName: String
    @State private var lastName: String
    @State private var phoneEntries: [(label: String, value: String)]
    @State private var emailEntries: [(label: String, value: String)]
    @State private var company: String
    @State private var jobTitle: String
    @State private var url: String
    @State private var hasBirthday: Bool
    @State private var birthday: Date
    
    // Photo
    @State private var selectedPhoto: PhotosPickerItem?
    @State private var photoData: Data?
    
    @State private var isSaving = false
    
    init(contact: SimpleContact) {
        self.contact = contact
        _firstName = State(initialValue: contact.firstName)
        _lastName = State(initialValue: contact.lastName)
        
        let phones = contact.phoneNumbers.isEmpty
            ? [(label: "Mobile", value: "")]
            : contact.phoneNumbers.map { (label: $0.label, value: $0.value) }
        _phoneEntries = State(initialValue: phones)
        
        let emails = contact.emails.isEmpty
            ? [(label: "Home", value: "")]
            : contact.emails.map { (label: $0.label, value: $0.value) }
        _emailEntries = State(initialValue: emails)
        
        _company = State(initialValue: contact.company ?? "")
        _jobTitle = State(initialValue: contact.jobTitle ?? "")
        _url = State(initialValue: contact.urlString ?? "")
        
        if let bday = contact.birthday, let month = bday.month, let day = bday.day {
            _hasBirthday = State(initialValue: true)
            var components = DateComponents()
            components.month = month
            components.day = day
            components.year = bday.year ?? 2000
            _birthday = State(initialValue: Calendar.current.date(from: components) ?? Date())
        } else {
            _hasBirthday = State(initialValue: false)
            _birthday = State(initialValue: Date())
        }
        
        _photoData = State(initialValue: contact.thumbnailData)
    }
    
    var body: some View {
        NavigationStack {
            Form {
                photoSection
                phoneSection
                emailSection
                detailsSection
                birthdaySection
            }
            .navigationTitle("Edit Contact")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    if isSaving {
                        ProgressView()
                    } else {
                        Button("Save") { save() }
                            .bold()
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
    
    // MARK: - Sections
    
    private var photoSection: some View {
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
                                Text("Edit Photo")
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
        } header: {
            Text("Phone Numbers")
        }
    }
    
    private var emailSection: some View {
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
        } header: {
            Text("Email Addresses")
        }
    }
    
    private var detailsSection: some View {
        Section {
            TextField("Company", text: $company)
                .textContentType(.organizationName)
            TextField("Job Title", text: $jobTitle)
                .textContentType(.jobTitle)
            TextField("Website", text: $url)
                .textContentType(.URL)
                .keyboardType(.URL)
                .textInputAutocapitalization(.never)
        } header: {
            Text("Details")
        }
    }
    
    private var birthdaySection: some View {
        Section {
            Toggle("Birthday", isOn: $hasBirthday)
            if hasBirthday {
                DatePicker("Birthday", selection: $birthday, displayedComponents: .date)
            }
        }
    }
    
    // MARK: - Save
    
    private func save() {
        isSaving = true
        Task {
            let phones = phoneEntries.filter { !$0.value.isEmpty }
            let emails = emailEntries.filter { !$0.value.isEmpty }
            let birthdayComponents: DateComponents? = hasBirthday
                ? Calendar.current.dateComponents([.year, .month, .day], from: birthday)
                : nil
            
            let success = await contactsService.updateContact(
                identifier: contact.id,
                firstName: firstName,
                lastName: lastName,
                phones: phones.isEmpty ? nil : phones,
                emails: emails.isEmpty ? nil : emails,
                company: company.isEmpty ? nil : company,
                jobTitle: jobTitle.isEmpty ? nil : jobTitle,
                url: url.isEmpty ? nil : url,
                birthday: birthdayComponents,
                photoData: photoData
            )
            
            isSaving = false
            if success {
                dismiss()
            }
        }
    }
}
