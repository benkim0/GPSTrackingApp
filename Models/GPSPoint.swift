import Foundation
import CoreLocation
import SwiftData

//model that represents a single gps observation
@Model
final class GPSPoint {
    
    //unique identifier for each observation
    @Attribute(.unique)
    var id: UUID
    
    //latitude & longitude identify geographic position
    var latitude: Double
    var longitude: Double
    
    //time observation recorded
    var timestamp: Date
    
    //estimated accuracy of the coordinates
    var horizontalAccuracy: Double
    
    //elevation above sea level
    var altitude: Double
    
    //recorded movement speed
    var speed: Double
    
    //direction of travel relative to true north
    var course: Double
    
    //optional relationship to the trip associated with this observation
    var trip: Trip?
    
    //optional relationship to the stay associated with this observation
    var stay: Stay?
    
    //creates a persistent gps observation
    init(location: CLLocation) {
        self.id = UUID()
        self.latitude = location.coordinate.latitude
        self.longitude = location.coordinate.longitude
        self.timestamp = location.timestamp
        self.horizontalAccuracy = location.horizontalAccuracy
        
        self.altitude = location.altitude
        self.speed = location.speed
        self.course = location.course
        
        //initally unassigned, lm.swift associates it with a trip or a stay during processing
        self.trip = nil
        self.stay = nil
    }
}
