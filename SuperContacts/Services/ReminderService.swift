import Foundation
import UserNotifications

@MainActor
class ReminderService: ObservableObject {
    static let shared = ReminderService()
    
    @Published var isAuthorized = false
    
    init() {
        checkAuthorizationStatus()
    }
    
    func checkAuthorizationStatus() {
        UNUserNotificationCenter.current().getNotificationSettings { settings in
            DispatchQueue.main.async {
                self.isAuthorized = settings.authorizationStatus == .authorized
            }
        }
    }
    
    func requestPermission() async -> Bool {
        do {
            let granted = try await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])
            isAuthorized = granted
            return granted
        } catch {
            return false
        }
    }
    
    /// Schedule a follow-up reminder for a contact
    func scheduleFollowUp(contactName: String, contactId: String, inDays days: Int) async {
        // Request permission if not already authorized
        if !isAuthorized {
            let granted = await requestPermission()
            if !granted { return }
        }
        
        // Cancel any existing reminder for this contact
        cancelReminder(for: contactId)
        
        let content = UNMutableNotificationContent()
        content.title = "Follow up with \(contactName)"
        content.body = "You met \(contactName) \(days) days ago. Time to reconnect!"
        content.sound = .default
        content.userInfo = ["contactId": contactId]
        
        let trigger = UNTimeIntervalNotificationTrigger(
            timeInterval: TimeInterval(days * 86400),
            repeats: false
        )
        
        let request = UNNotificationRequest(
            identifier: "followup-\(contactId)",
            content: content,
            trigger: trigger
        )
        
        do {
            try await UNUserNotificationCenter.current().add(request)
        } catch {
            print("Failed to schedule reminder: \(error)")
        }
    }
    
    /// Cancel a pending reminder for a contact
    func cancelReminder(for contactId: String) {
        UNUserNotificationCenter.current().removePendingNotificationRequests(
            withIdentifiers: ["followup-\(contactId)"]
        )
    }
    
    /// Check if a reminder is pending for a contact
    func hasPendingReminder(for contactId: String) async -> Bool {
        let pending = await UNUserNotificationCenter.current().pendingNotificationRequests()
        return pending.contains { $0.identifier == "followup-\(contactId)" }
    }
}
