import Foundation
import SwiftData

@Model
class ContactGroup {
    var name: String
    var colorHex: String
    var iconName: String
    var contactIdentifiersRaw: String
    var createdDate: Date
    
    var contactIdentifiers: [String] {
        get {
            guard !contactIdentifiersRaw.isEmpty,
                  let data = contactIdentifiersRaw.data(using: .utf8),
                  let arr = try? JSONDecoder().decode([String].self, from: data) else {
                return []
            }
            return arr
        }
        set {
            if let data = try? JSONEncoder().encode(newValue),
               let str = String(data: data, encoding: .utf8) {
                contactIdentifiersRaw = str
            }
        }
    }
    
    var color: Color {
        Color(hex: colorHex)
    }
    
    init(name: String, colorHex: String = "#007AFF", iconName: String = "folder.fill", contactIdentifiers: [String] = []) {
        self.name = name
        self.colorHex = colorHex
        self.iconName = iconName
        self.createdDate = Date()
        self.contactIdentifiersRaw = "[]"
        self.contactIdentifiers = contactIdentifiers
    }
    
    func contains(_ contactId: String) -> Bool {
        contactIdentifiers.contains(contactId)
    }
    
    func addContact(_ contactId: String) {
        if !contactIdentifiers.contains(contactId) {
            var ids = contactIdentifiers
            ids.append(contactId)
            contactIdentifiers = ids
        }
    }
    
    func removeContact(_ contactId: String) {
        var ids = contactIdentifiers
        ids.removeAll { $0 == contactId }
        contactIdentifiers = ids
    }
}

// MARK: - Color hex support

import SwiftUI

extension Color {
    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch hex.count {
        case 6:
            (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8:
            (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default:
            (a, r, g, b) = (255, 0, 122, 255)
        }
        self.init(
            .sRGB,
            red: Double(r) / 255,
            green: Double(g) / 255,
            blue: Double(b) / 255,
            opacity: Double(a) / 255
        )
    }
}
