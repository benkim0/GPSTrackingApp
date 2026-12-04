import Foundation
import SwiftData

//model that represents a saved place
@Model
final class SavedPlace {
    
    //unique id
    @Attribute(.unique)
    var id: UUID
    
    //place information
    var name: String
    var category: String
    
    //geographic coordinates
    var latitude: Double
    var longitude: Double
    
    //geofence
    var radius: Double
    
    //metadata
    var dateCreated: Date
    @Relationship(deleteRule: .nullify, inverse: \Stay.savedPlace)
    var stays: [Stay] = []
    
    //initializing new instance
    init(
        name: String,
        category: String,
        latitude: Double,
        longitude: Double,
        radius: Double = 100
    ) {
        self.id = UUID()
        self.name = name
        self.category = category
        self.latitude = latitude
        self.longitude = longitude
        self.radius = radius
        self.dateCreated = Date()
    }
}
