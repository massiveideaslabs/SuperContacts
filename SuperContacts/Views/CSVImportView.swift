import SwiftUI
import SwiftData
import UniformTypeIdentifiers

struct CSVImportView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var contactsService: ContactsService
    
    @State private var showFilePicker = false
    @State private var importResults: ImportResults?
    @State private var isImporting = false
    @State private var errorMessage: String?
    
    var body: some View {
        NavigationStack {
            VStack(spacing: 24) {
                if let results = importResults {
                    resultsView(results)
                } else if isImporting {
                    importingView
                } else {
                    instructionsView
                }
            }
            .padding()
            .navigationTitle("Import Contacts")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .fileImporter(
                isPresented: $showFilePicker,
                allowedContentTypes: [UTType.commaSeparatedText, UTType.plainText],
                allowsMultipleSelection: false
            ) { result in
                handleFileImport(result)
            }
        }
    }
    
    // MARK: - Instructions
    
    private var instructionsView: some View {
        VStack(spacing: 20) {
            Image(systemName: "doc.text.fill")
                .font(.system(size: 60))
                .foregroundStyle(.blue)
            
            Text("Import from CSV")
                .font(.title2.bold())
            
            VStack(alignment: .leading, spacing: 8) {
                Text("Your CSV file should have headers matching these columns:")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                
                VStack(alignment: .leading, spacing: 4) {
                    csvColumnLabel("First Name", required: true)
                    csvColumnLabel("Last Name", required: true)
                    csvColumnLabel("Phone", required: false)
                    csvColumnLabel("Email", required: false)
                    csvColumnLabel("Company", required: false)
                    csvColumnLabel("Job Title", required: false)
                    csvColumnLabel("Date Met", required: false)
                    csvColumnLabel("Location", required: false)
                    csvColumnLabel("Event", required: false)
                    csvColumnLabel("Notes", required: false)
                    csvColumnLabel("Tags", required: false)
                }
                .padding()
                .background(Color(.systemGray6), in: RoundedRectangle(cornerRadius: 12))
            }
            
            Button {
                showFilePicker = true
            } label: {
                Label("Choose CSV File", systemImage: "folder")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
            }
            .buttonStyle(.borderedProminent)
            
            if let error = errorMessage {
                Text(error)
                    .font(.caption)
                    .foregroundStyle(.red)
                    .multilineTextAlignment(.center)
            }
        }
    }
    
    private func csvColumnLabel(_ name: String, required: Bool) -> some View {
        HStack(spacing: 6) {
            Image(systemName: required ? "asterisk" : "minus")
                .font(.caption2)
                .foregroundStyle(required ? .red : .secondary)
            Text(name)
                .font(.subheadline.monospaced())
            if required {
                Text("(required)")
                    .font(.caption2)
                    .foregroundStyle(.red)
            }
        }
    }
    
    // MARK: - Importing
    
    private var importingView: some View {
        VStack(spacing: 16) {
            ProgressView()
                .scaleEffect(1.5)
            Text("Importing contacts...")
                .font(.headline)
        }
    }
    
    // MARK: - Results
    
    private func resultsView(_ results: ImportResults) -> some View {
        VStack(spacing: 20) {
            Image(systemName: results.errors.isEmpty ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                .font(.system(size: 60))
                .foregroundStyle(results.errors.isEmpty ? .green : .orange)
            
            Text("Import Complete")
                .font(.title2.bold())
            
            VStack(spacing: 8) {
                HStack {
                    Text("Contacts created:")
                    Spacer()
                    Text("\(results.contactsCreated)")
                        .fontWeight(.semibold)
                }
                HStack {
                    Text("Meetings logged:")
                    Spacer()
                    Text("\(results.meetingsCreated)")
                        .fontWeight(.semibold)
                }
                if !results.errors.isEmpty {
                    HStack {
                        Text("Errors:")
                        Spacer()
                        Text("\(results.errors.count)")
                            .fontWeight(.semibold)
                            .foregroundStyle(.red)
                    }
                }
            }
            .padding()
            .background(Color(.systemGray6), in: RoundedRectangle(cornerRadius: 12))
            
            if !results.errors.isEmpty {
                ScrollView {
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(results.errors.prefix(10), id: \.self) { error in
                            Text("• \(error)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        if results.errors.count > 10 {
                            Text("...and \(results.errors.count - 10) more")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .frame(maxHeight: 120)
            }
            
            Button("Done") { dismiss() }
                .buttonStyle(.borderedProminent)
        }
    }
    
    // MARK: - Import Logic
    
    private func handleFileImport(_ result: Result<[URL], Error>) {
        switch result {
        case .success(let urls):
            guard let url = urls.first else { return }
            isImporting = true
            errorMessage = nil
            
            Task {
                let results = await importCSV(from: url)
                await MainActor.run {
                    importResults = results
                    isImporting = false
                }
            }
            
        case .failure(let error):
            errorMessage = "Could not open file: \(error.localizedDescription)"
        }
    }
    
    private func importCSV(from url: URL) async -> ImportResults {
        var results = ImportResults()
        
        guard url.startAccessingSecurityScopedResource() else {
            results.errors.append("Could not access file")
            return results
        }
        defer { url.stopAccessingSecurityScopedResource() }
        
        guard let content = try? String(contentsOf: url, encoding: .utf8) else {
            results.errors.append("Could not read file as text")
            return results
        }
        
        let rows = parseCSV(content)
        guard rows.count > 1 else {
            results.errors.append("File appears empty or has no data rows")
            return results
        }
        
        // Parse headers (normalize to lowercase)
        let headers = rows[0].map { $0.trimmingCharacters(in: .whitespaces).lowercased() }
        
        // Map column indices
        let firstNameIdx = headers.firstIndex(where: { $0 == "first name" || $0 == "firstname" || $0 == "first" })
        let lastNameIdx = headers.firstIndex(where: { $0 == "last name" || $0 == "lastname" || $0 == "last" })
        let phoneIdx = headers.firstIndex(where: { $0 == "phone" || $0 == "phone number" || $0 == "mobile" })
        let emailIdx = headers.firstIndex(where: { $0 == "email" || $0 == "e-mail" || $0 == "email address" })
        let companyIdx = headers.firstIndex(where: { $0 == "company" || $0 == "organization" || $0 == "org" })
        let jobTitleIdx = headers.firstIndex(where: { $0 == "job title" || $0 == "jobtitle" || $0 == "title" || $0 == "position" })
        let dateIdx = headers.firstIndex(where: { $0 == "date met" || $0 == "date" || $0 == "meeting date" })
        let locationIdx = headers.firstIndex(where: { $0 == "location" || $0 == "venue" || $0 == "place" })
        let eventIdx = headers.firstIndex(where: { $0 == "event" || $0 == "occasion" })
        let notesIdx = headers.firstIndex(where: { $0 == "notes" || $0 == "note" })
        let tagsIdx = headers.firstIndex(where: { $0 == "tags" || $0 == "tag" || $0 == "labels" })
        
        guard firstNameIdx != nil || lastNameIdx != nil else {
            results.errors.append("CSV must have 'First Name' and/or 'Last Name' columns")
            return results
        }
        
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "yyyy-MM-dd"
        let altDateFormatter = DateFormatter()
        altDateFormatter.dateFormat = "MM/dd/yyyy"
        
        // Process data rows
        for rowIndex in 1..<rows.count {
            let cols = rows[rowIndex]
            
            let firstName = safeGet(cols, firstNameIdx)
            let lastName = safeGet(cols, lastNameIdx)
            
            guard !firstName.isEmpty || !lastName.isEmpty else {
                results.errors.append("Row \(rowIndex + 1): No name found, skipped")
                continue
            }
            
            let phone = safeGet(cols, phoneIdx)
            let email = safeGet(cols, emailIdx)
            let company = safeGet(cols, companyIdx)
            let jobTitle = safeGet(cols, jobTitleIdx)
            let dateStr = safeGet(cols, dateIdx)
            let location = safeGet(cols, locationIdx)
            let event = safeGet(cols, eventIdx)
            let notes = safeGet(cols, notesIdx)
            let tagsStr = safeGet(cols, tagsIdx)
            
            // Create system contact
            let phones: [(label: String, value: String)]? = phone.isEmpty ? nil : [("Mobile", phone)]
            let emails: [(label: String, value: String)]? = email.isEmpty ? nil : [("Home", email)]
            
            guard let contactId = await contactsService.saveNewContact(
                firstName: firstName,
                lastName: lastName,
                phones: phones,
                emails: emails,
                company: company.isEmpty ? nil : company,
                jobTitle: jobTitle.isEmpty ? nil : jobTitle,
                url: nil,
                birthday: nil,
                photoData: nil
            ) else {
                results.errors.append("Row \(rowIndex + 1): Failed to save \(firstName) \(lastName)")
                continue
            }
            
            results.contactsCreated += 1
            
            // Parse date
            var meetingDate = Date()
            if !dateStr.isEmpty {
                if let d = dateFormatter.date(from: dateStr) {
                    meetingDate = d
                } else if let d = altDateFormatter.date(from: dateStr) {
                    meetingDate = d
                }
            }
            
            // Parse tags
            let tags = tagsStr.isEmpty ? [] : tagsStr.split(separator: ";").map { $0.trimmingCharacters(in: .whitespaces) }
            
            // Create meeting record
            let meeting = MeetingContact(
                contactIdentifier: contactId,
                firstName: firstName,
                lastName: lastName,
                meetingDate: meetingDate,
                meetingLatitude: nil,
                meetingLongitude: nil,
                meetingLocationName: location.isEmpty ? nil : location,
                locationDetails: event.isEmpty ? nil : event,
                notes: notes.isEmpty ? nil : notes
            )
            meeting.tags = tags
            
            await MainActor.run {
                modelContext.insert(meeting)
            }
            results.meetingsCreated += 1
        }
        
        // Refresh contacts to pick up the new ones
        await contactsService.fetchContacts()
        
        return results
    }
    
    // MARK: - CSV Parsing Helpers
    
    private func parseCSV(_ content: String) -> [[String]] {
        var rows: [[String]] = []
        var currentRow: [String] = []
        var currentField = ""
        var inQuotes = false
        
        for char in content {
            if char == "\"" {
                inQuotes.toggle()
            } else if char == "," && !inQuotes {
                currentRow.append(currentField.trimmingCharacters(in: .whitespaces))
                currentField = ""
            } else if (char == "\n" || char == "\r") && !inQuotes {
                if !currentField.isEmpty || !currentRow.isEmpty {
                    currentRow.append(currentField.trimmingCharacters(in: .whitespaces))
                    rows.append(currentRow)
                    currentRow = []
                    currentField = ""
                }
            } else {
                currentField.append(char)
            }
        }
        
        // Last row
        if !currentField.isEmpty || !currentRow.isEmpty {
            currentRow.append(currentField.trimmingCharacters(in: .whitespaces))
            rows.append(currentRow)
        }
        
        return rows
    }
    
    private func safeGet(_ cols: [String], _ index: Int?) -> String {
        guard let idx = index, idx < cols.count else { return "" }
        return cols[idx].trimmingCharacters(in: .whitespaces)
    }
}

// MARK: - Import Results

struct ImportResults {
    var contactsCreated = 0
    var meetingsCreated = 0
    var errors: [String] = []
}

#Preview {
    CSVImportView()
        .modelContainer(for: MeetingContact.self, inMemory: true)
        .environmentObject(ContactsService())
}
