import Foundation
import Contacts

class ExportService {
    static let shared = ExportService()
    
    /// Export contacts as CSV with meeting data
    func exportAsCSV(contacts: [SimpleContact], meetings: [MeetingContact]) -> URL? {
        let meetingMap = Dictionary(uniqueKeysWithValues: meetings.map { ($0.contactIdentifier, $0) })
        
        var csv = "First Name,Last Name,Phone,Email,Company,Job Title,Date Met,Location,Event,Notes\n"
        
        for contact in contacts {
            let meeting = meetingMap[contact.id]
            let phone = contact.phoneNumber?.replacingOccurrences(of: ",", with: " ") ?? ""
            let email = contact.email ?? ""
            let company = (contact.company ?? "").replacingOccurrences(of: ",", with: " ")
            let jobTitle = (contact.jobTitle ?? "").replacingOccurrences(of: ",", with: " ")
            let dateMet = meeting?.meetingDate.formatted(date: .abbreviated, time: .omitted) ?? ""
            let location = (meeting?.meetingLocationName ?? "").replacingOccurrences(of: ",", with: " ")
            let event = (meeting?.locationDetails ?? "").replacingOccurrences(of: ",", with: " ")
            let notes = (meeting?.notes ?? "").replacingOccurrences(of: ",", with: " ").replacingOccurrences(of: "\n", with: " ")
            
            csv += "\(contact.firstName),\(contact.lastName),\(phone),\(email),\(company),\(jobTitle),\(dateMet),\(location),\(event),\(notes)\n"
        }
        
        let tempURL = FileManager.default.temporaryDirectory.appendingPathComponent("ContactClue_Export.csv")
        
        do {
            try csv.write(to: tempURL, atomically: true, encoding: .utf8)
            return tempURL
        } catch {
            return nil
        }
    }
    
    /// Export contacts as a multi-contact vCard file
    func exportAsVCard(contacts: [SimpleContact]) -> URL? {
        var vCards = ""
        
        for contact in contacts {
            vCards += "BEGIN:VCARD\nVERSION:3.0\n"
            vCards += "N:\(contact.lastName);\(contact.firstName);;;\n"
            vCards += "FN:\(contact.fullName)\n"
            
            for phone in contact.phoneNumbers {
                let typeMap = ["Mobile": "CELL", "Home": "HOME", "Work": "WORK", "Main": "MAIN"]
                let type = typeMap[phone.label] ?? "VOICE"
                vCards += "TEL;TYPE=\(type):\(phone.value)\n"
            }
            
            for email in contact.emails {
                let typeMap = ["Home": "HOME", "Work": "WORK"]
                let type = typeMap[email.label] ?? "INTERNET"
                vCards += "EMAIL;TYPE=\(type):\(email.value)\n"
            }
            
            if let company = contact.company {
                vCards += "ORG:\(company)\n"
            }
            if let jobTitle = contact.jobTitle {
                vCards += "TITLE:\(jobTitle)\n"
            }
            if let url = contact.urlString {
                vCards += "URL:\(url)\n"
            }
            
            vCards += "END:VCARD\n"
        }
        
        let tempURL = FileManager.default.temporaryDirectory.appendingPathComponent("ContactClue_Export.vcf")
        
        do {
            try vCards.write(to: tempURL, atomically: true, encoding: .utf8)
            return tempURL
        } catch {
            return nil
        }
    }
    
    /// Export a single contact as vCard
    func exportSingleVCard(contact: SimpleContact) -> URL? {
        exportAsVCard(contacts: [contact])
    }
}
