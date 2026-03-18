import SwiftUI
import SwiftData

struct GroupsListView: View {
    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject private var contactsService: ContactsService
    @Query(sort: \ContactGroup.createdDate, order: .reverse) private var groups: [ContactGroup]
    
    @State private var showCreateGroup = false
    @State private var newGroupName = ""
    @State private var selectedColorHex = "#007AFF"
    
    private let colorOptions: [(name: String, hex: String)] = [
        ("Blue", "#007AFF"),
        ("Purple", "#AF52DE"),
        ("Pink", "#FF2D55"),
        ("Red", "#FF3B30"),
        ("Orange", "#FF9500"),
        ("Yellow", "#FFCC00"),
        ("Green", "#34C759"),
        ("Teal", "#5AC8FA"),
        ("Gray", "#8E8E93")
    ]
    
    var body: some View {
        NavigationStack {
            List {
                if groups.isEmpty {
                    emptyState
                } else {
                    ForEach(groups) { group in
                        NavigationLink {
                            GroupDetailView(group: group)
                        } label: {
                            groupRow(group)
                        }
                    }
                    .onDelete(perform: deleteGroups)
                }
            }
            .navigationTitle("Groups")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        showCreateGroup = true
                    } label: {
                        Image(systemName: "plus")
                    }
                }
            }
            .alert("New Group", isPresented: $showCreateGroup) {
                TextField("Group name", text: $newGroupName)
                Button("Cancel", role: .cancel) { newGroupName = "" }
                Button("Create") {
                    createGroup()
                }
            } message: {
                Text("Enter a name for the new group.")
            }
        }
    }
    
    private var emptyState: some View {
        Section {
            VStack(spacing: 12) {
                Image(systemName: "folder.badge.plus")
                    .font(.system(size: 40))
                    .foregroundStyle(.secondary)
                
                Text("No Groups Yet")
                    .font(.headline)
                
                Text("Create groups to organize your contacts into curated lists.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .padding(.vertical, 32)
            .frame(maxWidth: .infinity)
        }
        .listRowBackground(Color.clear)
    }
    
    private func groupRow(_ group: ContactGroup) -> some View {
        HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 8)
                    .fill(group.color)
                    .frame(width: 36, height: 36)
                Image(systemName: group.iconName)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.white)
            }
            
            VStack(alignment: .leading, spacing: 2) {
                Text(group.name)
                    .font(.body.weight(.medium))
                Text("\(group.contactIdentifiers.count) contacts")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
    }
    
    private func createGroup() {
        guard !newGroupName.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        let group = ContactGroup(name: newGroupName.trimmingCharacters(in: .whitespaces), colorHex: selectedColorHex)
        modelContext.insert(group)
        newGroupName = ""
    }
    
    private func deleteGroups(at offsets: IndexSet) {
        for index in offsets {
            modelContext.delete(groups[index])
        }
    }
}

// MARK: - Group Detail

struct GroupDetailView: View {
    @EnvironmentObject private var contactsService: ContactsService
    @Query private var meetings: [MeetingContact]
    @Bindable var group: ContactGroup
    
    @State private var showAddContacts = false
    @State private var showEditName = false
    @State private var editedName = ""
    @State private var shareURL: URL?
    
    private var groupContacts: [SimpleContact] {
        let ids = Set(group.contactIdentifiers)
        return contactsService.contacts.filter { ids.contains($0.id) }
    }
    
    var body: some View {
        List {
            if groupContacts.isEmpty {
                Section {
                    VStack(spacing: 8) {
                        Text("No contacts in this group")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        Button("Add Contacts") {
                            showAddContacts = true
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical)
                }
                .listRowBackground(Color.clear)
            } else {
                Section {
                    ForEach(groupContacts) { contact in
                        NavigationLink(destination: ContactDetailView(contact: contact)) {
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
                                    if let company = contact.company {
                                        Text(company)
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                }
                            }
                        }
                    }
                    .onDelete(perform: removeContacts)
                } header: {
                    Text("\(groupContacts.count) contacts")
                }
            }
        }
        .navigationTitle(group.name)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                HStack(spacing: 16) {
                    if !groupContacts.isEmpty {
                        Menu {
                            Button {
                                shareURL = ExportService.shared.exportAsVCard(contacts: groupContacts)
                            } label: {
                                Label("Share as vCard", systemImage: "person.crop.rectangle")
                            }
                            Button {
                                shareURL = ExportService.shared.exportAsCSV(contacts: groupContacts, meetings: meetings)
                            } label: {
                                Label("Export as CSV", systemImage: "tablecells")
                            }
                        } label: {
                            Image(systemName: "square.and.arrow.up")
                        }
                    }
                    Button {
                        showAddContacts = true
                    } label: {
                        Image(systemName: "person.badge.plus")
                    }
                }
            }
        }
        .sheet(isPresented: $showAddContacts) {
            AddToGroupSheet(group: group, contacts: contactsService.contacts)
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
    
    private func removeContacts(at offsets: IndexSet) {
        let contacts = groupContacts
        for index in offsets {
            group.removeContact(contacts[index].id)
        }
    }
}

// MARK: - Add to Group Sheet

struct AddToGroupSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Bindable var group: ContactGroup
    let contacts: [SimpleContact]
    
    @State private var searchText = ""
    @State private var selectedIds: Set<String> = []
    
    private var filteredContacts: [SimpleContact] {
        let available = contacts.filter { !group.contains($0.id) }
        if searchText.isEmpty { return available }
        let lowered = searchText.lowercased()
        return available.filter { $0.fullName.lowercased().contains(lowered) }
    }
    
    var body: some View {
        NavigationStack {
            List(filteredContacts) { contact in
                Button {
                    if selectedIds.contains(contact.id) {
                        selectedIds.remove(contact.id)
                    } else {
                        selectedIds.insert(contact.id)
                    }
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
                            ZStack {
                                Circle()
                                    .fill(.gray.opacity(0.3))
                                    .frame(width: 36, height: 36)
                                Text(contact.initials)
                                    .font(.system(size: 14, weight: .semibold))
                            }
                        }
                        
                        Text(contact.fullName)
                            .foregroundStyle(.primary)
                        
                        Spacer()
                        
                        if selectedIds.contains(contact.id) {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(.blue)
                        }
                    }
                }
            }
            .searchable(text: $searchText, prompt: "Search contacts")
            .navigationTitle("Add to \(group.name)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add (\(selectedIds.count))") {
                        for id in selectedIds {
                            group.addContact(id)
                        }
                        dismiss()
                    }
                    .disabled(selectedIds.isEmpty)
                }
            }
        }
    }
}

#Preview {
    GroupsListView()
        .modelContainer(for: [MeetingContact.self, ContactGroup.self], inMemory: true)
        .environmentObject(ContactsService())
}
