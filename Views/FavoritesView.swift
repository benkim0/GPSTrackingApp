import SwiftUI
import SwiftData

//tab to add a favorite trip or stay
struct FavoritesView: View {
    
    @Environment(\.modelContext) private var modelContext
    
    @Query(sort: \Trip.startTime, order: .reverse)
    private var trips: [Trip]
    
    @Query(sort: \Stay.arrivalTime, order: .reverse)
    private var stays: [Stay]
    
    @State private var selectedSection = "Trips"
    
    private var favoriteTrips: [Trip] {
        trips.filter { $0.isFavorite == true }
    }
    
    private var favoriteStays: [Stay] {
        stays.filter { $0.isFavorite == true }
    }
    
    var body: some View {
        NavigationStack {
            VStack {
                Picker("Favorites", selection: $selectedSection) {
                    Text("Trips").tag("Trips")
                    Text("Stays").tag("Stays")
                }
                .pickerStyle(.segmented)
                .padding()
                
                if selectedSection == "Trips" {
                    tripsList
                } else {
                    staysList
                }
            }
            .navigationTitle("Favorites")
        }
    }
    
    private var tripsList: some View {
        Group {
            if favoriteTrips.isEmpty {
                ContentUnavailableView(
                    "No Favorite Trips",
                    systemImage: "star",
                    description: Text("Trips you favorite will appear here")
                )
            } else {
                List {
                    ForEach(favoriteTrips) { trip in
                        HStack {
                            NavigationLink {
                                TripDetailView(trip: trip)
                            } label: {
                                VStack(alignment: .leading, spacing: 6) {
                                    Label(trip.isComplete ? "Completed Trip" : "In Progress", systemImage: "car.fill")
                                        .font(.subheadline)
                                    Text(trip.startTime.formatted(
                                        date: .abbreviated,
                                        time: .shortened
                                    ))
                                    .font(.headline)
                                    
                                    HStack {
                                        Text(String(
                                            format: "%.2f km", trip.distance / 1000
                                        ))
                                        
                                        Text(".")
                                        
                                        Text(formatDuration(trip.duration))
                                    }
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                                }
                                .padding(.vertical, 5)
                            }
                            
                            Button {
                                trip.isFavorite = false
                                try? modelContext.save()
                            } label: {
                                Image(systemName: "star.fill")
                                    .foregroundStyle(.yellow)
                            }
                            .buttonStyle(.borderless)
                        }
                    }
                }
                .listStyle(.plain)
            }
        }
    }
    
    private var staysList: some View {
        Group {
            if favoriteStays.isEmpty {
                ContentUnavailableView(
                    "No Favorite Stays",
                    systemImage: "star",
                    description: Text("Stays you favorite will appear here")
                )
            } else {
                List {
                    ForEach(favoriteStays) { stay in
                        HStack {
                            VStack(alignment: .leading, spacing: 6) {
                                Label(
                                    stay.isComplete ? "Completed Stay" : "Stay in Progress", systemImage: "mappin.circle.fill"
                                )
                                .font(.subheadline)
                                
                                Text(String(
                                    format: "%.5f, %.5f",
                                    stay.latitude,
                                    stay.longitude
                                ))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            }
                            Spacer()
                            
                            Button {
                                stay.isFavorite = false
                                try? modelContext.save()
                            } label: {
                                Image(systemName: "star.fill")
                                    .foregroundStyle(.yellow)
                            }
                            .buttonStyle(.borderless)
                        }
                        .padding(.vertical, 5)
                    }
                }
                .listStyle(.plain)
            }
        }
    }
    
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
