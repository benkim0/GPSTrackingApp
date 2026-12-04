import Foundation
import SwiftData

//model that represents time spent at a stationary location
@Model
final class Stay {
    
    //unique identifier
    @Attribute(.unique)
    var id: UUID
    
    //first time detected
    var arrivalTime: Date
    
    //when stay ended
    var departureTime: Date?
    
    //coordinates of stay
    var latitude: Double
    var longitude: Double
    
    //length between start and end of stay
    var duration: Double
    
    //number of points associated with this stay
    var observationCount: Int
    
    //indicates whether stay has ended
    var isComplete: Bool
    
    //favorite tab
    var isFavorite: Bool?
    
    //saving location automatically
    var savedPlace: SavedPlace?
    
    //initializes a new stay instance
    init(date: Date, latitude: Double, longitude: Double) {
        self.id = UUID()
        
        self.arrivalTime = date
        self.departureTime = nil
        
        self.latitude = latitude
        self.longitude = longitude
        
        self.duration = 0
        self.observationCount = 1
        
        self.isComplete = false
        self.isFavorite = false
        self.savedPlace = nil
    }
}

