import SwiftUI

/// A searchable contact picker for selecting who introduced you to a new contact
struct IntroducedByPickerView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var contactsService: ContactsService
    @Binding var selectedContact: SimpleContact?
    
    @State private var searchText = ""
    
    private var filteredContacts: [SimpleContact] {
        if searchText.isEmpty {
            return contactsService.contacts
        }
        return contactsService.contacts.filter {
            $0.fullName.localizedCaseInsensitiveContains(searchText)
        }
    }
    
    var body: some View {
        NavigationStack {
            List(filteredContacts) { contact in
                Button {
                    selectedContact = contact
                    HapticManager.selection()
                    dismiss()
                } label: {
                    HStack(spacing: 12) {
                        if let photoData = contact.thumbnailData,
                           let uiImage = UIImage(data: photoData) {
                            Image(uiImage: uiImage)
                                .resizable()
                                .scaledToFill()
                                .frame(width: 36, height: 36)
                                .clipShape(Circle())
                        } else {
                            Circle()
                                .fill(Color.blue.opacity(0.15))
                                .frame(width: 36, height: 36)
                                .overlay {
                                    Text(contact.initials)
                                        .font(.caption.bold())
                                        .foregroundStyle(.blue)
                                }
                        }
                        
                        VStack(alignment: .leading) {
                            Text(contact.fullName)
                                .foregroundStyle(.primary)
                            if let company = contact.company, !company.isEmpty {
                                Text(company)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
            .searchable(text: $searchText, prompt: "Search contacts")
            .navigationTitle("Introduced By")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
    }
}
