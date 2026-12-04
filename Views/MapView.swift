import SwiftUI
import MapKit
import SwiftData

//displays recorded trips, stays and user's location on an interactive apple map
struct MapView: View {

    //retrieves gps observations in chronological order
    @Query(sort: \GPSPoint.timestamp, order: .forward)
    private var points: [GPSPoint]

    //retrieves trips in chronological order
    @Query(sort: \Trip.startTime, order: .forward)
    private var trips: [Trip]

    //retrieves stays in chronological order
    @Query(sort: \Stay.arrivalTime, order: .forward)
    private var stays: [Stay]

    //controls map and camera
    @State private var cameraPosition: MapCameraPosition = .automatic

    var body: some View {
        Map(position: $cameraPosition) {

            // Display each trip as a connected route.
            ForEach(trips) { trip in
                let tripPoints = pointsForTrip(trip)

                //a route requires at least two gps observations to form a line
                if tripPoints.count >= 2 {
                    MapPolyline(
                        coordinates: tripPoints.map {
                            CLLocationCoordinate2D(
                                latitude: $0.latitude,
                                longitude: $0.longitude
                            )
                        }
                    )
                    .stroke(.blue, lineWidth: 5)
                }

                //trip starting location
                Annotation(
                    "Trip Start",
                    coordinate: CLLocationCoordinate2D(
                        latitude: trip.startLatitude,
                        longitude: trip.startLongitude
                    )
                ) {
                    Image(systemName: "play.circle.fill")
                        .font(.title2)
                        .foregroundStyle(.blue)
                }
            }

            //displays stays as green markers
            ForEach(stays) { stay in
                Annotation(
                    "Stay",
                    coordinate: CLLocationCoordinate2D(
                        latitude: stay.latitude,
                        longitude: stay.longitude
                    )
                ) {
                    Image(systemName: "mappin.circle.fill")
                        .font(.title)
                        .foregroundStyle(.green)
                }
            }

            //displays user's current location
            UserAnnotation()
        }
        
        //provides built in controls for location, compass and map scale
        .mapControls {
            MapUserLocationButton()
            MapCompass()
            MapScaleView()
        }
        
        //displays total number of trips and stays
        .overlay(alignment: .top) {
            HStack(spacing: 16) {
                Label("\(trips.count) Trips", systemImage: "car")
                Label("\(stays.count) Stays", systemImage: "mappin")
            }
            .font(.subheadline)
            .padding(10)
            .background(.regularMaterial)
            .clipShape(RoundedRectangle(cornerRadius: 10))
            .padding()
        }
    }

    //retrieves all observations associated with a specific trip
    private func pointsForTrip(_ trip: Trip) -> [GPSPoint] {
        points.filter { $0.trip?.id == trip.id }
    }
}
