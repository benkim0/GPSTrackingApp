import Foundation
import CoreLocation
import Combine
import SwiftData

//coordinates tracking, trip and stay detection, and swiftdata persistence
@MainActor
final class LocationManager: NSObject, ObservableObject, CLLocationManagerDelegate {
    
    //manager responsible for receiving gps updates
    private let manager = CLLocationManager()
    
    //swiftdata context to persists gps observations
    private var modelContext: ModelContext?
    
    //most recent latitude and longitude
    @Published var latitude: Double?
    @Published var longitude: Double?
    
    //current tracking statue
    @Published var status = "Ready to track"
    
    //total gps observations saved in the database
    @Published var pointsCollected = 0
    
    //indicates whether location updates are active
    @Published var isTracking = false
    
    //max distance from a stay's center before a trip is detected
    private let stationaryRadius: CLLocationDistance = 50
    
    //distance from a stay's center required to begin a trip
    private let tripStartDistance: CLLocationDistance = 100
    
    //min stationary period required to classify a stop as a stay
    private let stationaryDuration: TimeInterval = 300
    
    //max acceptable gps accuracy
    private let maximumAccuracy: CLLocationAccuracy = 50
    
    //speed below which movement is classified as stationary
    private let stationarySpeedThreshold: CLLocationSpeed = 0.8
    
    //currently active stay
    private var currentStay: Stay?
    
    //currently active trup
    private var currentTrip: Trip?
    
    //most recently processed gps location
    private var lastLocation: CLLocation?
    
    //timestamp when potential stationary period began
    private var stopCandidateStart: Date?
    
    //location where potential stationary period began
    private var stopCandidateLocation: CLLocation?
    
    //gps observations temporarily held until a stop is classified as stationary
    private var pendingStopPoints: [GPSPoint] = []
    
    override init() {
        super.init()
        
        //configure location to deliver updates
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBest
        manager.distanceFilter = kCLDistanceFilterNone
        
        //keep location updates running during stationary periods
        manager.pausesLocationUpdatesAutomatically = false
        manager.allowsBackgroundLocationUpdates = true
    }
    
    //connects manager to swiftdata and recovers unfinished trips or stays
    func configure(modelContext: ModelContext) {
        self.modelContext = modelContext
        
        do {
            //restore total number of saved observations
            let pointDescriptor = FetchDescriptor<GPSPoint>()
            pointsCollected = try modelContext.fetchCount(pointDescriptor)
            
            //find unfinished trips
            let tripDescriptor = FetchDescriptor<Trip>(
                predicate: #Predicate { $0.isComplete == false },
                sortBy: [SortDescriptor(\Trip.startTime, order: .reverse)]
            )
            
            let unfinishedTrips = try modelContext.fetch(tripDescriptor)
            
            //find unfinished stays
            let stayDescriptor = FetchDescriptor<Stay>(
                predicate: #Predicate { $0.isComplete == false },
                sortBy: [SortDescriptor(\Stay.arrivalTime, order: .reverse)]
            )
            
            let unfinishedStays = try modelContext.fetch(stayDescriptor)
            
            //retrieve most recent gps observation to restore last location
            var latestPointDescriptor = FetchDescriptor<GPSPoint>(
                sortBy: [SortDescriptor(\GPSPoint.timestamp, order: .reverse)]
            )
            latestPointDescriptor.fetchLimit = 1
            
            let latestPoint = try modelContext.fetch(latestPointDescriptor).first
            
            //clear previous in-memory before recovery
            currentTrip = nil
            currentStay = nil
            lastLocation = nil
            
            //if both unfinished trip and stay exist, restore whichever began later
            if let trip = unfinishedTrips.first,
               let stay = unfinishedStays.first {
                if trip.startTime > stay.arrivalTime {
                    currentTrip = trip
                    status = "Recovered active trip"
                } else {
                    currentStay = stay
                    status = "Recovered active stay"
                }
            } else if let trip = unfinishedTrips.first {
                //restore unfinished trip when no unfinished stay exists
                currentTrip = trip
                status = "Recovered active trip"
            } else if let stay = unfinishedStays.first {
                //restore unfinished stay when no unfinished trip exists
                currentStay = stay
                status = "Recovered active stay"
            } else {
                //no active trip or stay
                status = "Ready to track"
            }
            
            //reconstruct most recent cllocation
            if let point = latestPoint {
                lastLocation = CLLocation(
                    coordinate: CLLocationCoordinate2D(
                        latitude: point.latitude,
                        longitude: point.longitude
                    ),
                    altitude: point.altitude,
                    horizontalAccuracy: point.horizontalAccuracy,
                    verticalAccuracy: -1,
                    course: point.course,
                    speed: point.speed,
                    timestamp: point.timestamp
                )
                
                //restore coordinates
                latitude = point.latitude
                longitude = point.longitude
            }
        } catch {
            status = "Unable to restore tracking state"
            print("Swift data recover error:", error)
        }
    }
    
