import Foundation
import CoreLocation

/// Caches event names per location so subsequent contacts at the same venue auto-fill the event
class EventMemoryService {
    static let shared = EventMemoryService()
    
    private let defaults = UserDefaults.standard
    private let storageKey = "recentEventMemory"
    
    struct EventMemory: Codable {
        let locationName: String
        let eventName: String
        let latitude: Double
        let longitude: Double
        let timestamp: Date
    }
    
    /// Save an event association for a location
    func rememberEvent(locationName: String, eventName: String, latitude: Double, longitude: Double) {
        guard !eventName.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        
        let memory = EventMemory(
            locationName: locationName,
            eventName: eventName,
            latitude: latitude,
            longitude: longitude,
            timestamp: Date()
        )
        
        var memories = loadMemories()
        // Replace existing entry for this location or add new
        memories.removeAll { $0.locationName == locationName }
        memories.append(memory)
        saveMemories(memories)
    }
    
    /// Look up a cached event for the current location (within 24 hours and ~500m)
    func recallEvent(latitude: Double, longitude: Double) -> String? {
        let memories = loadMemories()
        let now = Date()
        let cutoff: TimeInterval = 24 * 60 * 60 // 24 hours
        
        let currentLocation = CLLocation(latitude: latitude, longitude: longitude)
        
        // Find the most recent matching memory
        let match = memories
            .filter { now.timeIntervalSince($0.timestamp) < cutoff }
            .filter { memory in
                let memoryLocation = CLLocation(latitude: memory.latitude, longitude: memory.longitude)
                return currentLocation.distance(from: memoryLocation) < 500 // within 500 meters
            }
            .sorted { $0.timestamp > $1.timestamp }
            .first
        
        return match?.eventName
    }
    
    /// Look up a cached event by location name
    func recallEvent(forLocationName locationName: String) -> String? {
        let memories = loadMemories()
        let now = Date()
        let cutoff: TimeInterval = 24 * 60 * 60
        
        return memories
            .filter { now.timeIntervalSince($0.timestamp) < cutoff }
            .first { $0.locationName.lowercased() == locationName.lowercased() }?
            .eventName
    }
    
    // MARK: - Persistence
    
    private func loadMemories() -> [EventMemory] {
        guard let data = defaults.data(forKey: storageKey),
              let memories = try? JSONDecoder().decode([EventMemory].self, from: data) else {
            return []
        }
        // Clean up expired entries (older than 24h)
        let cutoff: TimeInterval = 24 * 60 * 60
        return memories.filter { Date().timeIntervalSince($0.timestamp) < cutoff }
    }
    
    private func saveMemories(_ memories: [EventMemory]) {
        if let data = try? JSONEncoder().encode(memories) {
            defaults.set(data, forKey: storageKey)
        }
    }
}
