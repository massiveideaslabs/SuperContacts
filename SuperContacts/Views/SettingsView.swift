import SwiftUI
import SwiftData
import UserNotifications
import CallKit

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var contactsService: ContactsService
    @EnvironmentObject private var locationService: LocationService
    
    @AppStorage("autoDetectLocation") private var autoDetectLocation = true
    @AppStorage("showUntrackedPrompt") private var showUntrackedPrompt = true
    @AppStorage("defaultSortOrder") private var defaultSortOrder = "nameAsc"
    @AppStorage("autoRemindersEnabled") private var autoRemindersEnabled = false
    @AppStorage("defaultReminderDays") private var defaultReminderDays = 7
    
    @Query private var meetings: [MeetingContact]
    @State private var showClearAlert = false
    @State private var showExportSheet = false
    @State private var showImportSheet = false
    @Environment(\.modelContext) private var modelContext
    
    var body: some View {
        NavigationStack {
            List {
                // MARK: - Your Stats
                Section {
                    statsRow(icon: "person.2.fill", title: "Total Contacts", value: "\(contactsService.contacts.count)")
                    statsRow(icon: "mappin.circle.fill", title: "Meetings Logged", value: "\(meetings.count)")
                    statsRow(icon: "building.2.fill", title: "Unique Venues", value: "\(uniqueVenueCount)")
                    statsRow(icon: "calendar.badge.clock", title: "Met This Month", value: "\(metThisMonthCount)")
                } header: {
                    Text("Your Stats")
                }
                
                // MARK: - Permissions
                Section {
                    permissionRow(
                        icon: "person.2.fill",
                        iconColor: .blue,
                        title: "Contacts",
                        status: contactsService.authorizationStatus == .authorized ? "Granted" : "Not Granted",
                        isGranted: contactsService.authorizationStatus == .authorized
                    )
                    
                    permissionRow(
                        icon: "location.fill",
                        iconColor: .orange,
                        title: "Location",
                        status: permissionStatusText(locationService.authorizationStatus),
                        isGranted: locationService.authorizationStatus == .authorizedWhenInUse || locationService.authorizationStatus == .authorizedAlways
                    )
                    
                    permissionRow(
                        icon: "bell.fill",
                        iconColor: .red,
                        title: "Notifications",
                        status: ReminderService.shared.isAuthorized ? "Granted" : "Not Granted",
                        isGranted: ReminderService.shared.isAuthorized
                    )
                } header: {
                    Text("Permissions")
                } footer: {
                    Text("Tap a permission to open Settings.")
                }
                
                // MARK: - Siri & Shortcuts
                Section {
                    Button {
                        if let url = URL(string: "shortcuts://") {
                            UIApplication.shared.open(url)
                        }
                    } label: {
                        Label("Open Shortcuts App", systemImage: "arrow.up.right.square")
                    }
                    
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Available Voice Commands")
                            .font(.subheadline.weight(.medium))
                        Group {
                            Label("\"Who did I meet recently?\"", systemImage: "person.2.fill")
                            Label("\"Who did I meet at a location?\"", systemImage: "mappin.circle.fill")
                            Label("\"My contact stats\"", systemImage: "chart.bar.fill")
                        }
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 4)
                } header: {
                    Text("Siri & Shortcuts")
                } footer: {
                    Text("Say \"Hey Siri\" followed by any command above, or add them in the Shortcuts app.")
                }
                
                // MARK: - Widgets
                Section {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 12) {
                            widgetPreview(size: "Small", description: "Recent contacts")
                            widgetPreview(size: "Medium", description: "Contacts + follow-ups")
                        }
                    }
                    .padding(.vertical, 4)
                } header: {
                    Text("Home Screen Widgets")
                } footer: {
                    Text("Long-press your home screen → tap + → search \"Contact Clue\" to add a widget.")
                }
                
                // MARK: - Caller ID
                Section {
                    Button {
                        if let url = URL(string: "App-prefs:PHONE") {
                            UIApplication.shared.open(url)
                        } else if let url = URL(string: UIApplication.openSettingsURLString) {
                            UIApplication.shared.open(url)
                        }
                    } label: {
                        HStack {
                            Label("Enable Caller ID", systemImage: "phone.badge.checkmark")
                            Spacer()
                            Image(systemName: "arrow.up.right.square")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    
                    Button {
                        refreshCallerID()
                    } label: {
                        Label("Refresh Caller ID Data", systemImage: "arrow.clockwise")
                    }
                } header: {
                    Text("Caller ID")
                } footer: {
                    Text("Enable in Settings → Phone → Call Blocking & Identification → Contact Clue. When someone calls, you'll see where and when you met them.")
                }
                
                // MARK: - Behavior
                Section {
                    Toggle(isOn: $autoDetectLocation) {
                        Label("Auto-detect Location", systemImage: "location.fill.viewfinder")
                    }
                    
                    Toggle(isOn: $showUntrackedPrompt) {
                        Label("New Contact Prompt", systemImage: "person.badge.plus")
                    }
                } header: {
                    Text("Behavior")
                } footer: {
                    Text("Auto-detect finds nearby venues when adding contacts. New Contact Prompt alerts you when contacts are added outside Contact Clue.")
                }
                
                // MARK: - Notifications
                Section {
                    Toggle(isOn: $autoRemindersEnabled) {
                        Label("Auto-Reminders", systemImage: "bell.badge")
                    }
                    
                    if autoRemindersEnabled {
                        Picker(selection: $defaultReminderDays) {
                            Text("1 day").tag(1)
                            Text("3 days").tag(3)
                            Text("7 days").tag(7)
                            Text("14 days").tag(14)
                            Text("30 days").tag(30)
                        } label: {
                            Label("Default Interval", systemImage: "clock")
                        }
                    }
                    
                    Button {
                        UNUserNotificationCenter.current().removeAllPendingNotificationRequests()
                    } label: {
                        Label("Clear All Pending Reminders", systemImage: "bell.slash")
                    }
                } header: {
                    Text("Notifications")
                } footer: {
                    Text("Auto-Reminders will automatically schedule a follow-up reminder when you log a new contact.")
                }
                
                // MARK: - Defaults
                Section {
                    Picker(selection: $defaultSortOrder) {
                        Text("Name (A→Z)").tag("nameAsc")
                        Text("Name (Z→A)").tag("nameDesc")
                        Text("Date Met (Newest)").tag("dateDesc")
                        Text("Date Met (Oldest)").tag("dateAsc")
                    } label: {
                        Label("Default Sort", systemImage: "arrow.up.arrow.down")
                    }
                } header: {
                    Text("Defaults")
                }
                
                // MARK: - Tools
                Section {
                    NavigationLink {
                        DuplicateDetectionView()
                    } label: {
                        Label("Find Duplicates", systemImage: "person.2.badge.gearshape")
                    }
                    Button {
                        showImportSheet = true
                    } label: {
                        Label("Import from CSV", systemImage: "square.and.arrow.down")
                    }
                } header: {
                    Text("Tools")
                }
                
                // MARK: - Data
                Section {
                    Button {
                        exportData()
                    } label: {
                        Label("Export Meeting Data", systemImage: "square.and.arrow.up")
                    }
                    
                    HStack {
                        Label("Meetings Logged", systemImage: "number")
                        Spacer()
                        Text("\(meetings.count)")
                            .foregroundStyle(.secondary)
                    }
                    
                    Button(role: .destructive) {
                        showClearAlert = true
                    } label: {
                        Label("Clear All Meeting Data", systemImage: "trash")
                    }
                } header: {
                    Text("Data")
                }
                
                // MARK: - About
                Section {
                    HStack {
                        Label("Version", systemImage: "info.circle")
                        Spacer()
                        Text("1.0.0")
                            .foregroundStyle(.secondary)
                    }
                    
                    Link(destination: URL(string: "mailto:support@supercontacts.app?subject=Contact%20Clue%20Feedback")!) {
                        Label("Send Feedback", systemImage: "envelope")
                    }
                } header: {
                    Text("About")
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .alert("Clear All Meeting Data?", isPresented: $showClearAlert) {
                Button("Clear", role: .destructive) {
                    clearAllData()
                }
                Button("Cancel", role: .cancel) { }
            } message: {
                Text("This will permanently remove all meeting records (\(meetings.count) meetings). Your system contacts will not be affected.")
            }
            .sheet(isPresented: $showExportSheet) {
                if let url = exportFileURL {
                    ShareSheet(activityItems: [url])
                }
            }
            .sheet(isPresented: $showImportSheet) {
                CSVImportView()
                    .environmentObject(contactsService)
            }
        }
    }
    
    // MARK: - Permission Row
    
    private func permissionRow(icon: String, iconColor: Color, title: String, status: String, isGranted: Bool) -> some View {
        Button {
            if let settingsURL = URL(string: UIApplication.openSettingsURLString) {
                UIApplication.shared.open(settingsURL)
            }
        } label: {
            HStack {
                Image(systemName: icon)
                    .foregroundStyle(iconColor)
                    .frame(width: 24)
                Text(title)
                    .foregroundStyle(.primary)
                Spacer()
                Text(status)
                    .font(.subheadline)
                    .foregroundStyle(isGranted ? .green : .red)
            }
        }
    }
    
    private func permissionStatusText(_ status: CLAuthorizationStatus) -> String {
        switch status {
        case .authorizedWhenInUse: return "When In Use"
        case .authorizedAlways: return "Always"
        case .denied: return "Denied"
        case .restricted: return "Restricted"
        case .notDetermined: return "Not Set"
        @unknown default: return "Unknown"
        }
    }
    
    // MARK: - Data Management
    
    @State private var exportFileURL: URL?
    
    private func exportData() {
        var csv = "Name,Date Met,Location,Event,Latitude,Longitude,Notes\n"
        
        for meeting in meetings {
            let name = "\(meeting.firstName) \(meeting.lastName)".replacingOccurrences(of: ",", with: " ")
            let date = meeting.meetingDate.formatted(date: .abbreviated, time: .omitted)
            let location = (meeting.meetingLocationName ?? "").replacingOccurrences(of: ",", with: " ")
            let event = (meeting.locationDetails ?? "").replacingOccurrences(of: ",", with: " ")
            let lat = meeting.meetingLatitude.map { String(describing: $0) } ?? ""
            let lon = meeting.meetingLongitude.map { String(describing: $0) } ?? ""
            let notes = (meeting.notes ?? "").replacingOccurrences(of: ",", with: " ").replacingOccurrences(of: "\n", with: " ")
            
            csv += "\(name),\(date),\(location),\(event),\(lat),\(lon),\(notes)\n"
        }
        
        let tempURL = FileManager.default.temporaryDirectory.appendingPathComponent("ContactClue_Export.csv")
        try? csv.write(to: tempURL, atomically: true, encoding: .utf8)
        exportFileURL = tempURL
        showExportSheet = true
    }
    
    private func clearAllData() {
        for meeting in meetings {
            modelContext.delete(meeting)
        }
    }
    
    // MARK: - Caller ID
    
    private func refreshCallerID() {
        // Cache phone numbers for the extension
        cachePhoneNumbers()
        
        // Reload the Call Directory extension
        CXCallDirectoryManager.sharedInstance.reloadExtension(withIdentifier: "com.supercontacts.app.calldirectory") { error in
            DispatchQueue.main.async {
                if error == nil {
                    HapticManager.success()
                } else {
                    HapticManager.error()
                }
            }
        }
    }
    
    private func cachePhoneNumbers() {
        var phoneMap: [String: String] = [:]
        for contact in contactsService.contacts {
            if let phone = contact.phoneNumber, !phone.isEmpty {
                phoneMap[contact.id] = phone
            }
        }
        if let data = try? JSONEncoder().encode(phoneMap) {
            UserDefaults(suiteName: "group.com.supercontacts.app")?.set(data, forKey: "cachedPhoneNumbers")
        }
    }
    
    // MARK: - Widget Preview
    
    private func widgetPreview(size: String, description: String) -> some View {
        VStack(spacing: 4) {
            RoundedRectangle(cornerRadius: 8)
                .fill(
                    LinearGradient(colors: [.orange.opacity(0.15), .blue.opacity(0.1)], startPoint: .topLeading, endPoint: .bottomTrailing)
                )
                .frame(height: 50)
                .overlay {
                    Image(systemName: size == "Small" ? "person.2.fill" : "rectangle.split.2x1.fill")
                        .font(.title3)
                        .foregroundStyle(.orange)
                }
            Text(size)
                .font(.caption.weight(.semibold))
            Text(description)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
    }
    
    // MARK: - Stats
    
    private func statsRow(icon: String, title: String, value: String) -> some View {
        HStack {
            Image(systemName: icon)
                .foregroundStyle(.orange)
                .frame(width: 24)
            Text(title)
            Spacer()
            Text(value)
                .fontWeight(.semibold)
                .foregroundStyle(.secondary)
        }
    }
    
    private var uniqueVenueCount: Int {
        Set(meetings.compactMap { $0.meetingLocationName }).count
    }
    
    private var metThisMonthCount: Int {
        let startOfMonth = Calendar.current.date(from: Calendar.current.dateComponents([.year, .month], from: Date()))!
        return meetings.filter { $0.meetingDate >= startOfMonth }.count
    }
}

// MARK: - Share Sheet (UIKit wrapper)

struct ShareSheet: UIViewControllerRepresentable {
    let activityItems: [Any]
    
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: activityItems, applicationActivities: nil)
    }
    
    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

import CoreLocation

#Preview {
    SettingsView()
        .modelContainer(for: MeetingContact.self, inMemory: true)
        .environmentObject(ContactsService())
        .environmentObject(LocationService())
}
