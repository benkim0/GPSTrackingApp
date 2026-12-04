import SwiftUI
import SwiftData

//View of the main application
//Provides tab-based navigation and initializes location manager

struct ContentView: View {
    
    // Access to swiftdata database
    @Environment(\.modelContext) private var modelContext
    
    // Owns location tracking logic and published updates
    @StateObject private var locationManager = LocationManager()
    
    // Tabview provides navigation between the dashboard, map, and hostory view
    var body: some View {
        TabView {
            dashboard
                .tabItem {
                    Label("Dashboard", systemImage: "location.circle")
                }
            
            MapView()
                .tabItem {
                    Label("Map", systemImage: "map")
                }
            
            HistoryView()
                .tabItem {
                    Label("History", systemImage: "clock.arrow.circlepath")
                }
            SavedPlaceView()
                .tabItem {
                    Label("Places", systemImage: "mappin.and.ellipse")
                }
            FavoritesView()
                .tabItem {
                    Label("Favorites", systemImage: "star.fill")
                }
            StayAnalyticsView()
                .tabItem {
                    Label("Analytics", systemImage: "chart.bar.fill")
                }
        }
    }
    
    // Display tracking status, gps statistics, and tracking controls
    private var dashboard: some View {
        VStack(spacing: 20) {
            
            // App icon and title
            Image(systemName: "location.circle.fill")
                .font(.system(size:55))
                .foregroundStyle(.blue)
            
            Text("GPS App")
                .font(.largeTitle)
                .fontWeight(.bold)
            
            //Curent status reported by lm.swift
            Text(locationManager.status)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            
            //Total # of gps observations saved
            Text("Points Collected: \(locationManager.pointsCollected)")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            
            //Displays most recently recorded coordinates
            if let latitude = locationManager.latitude,
               let longitude = locationManager.longitude {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Latitude: \(latitude)")
                    Text("Longitude: \(longitude)")
                }
                .font(.system(.body, design: .monospaced))
                .padding()
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.gray.opacity(0.1))
                .clipShape(RoundedRectangle(cornerRadius: 12))
            }
            
            //Requests permission for location tracking
            Button("Request Location Permission") {
                locationManager.requestPermission()
            }
            .buttonStyle(.bordered)
            
            //Starts or stops tracking
            Button(locationManager.isTracking ? "Stop Tracking" : "Start Tracking") {
                if locationManager.isTracking {
                    locationManager.stopTracking()
                } else {
                    locationManager.startTracking()
                }
            }
            .buttonStyle(.borderedProminent)
        }
        .padding()
        .onAppear {
            locationManager.configure(modelContext: modelContext)
        }
    }
}

#Preview {
    ContentView()
}