    //requests permission for location access at all times
    func requestPermission() {
        manager.requestAlwaysAuthorization()
    }
    
    //starts tracking
    func startTracking() {
        //location services must be enabled
        guard CLLocationManager.locationServicesEnabled() else {
            status = "Location Services are disabled"
            return
        }
        
        //swiftdata must be configured
        guard modelContext != nil else {
            status = "Database is not configured"
            return
        }
        
        //handle current authorization
        switch manager.authorizationStatus {
        case .authorizedAlways:
            manager.startUpdatingLocation()
            isTracking = true
            status = "Background GPS tracking active"
            
        case .authorizedWhenInUse:
            //background tracking requires authorization
            status = "Always location permission is required"
            manager.requestAlwaysAuthorization()
            
        case .notDetermined:
            //request authorization
            requestPermission()
            
        case .denied, .restricted:
            status = "Location permission denied"
            
        @unknown default:
            status = "Unknown authorization status"
        }
    }
    
    //stop receiving gps updates
    func stopTracking() {
        manager.stopUpdatingLocation()
        isTracking = false
        status = "Tracking Stopped"
    }
    
    //receives new gps observations
    func locationManager(
        _ manager: CLLocationManager,
        didUpdateLocations locations: [CLLocation]
    ) {
        //process newest observation and ignore locations without valid accuracy
        guard let location = locations.last,
              location.horizontalAccuracy >= 0 else {
            return
        }
        
        //update the coordinates
        latitude = location.coordinate.latitude
        longitude = location.coordinate.longitude
        
        //pass observation into trip and stay detection system
        processLocation(location)
    }
    
    //route gps observation to appropriate trip or stay process
    private func processLocation(_ location: CLLocation) {
        //first observation establishes an initial stay
        if currentStay == nil && currentTrip == nil {
            createStay(at: location)
            return
        }
        
        //continue monitoring movement while a stay is active
        if let stay = currentStay {
            processStationaryLocation(location, stay: stay)
            return
        }
        
        //continue monitoring movement while a trip is active
        if currentTrip != nil {
            processTripLocation(location)
        }
    }
    
    //process a gps observation while the user is statioary
    private func processStationaryLocation(_ location: CLLocation, stay: Stay) {
        //converts coordinates into cllocation for distance calculations
        let stayLocation = CLLocation(
            latitude: stay.latitude,
            longitude: stay.longitude
        )
        
        //moving beyond the trip-start threshold
        let distance = location.distance(from: stayLocation)
        
        if distance > tripStartDistance {
            let previous = lastLocation ?? location
            
            stay.departureTime = previous.timestamp
            stay.duration = max(0, previous.timestamp.timeIntervalSince(stay.arrivalTime))
            
            stay.isComplete = true
            
            currentStay = nil
            
            let trip = Trip(
                startTime: previous.timestamp,
                latitude: previous.coordinate.latitude,
                longitude: previous.coordinate.longitude
            )
            
            currentTrip = trip
            modelContext?.insert(trip)
            
            recordTripPoint(location, previous: previous)
            status = "Trip detected"
            return
        }
        
        stay.duration = max(0, location.timestamp.timeIntervalSince(stay.arrivalTime))
        
        stay.observationCount += 1
        
        let point = GPSPoint(location: location)
        point.stay = stay
        
        lastLocation = location
        
        savePoint(point)
        status = "Stationary"
    }
    
    private func findMatchingSavedPlace(
        for location: CLLocation
    ) -> SavedPlace? {
        
        guard let modelContext else {
            return nil
        }
        
        do {
            let descriptor = FetchDescriptor<SavedPlace>()
            let savedPlaces = try modelContext.fetch(descriptor)
            
            return savedPlaces
                .compactMap { place -> (SavedPlace, CLLocationDistance)? in
                    let placeLocation = CLLocation(
                        latitude: place.latitude,
                        longitude: place.longitude
                    )
                    
                    let distance = location.distance(from: placeLocation)
                    
                    guard distance <= place.radius else {
                        return nil
                    }
                    
                    return (place, distance)
                }
                .min {$0.1 < $1.1 }?
                .0
        } catch {
            print("Saved place lookup error:", error)
            return nil
        }
    }
    
    
    private func createStay(at location: CLLocation) {
        let stay = Stay(
            date : location.timestamp,
            latitude: location.coordinate.latitude,
            longitude: location.coordinate.longitude
        )
        
        stay.savedPlace = findMatchingSavedPlace(for: location)
        currentStay = stay
        modelContext?.insert(stay)
        
        let point = GPSPoint(location: location)
        point.stay = stay
        
        lastLocation = location
        
        savePoint(point)
        status = "Stationary"
    }
    
