import SwiftUI
import SwiftData

//displays previously recorded trips and stays
//records are retrieved from swiftdata and sorted newest first
struct HistoryView: View {
    
    @Environment(\.modelContext) private var modelContext
    
    //retrieves all trips, ordered by start time
    @Query(sort: \Trip.startTime, order: .reverse)
    private var trips: [Trip]
    
    //retrieves all stays, ordered by arrival time
    @Query(sort: \Stay.arrivalTime, order: .reverse)
    private var stays: [Stay]
    
    //controls which history section is displayed
    @State private var selectedSection = "Trips"
    
    var body: some View {
        NavigationStack {
            VStack {
                
                //switching between trip and stay
                Picker("History", selection: $selectedSection) {
                    Text("Trips").tag("Trips")
                    Text("Stays").tag("Stays")
                }
                .pickerStyle(.segmented)
                .padding()
                
                //display the selected section
                if selectedSection == "Trips" {
                    tripsList
                } else {
                    staysList
                }
            }
            .navigationTitle("History")
        }
    }
    
    //displays recorded trips and provides navigation to trip details
    private var tripsList: some View {
        Group {
            if trips.isEmpty {
                
                //empty when no trips recorded
                ContentUnavailableView(
                    "No trips yet",
                    systemImage: "car",
                    description: Text("Your recorded trips will appear here")
                )
            } else {
                List {
                    ForEach(trips) { trip in
                        
                        //selecting a trip opens route and statistics
                        NavigationLink {
                            TripDetailView(trip: trip)
                        } label : {
                            VStack(alignment: .leading, spacing: 6) {
                                
                                //shows whether trip is completed or still active
                                HStack {
                                    Label(
                                        trip.isComplete ? "Completed Trip" : "In Progress",
                                        systemImage: "car.fill"
                                    )
                                    
                                    Spacer()
                                    
                                    if !trip.isComplete {
                                        Text("Active")
                                            .foregroundStyle(.blue)
                                    }
                                }
                                .font(.subheadline)
                                
                                //displays starting date and time
                                Text(trip.startTime.formatted(
                                    date: .abbreviated,
                                    time: .shortened
                                ))
                                .font(.headline)
                                
                                //displays total distance and duration
                                HStack {
                                    Text(String(
                                        format: "%.2f km",
                                        trip.distance / 1000
                                    ))
                                    
                                    Text(".")
                                    Text(formatDuration(trip.duration))
                                }
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                            }
                            .padding(.vertical, 5)
                        }
                    }
                    .onDelete(perform: deleteTrips)
                    .listStyle(.plain)
                }
            }
        }
    }
    
    //displays recorded stationary periods and coordinates
    private var staysList: some View {
        Group {
            if stays.isEmpty {
                
                //empty state when no stays recorded
                ContentUnavailableView(
                    "No stays yet",
                    systemImage: "mappin",
                    description: Text("Your recorded stays will appear here")
                )
            } else {
                List {
                    ForEach(stays) { stay in
                        VStack(alignment: .leading, spacing: 6) {
                            
                            //shows whether stay is completed or active
                            HStack {
                                Label(
                                    stay.isComplete ? "Completed Stay" : "Current Stay",
                                    systemImage: "mappin.circle.fill"
                                )
                                
                                Spacer()
                                
                                if !stay.isComplete {
                                    Text("Active")
                                        .foregroundStyle(.green)
                                }
                                
                                Button {
                                    stay.isFavorite = !(stay.isFavorite ?? false)
                                    try? modelContext.save()
                                } label: {
                                    Image(systemName: (stay.isFavorite ?? false) ? "star.fill" : "star")
                                        .foregroundStyle((stay.isFavorite ?? false) ? .yellow : .gray)
                                }
                                .buttonStyle(.borderless)
                            }
                            .font(.subheadline)
                            
                            //displays when stay began
                            Text(stay.arrivalTime.formatted(
                                date: .abbreviated,
                                time: .shortened
                            ))
                            .font(.headline)
                            
                            //displays stays coordinates and duration
                            Text(
                                String(
                                    format: "%.5f, %.5f",
                                    stay.latitude,
                                    stay.longitude
                                )
                            )
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        }
                        .padding(.vertical, 5)
                    }
                    .onDelete(perform: deleteStays)
                    .listStyle(.plain)
                }
            }
        }
    }
    
    private func deleteTrips(at offsets: IndexSet) {
        for index in offsets {
            let trip = trips[index]
            
            guard trip.isComplete else {
                continue
            }
            
            let tripID = trip.id
            
            do {
                let descriptor = FetchDescriptor<GPSPoint>(
                    predicate: #Predicate {
                        $0.trip?.id == tripID
                    }
                )
                
                let points = try modelContext.fetch(descriptor)
                
                for point in points {
                    modelContext.delete(point)
                }
                
                modelContext.delete(trip)
                
            } catch {
                print("Error deleting trip:", error)
            }
        }
        
        try? modelContext.save()
    }
    
    private func deleteStays(at offsets: IndexSet) {
        for index in offsets {
            let stay = stays[index]
            
            guard stay.isComplete else {
                continue
            }
            
            let stayID = stay.id
            
            do {
                let descriptor = FetchDescriptor<GPSPoint>(
                    predicate: #Predicate {
                        $0.stay?.id == stayID
                    }
                )
                
                let points = try modelContext.fetch(descriptor)
                
                for point in points {
                    modelContext.delete(point)
                }
                
                modelContext.delete(stay)
            } catch {
                print("Error deleting stay:", error)
            }
        }
        
        try? modelContext.save()
    }
    
    //converts a duration into readable hours and minutes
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
