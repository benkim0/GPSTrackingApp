import SwiftUI
import MapKit
import SwiftData
import Combine

//displays route, location, and statistics for a trip
struct TripDetailView: View {
    
    //the current trip being displayed
    let trip: Trip
    
    @Environment(\.modelContext) private var modelContext
    
    //resolves the starting coordinates into a readable address
    @StateObject private var startGeocoder = LocationGeocoder()
    
    //resolves the ending coordinates into a readable address
    @StateObject private var endGeocoder = LocationGeocoder()
    
    @StateObject private var gasStationService = GasStationService()
    
    //fetches gps observations in chronological order
    @Query(sort: \GPSPoint.timestamp, order: .forward)
    private var allPoints: [GPSPoint]
    
    //filters points to include only those for the current trip
    private var tripPoints: [GPSPoint] {
        allPoints.filter { $0.trip?.id == trip.id }
    }
    
    //converts points into mapkit coordinates
    private var coordinates: [CLLocationCoordinate2D] {
        tripPoints.map {
            CLLocationCoordinate2D(
                latitude: $0.latitude,
                longitude: $0.longitude
            )
        }
    }
    
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                
                Map {
                    //draw recorded route when at least two observations exist
                    if coordinates.count >= 2 {
                        MapPolyline(coordinates: coordinates)
                            .stroke(.blue, lineWidth: 5)
                    }
                    
                    //mark trip's starting location
                    Annotation("Start", coordinate: startCoordinate) {
                        Image(systemName: "play.circle.fill")
                            .font(.title)
                            .foregroundStyle(.green)
                    }
                    
                    //display ending location only after trip is complete
                    if trip.isComplete,
                       let endCoordinate {
                        Annotation("End", coordinate: endCoordinate) {
                            Image(systemName: "flag.circle.fill")
                                .font(.title)
                                .foregroundStyle(.red)
                        }
                    }
            
                    ForEach(gasStationService.stations) { station in
                        Annotation(station.name, coordinate: station.coordinate) {
                            Image(systemName: "fuelpump.fill")
                                .font(.title2)
                                .foregroundStyle(.orange)
                        }
                    }
                }
                .frame(height: 350)
                .clipShape(RoundedRectangle(cornerRadius: 16))
                
                VStack(alignment: .leading, spacing: 12) {
                    Text("Trip Information")
                        .font(.title2.bold())
                    
                    //reverse-geocoded starting and ending locations
                    informationRow(
                        "From",
                        value: startGeocoder.address)
                    
                    if trip.isComplete {
                        informationRow(
                            "To",
                            value: endGeocoder.address)
                    }
                    
                    //distance, duration, average speed
                    informationRow(
                        "Distance",
                        value: String(format: "%.2f km", trip.distance / 1000)
                    )
                    
                    informationRow(
                        "Duration",
                        value: formatDuration(trip.duration)
                    )
                    
                    informationRow(
                        "Average speed",
                        value: String(format: "%.1f km/h", trip.averageSpeed)
                    )
                    
                    //amount of points during the trip
                    informationRow(
                        "GPS observations",
                        value: "\(tripPoints.count)"
                    )
                }
                
                VStack(alignment: .leading, spacing: 12) {
                    Text("Gas Stations Along Route")
                        .font(.title2.bold())
                    
                    if gasStationService.isLoading {
                        ProgressView("Finding gas stations...")
                    } else if let error = gasStationService.errorMessage {
                        Text(error)
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(gasStationService.stations) { station in
                            VStack(alignment: .leading, spacing: 4) {
                                Text(station.name)
                                    .font(.headline)
                                
                                Text(station.address)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                
                                if let price = station.regularPrice {
                                    Text(String(format: "$%.2f / gallon", price))
                                        .font(.subheadline)
                                        .foregroundStyle(.green)
                                    
                                    if let reportedAt = station.priceReportedAt {
                                        Text("Reported: \(reportedAt.formatted(date: .abbreviated, time: .shortened))")
                                            .font(.caption2)
                                            .foregroundStyle(.secondary)
                                    }
                                } else {
                                    Text("Price unavailable")
                                        .font(.subheadline)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .padding(.vertical, 5)
                        }
                    }
                    
                    Button("Find Gas Stations") {
                        Task {
                            await gasStationService.findStations(along: coordinates)
                        }
                    }
                    .buttonStyle(.borderedProminent)
                }
            }
            .padding()
        }
        //turn trip's starting and ending coordinates into addresses
        .task(id: trip.id) {
            await startGeocoder.lookup(
                latitude: trip.startLatitude,
                longitude: trip.startLongitude
            )
            
            if let latitude = trip.endLatitude,
               let longitude = trip.endLongitude {
                await endGeocoder.lookup(
                    latitude: latitude,
                    longitude: longitude
                )
            }
        }
        .navigationTitle("Trip Details")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    trip.isFavorite = !(trip.isFavorite ?? false)
                    
                    do {
                        try modelContext.save()
                    } catch {
                        print("Failed to update trip facorite:", error)
                    }
                } label: {
                    Image(systemName: (trip.isFavorite ?? false) ? "star.fill" : "star")
                        .foregroundStyle((trip.isFavorite ?? false) ? .yellow : .primary)
                }
                .accessibilityLabel(
                    (trip.isFavorite ?? false) ? "Remove from favorites" : "Add to favorites"
                )
            }
        }
    }
    
    //converts starting location into mapkit coordinate
    private var startCoordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(
            latitude: trip.startLatitude,
            longitude: trip.startLongitude
        )
    }
    
    //returns ending coordinate when both values are available
    private var endCoordinate: CLLocationCoordinate2D? {
        guard let latitude = trip.endLatitude,
              let longitude = trip.endLongitude else {
            return nil
        }
        
        return CLLocationCoordinate2D(
            latitude: latitude,
            longitude: longitude
        )
    }
    
    //label and value row for trip information
    private func informationRow(_ title: String, value: String) -> some View {
        HStack {
            Text(title)
                .foregroundStyle(.secondary)
            
            Spacer()
            
            Text(value)
                .fontWeight(.medium)
        }
    }
    
    //converts duration into hours and minutes
    private func formatDuration(_ seconds: Double) -> String {
        let totalMinutes = Int(seconds / 60)
        let hours = totalMinutes / 60
        let minutes = totalMinutes % 60
        
        if hours > 0 {
            return "\(hours)h \(minutes)m"
        }
        
        return "\(minutes)m"
    }
}

