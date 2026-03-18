import Foundation
import CallKit
import SwiftData

class CallDirectoryHandler: CXCallDirectoryProvider {
    
    override func beginRequest(with context: CXCallDirectoryExtensionContext) {
        context.delegate = self
        
        // Add identification entries from meeting data
        addIdentificationEntries(to: context)
        
        context.completeRequest()
    }
    
    private func addIdentificationEntries(to context: CXCallDirectoryExtensionContext) {
        do {
            let container = try ModelContainer(for: MeetingContact.self)
            let modelContext = ModelContext(container)
            
            let descriptor = FetchDescriptor<MeetingContact>(
                sortBy: [SortDescriptor(\.meetingDate, order: .reverse)]
            )
            
            let meetings = try modelContext.fetch(descriptor)
            
            // Build phone-to-label mapping
            // CallKit requires entries sorted by phone number in ascending order
            var entries: [(Int64, String)] = []
            
            for meeting in meetings {
                // We need to look up the phone number from the system contacts
                // Since the extension can't access CNContacts directly in all cases,
                // we'll use cached phone data from UserDefaults (shared via App Group)
                if let phoneData = loadCachedPhoneData(),
                   let phone = phoneData[meeting.contactIdentifier] {
                    let label = buildCallerLabel(for: meeting)
                    if let phoneNumber = normalizePhoneNumber(phone) {
                        entries.append((phoneNumber, label))
                    }
                }
            }
            
            // Sort by phone number (CallKit requirement)
            entries.sort { $0.0 < $1.0 }
            
            // Remove duplicates (keep first occurrence)
            var seen = Set<Int64>()
            for (number, label) in entries {
                if !seen.contains(number) {
                    context.addIdentificationEntry(withNextSequentialPhoneNumber: number, label: label)
                    seen.insert(number)
                }
            }
            
        } catch {
            print("CallDirectory: Failed to fetch meetings: \(error)")
        }
    }
    
    private func buildCallerLabel(for meeting: MeetingContact) -> String {
        var parts: [String] = []
        
        if let venue = meeting.meetingLocationName {
            parts.append("Met at \(venue)")
        }
        
        if let event = meeting.locationDetails {
            parts.append(event)
        }
        
        let dateStr = meeting.meetingDate.formatted(date: .abbreviated, time: .omitted)
        parts.append(dateStr)
        
        if !meeting.tags.isEmpty {
            parts.append(meeting.tags.prefix(2).joined(separator: ", "))
        }
        
        return parts.isEmpty ? "Contact Clue" : parts.joined(separator: " · ")
    }
    
    private func loadCachedPhoneData() -> [String: String]? {
        // Load from shared UserDefaults (App Group)
        let defaults = UserDefaults(suiteName: "group.com.supercontacts.app")
        guard let data = defaults?.data(forKey: "cachedPhoneNumbers"),
              let phoneMap = try? JSONDecoder().decode([String: String].self, from: data) else {
            return nil
        }
        return phoneMap
    }
    
    private func normalizePhoneNumber(_ phone: String) -> Int64? {
        // Strip non-numeric characters except leading +
        var digits = phone.filter { $0.isNumber }
        
        // Add country code if not present (assume US +1)
        if digits.count == 10 {
            digits = "1" + digits
        }
        
        return Int64(digits)
    }
}

extension CallDirectoryHandler: CXCallDirectoryExtensionContextDelegate {
    func requestFailed(for extensionContext: CXCallDirectoryExtensionContext, withError error: Error) {
        print("CallDirectory request failed: \(error)")
    }
}
