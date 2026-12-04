import Foundation
import CoreLocation
import Combine

//converts geographic coordinates into human readable addresses using Apple's reverse geocoding
@MainActor
final class LocationGeocoder: ObservableObject {
    
    //holds the formatted address
    @Published var address: String = "Finding location . . ."
    
    //initialize geocoding service
    private let geocoder = CLGeocoder()
    
    //looks up a location name from the supplied latitude and longitude
    func lookup(latitude: Double, longitude: Double) async {
        
        //creates a location from coordinates
        let location = CLLocation(
            latitude: latitude,
            longitude: longitude
        )
        
        do {
            //request address information
            let placemarks = try await geocoder.reverseGeocodeLocation(location)
            
            //use first returned placemark
            guard let place = placemarks.first else {
                address = "Unknown location"
                return
            }
            
            //collect available address components
            //missing components are excluded
            let parts = [
                place.name,
                place.locality,
                place.administrativeArea
            ].compactMap { $0 }
            
            //combine components into readable address
            address = parts.isEmpty
            ? "Unknown location"
            : parts.joined(separator: ", ")
        } catch {
            //fallback if geocode request fails
            address = "Location unavailable"
            print("Geocoding error:", error)
        }
    }
}
