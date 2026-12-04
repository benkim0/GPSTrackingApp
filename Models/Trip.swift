import Foundation
import SwiftData

//model that represents a journey between locations
@Model
final class Trip {
    
    //unique identifier
    @Attribute(.unique)
    var id: UUID
    
    //when trip started
    var startTime: Date
    
    //when trip ended
    var endTime: Date?
    
    //coordinates of trip start location
    var startLatitude: Double
    var startLongitude: Double
    
    //coordinates of trip end location
    var endLatitude: Double?
    var endLongitude: Double?
    
    //total distance traveled
    var distance: Double
    
    //total trip duration
    var duration: Double
    
    //average travel speed
    var averageSpeed: Double
    
    //indicates if trip has ended
    var isComplete: Bool
    
    //favorite tab
    var isFavorite: Bool?
    
    //creates new trip instance
    init(startTime: Date, latitude: Double, longitude: Double) {
        self.id = UUID()
        
        self.startTime = startTime
        self.endTime = nil
        
        self.startLatitude = latitude
        self.startLongitude = longitude
        
        self.endLatitude = nil
        self.endLongitude = nil
        
        self.distance = 0
        self.duration = 0
        self.averageSpeed = 0
        
        self.isComplete = false
        self.isFavorite = false
    }
}
