import Foundation
import SwiftData

// MARK: - Schema Versions

/// V1: Initial schema with all current properties
enum SchemaV1: VersionedSchema {
    static var versionIdentifier: Schema.Version = Schema.Version(1, 0, 0)
    
    static var models: [any PersistentModel.Type] {
        [MeetingContactV1.self, ContactGroupV1.self]
    }
    
    @Model
    class MeetingContactV1 {
        var contactIdentifier: String
        var firstName: String
        var lastName: String
        var meetingDate: Date
        var meetingLatitude: Double?
        var meetingLongitude: Double?
        var meetingLocationName: String?
        var locationDetails: String?
        var notes: String?
        var createdAt: Date
        var isFavorite: Bool
        var tagsRaw: String?
        var followUpDate: Date?
        var followUpCompleted: Bool
        
        init(contactIdentifier: String, firstName: String, lastName: String, meetingDate: Date) {
            self.contactIdentifier = contactIdentifier
            self.firstName = firstName
            self.lastName = lastName
            self.meetingDate = meetingDate
            self.createdAt = Date()
            self.isFavorite = false
            self.followUpCompleted = false
        }
    }
    
    @Model
    class ContactGroupV1 {
        var name: String
        var colorHex: String
        var iconName: String
        var contactIdentifiersRaw: String
        var createdDate: Date
        
        init(name: String) {
            self.name = name
            self.colorHex = "#007AFF"
            self.iconName = "folder.fill"
            self.contactIdentifiersRaw = "[]"
            self.createdDate = Date()
        }
    }
}

// MARK: - Migration Plan

enum SuperContactsMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] {
        [SchemaV1.self]
    }
    
    static var stages: [MigrationStage] {
        // No migration stages needed yet — V1 is the baseline.
        // When adding V2, add a migration stage here:
        //
        // Example:
        // static var stages: [MigrationStage] {
        //     [migrateV1toV2]
        // }
        //
        // static let migrateV1toV2 = MigrationStage.lightweight(
        //     fromVersion: SchemaV1.self,
        //     toVersion: SchemaV2.self
        // )
        []
    }
}
