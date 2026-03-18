import Foundation
import SwiftData
import CoreLocation

@Model
class MeetingContact {
    var contactIdentifier: String
    var firstName: String
    var lastName: String
    var meetingDate: Date
    var meetingLatitude: Double?
    var meetingLongitude: Double?
    var meetingLocationName: String?  // Auto-detected venue/business name
    var locationDetails: String?      // User-entered context (event name, etc.)
    var notes: String?
    var createdAt: Date
    var isFavorite: Bool
    var tagsRaw: String?             // JSON-encoded [String] for SwiftData
    var followUpDate: Date?
    var followUpCompleted: Bool
    var introducedByContactId: String?   // Contact ID of who introduced you
    var introducedByName: String?         // Cached display name
    
    var fullName: String {
        let name = "\(firstName) \(lastName)".trimmingCharacters(in: .whitespaces)
        return name.isEmpty ? "Unknown" : name
    }
    
    var coordinate: CLLocationCoordinate2D? {
        guard let lat = meetingLatitude, let lon = meetingLongitude else { return nil }
        return CLLocationCoordinate2D(latitude: lat, longitude: lon)
    }
    
    var initials: String {
        let first = firstName.first.map(String.init) ?? ""
        let last = lastName.first.map(String.init) ?? ""
        let result = "\(first)\(last)"
        return result.isEmpty ? "?" : result
    }
    
    /// Combined display string: venue name + details
    var displayLocation: String? {
        let parts = [meetingLocationName, locationDetails].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }
    
    /// Decoded tags array
    var tags: [String] {
        get {
            guard let raw = tagsRaw,
                  let data = raw.data(using: .utf8),
                  let decoded = try? JSONDecoder().decode([String].self, from: data) else {
                return []
            }
            return decoded
        }
        set {
            if newValue.isEmpty {
                tagsRaw = nil
            } else if let data = try? JSONEncoder().encode(newValue),
                      let str = String(data: data, encoding: .utf8) {
                tagsRaw = str
            }
        }
    }
    
    init(
        contactIdentifier: String,
        firstName: String,
        lastName: String,
        meetingDate: Date,
        meetingLatitude: Double? = nil,
        meetingLongitude: Double? = nil,
        meetingLocationName: String? = nil,
        locationDetails: String? = nil,
        notes: String? = nil,
        isFavorite: Bool = false,
        tags: [String] = [],
        followUpDate: Date? = nil,
        introducedByContactId: String? = nil,
        introducedByName: String? = nil
    ) {
        self.contactIdentifier = contactIdentifier
        self.firstName = firstName
        self.lastName = lastName
        self.meetingDate = meetingDate
        self.meetingLatitude = meetingLatitude
        self.meetingLongitude = meetingLongitude
        self.meetingLocationName = meetingLocationName
        self.locationDetails = locationDetails
        self.notes = notes
        self.createdAt = Date()
        self.isFavorite = isFavorite
        self.followUpDate = followUpDate
        self.followUpCompleted = false
        self.introducedByContactId = introducedByContactId
        self.introducedByName = introducedByName
        
        // Encode tags
        if !tags.isEmpty,
           let data = try? JSONEncoder().encode(tags),
           let str = String(data: data, encoding: .utf8) {
            self.tagsRaw = str
        } else {
            self.tagsRaw = nil
        }
    }
}
