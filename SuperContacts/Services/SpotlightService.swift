import CoreSpotlight
import MobileCoreServices
import UIKit

class SpotlightService {
    static let shared = SpotlightService()
    private let domainIdentifier = "com.supercontacts.contacts"
    
    /// Index all contacts for Spotlight search
    func indexContacts(_ contacts: [SimpleContact], meetings: [MeetingContact] = []) {
        let meetingMap = Dictionary(uniqueKeysWithValues: meetings.compactMap { m -> (String, MeetingContact)? in
            (m.contactIdentifier, m)
        })
        
        var searchableItems: [CSSearchableItem] = []
        
        for contact in contacts {
            let meeting = meetingMap[contact.id]
            let attributeSet = CSSearchableItemAttributeSet(contentType: .contact)
            
            attributeSet.title = contact.fullName
            attributeSet.displayName = contact.fullName
            
            // Build content description
            var descriptionParts: [String] = []
            if let company = contact.company { descriptionParts.append(company) }
            if let jobTitle = contact.jobTitle { descriptionParts.append(jobTitle) }
            if let location = meeting?.meetingLocationName { descriptionParts.append("Met at \(location)") }
            if let event = meeting?.locationDetails { descriptionParts.append(event) }
            if let date = meeting?.meetingDate {
                descriptionParts.append("Met \(date.formatted(date: .abbreviated, time: .omitted))")
            }
            attributeSet.contentDescription = descriptionParts.joined(separator: " · ")
            
            // Searchable keywords
            var keywords = [contact.firstName, contact.lastName]
            if let company = contact.company { keywords.append(company) }
            if let location = meeting?.meetingLocationName { keywords.append(location) }
            if let event = meeting?.locationDetails { keywords.append(event) }
            if let tags = meeting?.tags { keywords.append(contentsOf: tags) }
            attributeSet.keywords = keywords
            
            // Phone and email
            if let phone = contact.phoneNumber {
                attributeSet.phoneNumbers = [phone]
            }
            if let email = contact.email {
                attributeSet.emailAddresses = [email]
            }
            
            // Thumbnail
            if let thumbData = contact.thumbnailData {
                attributeSet.thumbnailData = thumbData
            }
            
            let item = CSSearchableItem(
                uniqueIdentifier: contact.id,
                domainIdentifier: domainIdentifier,
                attributeSet: attributeSet
            )
            
            searchableItems.append(item)
        }
        
        CSSearchableIndex.default().indexSearchableItems(searchableItems) { error in
            if let error = error {
                print("Spotlight indexing error: \(error.localizedDescription)")
            }
        }
    }
    
    /// Remove all indexed items
    func deindexAll() {
        CSSearchableIndex.default().deleteSearchableItems(withDomainIdentifiers: [domainIdentifier]) { error in
            if let error = error {
                print("Spotlight deindex error: \(error.localizedDescription)")
            }
        }
    }
    
    /// Remove a single contact from the index
    func deindexContact(_ contactId: String) {
        CSSearchableIndex.default().deleteSearchableItems(withIdentifiers: [contactId]) { error in
            if let error = error {
                print("Spotlight deindex error: \(error.localizedDescription)")
            }
        }
    }
}