    private func processTripLocation(_ location: CLLocation) {
        if let candidateLocation = stopCandidateLocation,
           let candidateStart = stopCandidateStart {
            let distance = location.distance(from: candidateLocation)
            
            if distance > tripStartDistance {
                assignPendingPointsToTrip()
                
                stopCandidateStart = nil
                stopCandidateLocation = nil
                
                recordTripPoint(
                    location,
                    previous: lastLocation ?? location
                )
                
                status = "Trip in progress"
                return
            }
            
            let point = GPSPoint(location: location)
            pendingStopPoints.append(point)
            savePoint(point)
            
            if location.timestamp.timeIntervalSince(candidateStart) >= stationaryDuration {
                completeTripAndCreateStay(
                    at: candidateLocation,
                    startTime: candidateStart
                )
            }
            return
        }
        
        if let previous = lastLocation {
            let distance = location.distance(from: previous)
            
            let speedIsSlow = location.speed < 0 || location.speed < stationarySpeedThreshold
            
            if distance <= stationaryRadius && speedIsSlow {
                stopCandidateStart = location.timestamp
                stopCandidateLocation = location
                
                let point = GPSPoint(location: location)
                pendingStopPoints.append(point)
                savePoint(point)
                
                status = "Checking for stationary period"
                return
            }
            
            recordTripPoint(location, previous: previous)
        } else {
            recordTripPoint(location, previous: location)
        }
        status = "Trip in progress"
    }
    
    private func recordTripPoint(_ location: CLLocation, previous: CLLocation) {
        guard let trip = currentTrip else {
            return
        }
        
        let point = GPSPoint(location: location)
        point.trip = trip
        
        let distance = previous.distance(from: location)
        
        trip.distance += distance
        
        trip.duration = max(0, location.timestamp.timeIntervalSince(trip.startTime))
        
        if trip.duration > 0 {
            trip.averageSpeed = trip.distance / trip.duration
        }
        
        lastLocation = location
        
        savePoint(point)
    }
    
    private func completeTripAndCreateStay(
        at location: CLLocation,
        startTime: Date
    ) {
        guard let trip = currentTrip else {
            return
        }
        
        trip.endTime = startTime
        
        trip.endLatitude = location.coordinate.latitude
        trip.endLongitude = location.coordinate.longitude
        
        trip.duration = max(0, startTime.timeIntervalSince(trip.startTime))
        
        if trip.duration > 0 {
            trip.averageSpeed = trip.distance / trip.duration
        }
        
        trip.isComplete = true
        
        let stay = Stay(
            date: startTime,
            latitude: location.coordinate.latitude,
            longitude: location.coordinate.longitude
        )
        
        stay.savedPlace = findMatchingSavedPlace(for: location)
        
        stay.observationCount = pendingStopPoints.count
        currentStay = stay
        modelContext?.insert(stay)
        
        for point in pendingStopPoints {
            point.trip = nil
            point.stay = stay
        }
        
        pendingStopPoints.removeAll()
        
        currentTrip = nil
        
        stopCandidateStart = nil
        stopCandidateLocation = nil
        
        lastLocation = location
        
        saveChanges()
        status = "Stay detected"
    }
    
    private func assignPendingPointsToTrip() {
        guard let trip = currentTrip else {
            return
        }
        
        for point in pendingStopPoints {
            point.trip = trip
            point.stay = nil
        }
        
        pendingStopPoints.removeAll()
        saveChanges()
    }
    
    private func savePoint(_ point: GPSPoint) {
        guard let modelContext else {
            return
        }
        
        modelContext.insert(point)
        
        do {
            try modelContext.save()
            pointsCollected += 1
        } catch {
            modelContext.rollback()
            status = "Failed to save GPS observation"
            print("Swift data save error:", error)
        }
    }
    
    private func saveChanges() {
        guard let modelContext else {
            return
        }
        
        do {
            try modelContext.save()
        } catch {
            modelContext.rollback()
            status = "Failed to save tracking data"
            print("Swift data save error:", error)
        }
    }
    
    func locationManager(
        _ manager: CLLocationManager,
        didFailWithError error: Error
    ) {
        if let locationError = error as? CLError,
           locationError.code == .locationUnknown {
            return
        }
        
        status = "Location error: \(error.localizedDescription)"
        print("Location error:", error)
    }
    
    func locationManagerDidChangeAuthorization(
        _ manager: CLLocationManager
    ) {
        switch manager.authorizationStatus {
        case .authorizedAlways:
            status = "Always location permission granted"
            
        case .authorizedWhenInUse:
            status = "Only While Using permission granted"
            
        case .denied, .restricted:
            status = "Location permission denied"
            stopTracking()
            
        case .notDetermined:
            status = "Waiting for location permission"
            
        @unknown default:
            status = "Unknown authorization status"
        }
    }
}
