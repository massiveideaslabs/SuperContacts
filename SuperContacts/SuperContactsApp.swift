import SwiftUI
import SwiftData

@main
struct SuperContactsApp: App {
    let modelContainer: ModelContainer
    
    init() {
        let schema = Schema([MeetingContact.self, ContactGroup.self])
        let config = ModelConfiguration(schema: schema)
        do {
            modelContainer = try ModelContainer(for: schema, migrationPlan: SuperContactsMigrationPlan.self, configurations: [config])
        } catch {
            fatalError("Could not initialize ModelContainer: \(error)")
        }
    }
    
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .modelContainer(modelContainer)
    }
}
