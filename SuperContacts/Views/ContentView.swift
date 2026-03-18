import SwiftUI
import SwiftData
import CoreSpotlight

struct ContentView: View {
    @StateObject private var contactsService = ContactsService()
    @StateObject private var locationService = LocationService()
    @Query private var meetings: [MeetingContact]
    
    @State private var untrackedContacts: [SimpleContact] = []
    @State private var showUntrackedSheet = false
    @AppStorage("showUntrackedPrompt") private var showUntrackedPrompt = true
    @AppStorage("hasCompletedOnboarding") private var hasCompletedOnboarding = false
    @AppStorage("hasLaunchedBefore") private var hasLaunchedBefore = false
    
    // Deep link from Spotlight
    @State private var deepLinkContact: SimpleContact?
    
    var body: some View {
        TabView {
            ContactsListView()
                .tabItem {
                    Label("Contacts", systemImage: "person.2.fill")
                }
            
            MeetingMapView()
                .tabItem {
                    Label("Map", systemImage: "map.fill")
                }
            
            GroupsListView()
                .tabItem {
                    Label("Groups", systemImage: "folder.fill")
                }
            
            QRCodeView()
                .tabItem {
                    Label("My QR", systemImage: "qrcode")
                }
        }
        .tint(Color.accentColor)
        .environmentObject(contactsService)
        .environmentObject(locationService)
        .task {
            // Don't request permissions or fetch until onboarding is done
            guard hasCompletedOnboarding else { return }
            
            if contactsService.authorizationStatus == .notDetermined {
                await contactsService.requestAccess()
            } else if contactsService.authorizationStatus == .authorized {
                await contactsService.fetchContacts()
                SpotlightService.shared.indexContacts(contactsService.contacts, meetings: meetings)
            }
            
            // Skip untracked contacts prompt on first launch
            guard hasLaunchedBefore else {
                hasLaunchedBefore = true
                return
            }
            
            if showUntrackedPrompt {
                try? await Task.sleep(for: .seconds(1))
                checkForUntrackedContacts()
            }
        }
        .onChange(of: hasCompletedOnboarding) { _, completed in
            if completed {
                Task {
                    if contactsService.authorizationStatus == .notDetermined {
                        await contactsService.requestAccess()
                    } else if contactsService.authorizationStatus == .authorized {
                        await contactsService.fetchContacts()
                        SpotlightService.shared.indexContacts(contactsService.contacts, meetings: meetings)
                    }
                    hasLaunchedBefore = true
                }
            }
        }
        .onChange(of: contactsService.contacts) { _, newContacts in
            SpotlightService.shared.indexContacts(newContacts, meetings: meetings)
        }
        .onContinueUserActivity(CSSearchableItemActionType) { activity in
            guard let contactId = activity.userInfo?[CSSearchableItemActivityIdentifier] as? String else { return }
            if let contact = contactsService.contacts.first(where: { $0.id == contactId }) {
                deepLinkContact = contact
            }
        }
        .sheet(isPresented: $showUntrackedSheet) {
            UntrackedContactsView(untrackedContacts: untrackedContacts)
                .environmentObject(contactsService)
                .environmentObject(locationService)
        }
        .sheet(item: $deepLinkContact) { contact in
            NavigationStack {
                ContactDetailView(contact: contact)
                    .environmentObject(contactsService)
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("Done") { deepLinkContact = nil }
                        }
                    }
            }
        }
        .fullScreenCover(isPresented: .init(
            get: { !hasCompletedOnboarding },
            set: { if !$0 { hasCompletedOnboarding = true } }
        )) {
            OnboardingView()
        }
    }
    
    private func checkForUntrackedContacts() {
        let trackedIdentifiers = Set(meetings.map { $0.contactIdentifier })
        let untracked = contactsService.contacts.filter { contact in
            !trackedIdentifiers.contains(contact.id) && !contact.fullName.trimmingCharacters(in: .whitespaces).isEmpty
        }
        
        if !untracked.isEmpty {
            untrackedContacts = untracked
            showUntrackedSheet = true
        }
    }
}

#Preview {
    ContentView()
        .modelContainer(for: MeetingContact.self, inMemory: true)
}
