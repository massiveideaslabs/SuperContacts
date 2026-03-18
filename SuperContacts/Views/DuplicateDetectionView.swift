import SwiftUI
import SwiftData

struct DuplicateDetectionView: View {
    @EnvironmentObject private var contactsService: ContactsService
    @Query private var meetings: [MeetingContact]
    @Environment(\.modelContext) private var modelContext
    
    @State private var duplicateGroups: [[SimpleContact]] = []
    @State private var isScanning = false
    @State private var hasScanned = false
    
    var body: some View {
        List {
            if isScanning {
                Section {
                    HStack {
                        ProgressView()
                        Text("Scanning for duplicates...")
                            .padding(.leading, 8)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical)
                }
            } else if !hasScanned {
                Section {
                    VStack(spacing: 12) {
                        Image(systemName: "person.2.badge.gearshape")
                            .font(.system(size: 40))
                            .foregroundStyle(.secondary)
                        
                        Text("Find Duplicate Contacts")
                            .font(.headline)
                        
                        Text("Scan your contacts for entries with matching names or phone numbers.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                        
                        Button("Scan Now") {
                            scanForDuplicates()
                        }
                        .buttonStyle(.borderedProminent)
                    }
                    .padding(.vertical, 24)
                    .frame(maxWidth: .infinity)
                }
                .listRowBackground(Color.clear)
            } else if duplicateGroups.isEmpty {
                Section {
                    VStack(spacing: 12) {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 40))
                            .foregroundStyle(.green)
                        
                        Text("No Duplicates Found")
                            .font(.headline)
                        
                        Text("Your contacts look clean!")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 24)
                    .frame(maxWidth: .infinity)
                }
                .listRowBackground(Color.clear)
            } else {
                ForEach(0..<duplicateGroups.count, id: \.self) { groupIndex in
                    Section {
                        ForEach(duplicateGroups[groupIndex]) { contact in
                            HStack(spacing: 12) {
                                if let photoData = contact.thumbnailData,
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
                                        Text(contact.initials)
                                            .font(.system(size: 14, weight: .semibold))
                                    }
                                }
                                
                                VStack(alignment: .leading) {
                                    Text(contact.fullName)
                                        .font(.body)
                                    if let phone = contact.phoneNumber {
                                        Text(phone)
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                    if let company = contact.company {
                                        Text(company)
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                }
                            }
                        }
                        
                        // Merge button
                        Button {
                            mergeDuplicates(groupIndex: groupIndex)
                        } label: {
                            Label("Merge Meeting Records", systemImage: "arrow.triangle.merge")
                                .font(.subheadline)
                        }
                    } header: {
                        Text("Potential Match \(groupIndex + 1)")
                    }
                }
            }
        }
        .navigationTitle("Find Duplicates")
    }
    
    // MARK: - Scan Logic
    
    private func scanForDuplicates() {
        isScanning = true
        let contacts = contactsService.contacts
        
        Task.detached(priority: .userInitiated) {
            var groups: [[SimpleContact]] = []
            var processed = Set<String>()
            
            for i in 0..<contacts.count {
                guard !processed.contains(contacts[i].id) else { continue }
                var group: [SimpleContact] = [contacts[i]]
                
                for j in (i + 1)..<contacts.count {
                    guard !processed.contains(contacts[j].id) else { continue }
                    
                    if await self.isMatch(contacts[i], contacts[j]) {
                        group.append(contacts[j])
                        processed.insert(contacts[j].id)
                    }
                }
                
                if group.count > 1 {
                    groups.append(group)
                    processed.insert(contacts[i].id)
                }
            }
            
            let result = groups
            await MainActor.run {
                self.duplicateGroups = result
                self.isScanning = false
                self.hasScanned = true
            }
        }
    }
    
    private func isMatch(_ a: SimpleContact, _ b: SimpleContact) -> Bool {
        // Match by normalized name
        let nameA = a.fullName.lowercased().trimmingCharacters(in: .whitespaces)
        let nameB = b.fullName.lowercased().trimmingCharacters(in: .whitespaces)
        if !nameA.isEmpty && nameA == nameB {
            return true
        }
        
        // Match by phone number (normalize: remove non-digits)
        let phonesA = Set(a.phoneNumbers.map { $0.value.filter { $0.isNumber } })
        let phonesB = Set(b.phoneNumbers.map { $0.value.filter { $0.isNumber } })
        let phoneOverlap = phonesA.intersection(phonesB).filter { !$0.isEmpty }
        if !phoneOverlap.isEmpty {
            return true
        }
        
        // Match by email
        let emailsA = Set(a.emails.map { $0.value.lowercased() })
        let emailsB = Set(b.emails.map { $0.value.lowercased() })
        let emailOverlap = emailsA.intersection(emailsB).filter { !$0.isEmpty }
        if !emailOverlap.isEmpty {
            return true
        }
        
        return false
    }
    
    // MARK: - Merge
    
    /// Keeps the first contact's meeting record and merges tags/notes from duplicates
    private func mergeDuplicates(groupIndex: Int) {
        guard groupIndex < duplicateGroups.count else { return }
        let group = duplicateGroups[groupIndex]
        guard group.count > 1 else { return }
        
        let meetingMap = Dictionary(uniqueKeysWithValues: meetings.compactMap { m -> (String, MeetingContact)? in
            return (m.contactIdentifier, m)
        })
        
        let primaryId = group[0].id
        let primaryMeeting = meetingMap[primaryId]
        
        // Merge tags and notes from other contacts into the primary
        for i in 1..<group.count {
            let otherId = group[i].id
            if let otherMeeting = meetingMap[otherId] {
                // Merge tags
                if let primary = primaryMeeting {
                    let existingTags = Set(primary.tags)
                    for tag in otherMeeting.tags where !existingTags.contains(tag) {
                        var tags = primary.tags
                        tags.append(tag)
                        primary.tags = tags
                    }
                    
                    // Merge notes
                    if let otherNotes = otherMeeting.notes, !otherNotes.isEmpty {
                        let currentNotes = primary.notes ?? ""
                        if !currentNotes.contains(otherNotes) {
                            primary.notes = currentNotes.isEmpty ? otherNotes : "\(currentNotes)\n---\n\(otherNotes)"
                        }
                    }
                }
                
                // Delete the duplicate's meeting record
                modelContext.delete(otherMeeting)
            }
        }
        
        // Remove this group from the list
        _ = withAnimation {
            duplicateGroups.remove(at: groupIndex)
        }
    }
}

#Preview {
    NavigationStack {
        DuplicateDetectionView()
    }
    .modelContainer(for: MeetingContact.self, inMemory: true)
    .environmentObject(ContactsService())
}
