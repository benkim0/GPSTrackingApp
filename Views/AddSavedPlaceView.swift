import SwiftUI
import SwiftData
import CoreLocation
import Combine

//tab to add a saved place
struct AddSavedPlaceView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    
    @State private var name = ""
    @State private var category = "Other"
    @State private var latitude = ""
    @State private var longitude = ""
    
    @StateObject private var locationProvider = CurrentLocationProvider()
    
    private let categories = [
        "Home",
        "Work",
        "School",
        "Gym",
        "Restaurant",
        "Shopping",
        "Other"
    ]
    
    var body: some View {
        NavigationStack {
            Form {
                Section("Place Information") {
                    TextField("Place Name", text: $name)
                    
                    Picker("Category", selection: $category) {
                        ForEach(categories, id: \.self) { item in Text(item)
                        }
                    }
                }
                
                Section("Coordinates") {
                    Button {
                        locationProvider.requestCurrentLocation()
                    } label: {
                        Label("Use Current Location", systemImage: "location.fill")
                    }
                    
                    if !locationProvider.statusMessage.isEmpty {
                        Text(locationProvider.statusMessage)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    
                    TextField("Latitude", text: $latitude)
                        .keyboardType(.numbersAndPunctuation)
                    
                    TextField("Longitude", text: $longitude)
                        .keyboardType(.numbersAndPunctuation)
                }
            }
            
            .onReceive(locationProvider.$coordinate.compactMap { $0 }) {
                coordinate in
                latitude = String(coordinate.latitude)
                longitude = String(coordinate.longitude)
            }
            
            .navigationTitle("Add Saved Place")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
                
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        savePlace()
                    }
                    .disabled(!canSave)
                }
            }
        }
    }
    
    private var canSave: Bool {
        guard
            !name.trimmingCharacters(in: .whitespaces).isEmpty,
            let lat = Double(latitude),
            let lon = Double(longitude)
                else {
            return false
        }
        
        return (-90...90).contains(lat) && (-180...180).contains(lon)
    }
    
    private func savePlace() {
        guard
            canSave,
            let lat = Double(latitude),
            let lon = Double(longitude)
                else {
            return
        }
        
        let place = SavedPlace(
            name: name.trimmingCharacters(in: .whitespaces),
            category: category,
            latitude: lat,
            longitude: lon
        )
        
        modelContext.insert(place)
        
        do {
            try modelContext.save()
            dismiss()
        } catch {
            print("Failed to save location:", error)
        }
    }
}

final class CurrentLocationProvider: NSObject,ObservableObject, CLLocationManagerDelegate {
        
    private let manager = CLLocationManager()
        
    @Published var coordinate: CLLocationCoordinate2D?
    @Published var statusMessage = ""
        
    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBest
    }
        
    func requestCurrentLocation() {
        switch manager.authorizationStatus {
        case .notDetermined:
            manager.requestWhenInUseAuthorization()
        
        case .authorizedAlways, .authorizedWhenInUse:
            manager.requestLocation()
            
        case .denied, .restricted:
            statusMessage = "Location permission is disabled"
                
        @unknown default:
            statusMessage = "Unable to detemine location permission"
        }
    }
        
    func locationManagerDidChangeAuthorization(
        _ manager: CLLocationManager
    ) {
        if manager.authorizationStatus == .authorizedWhenInUse || manager.authorizationStatus == .authorizedAlways {
            manager.requestLocation()
        }
    }
        
    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.last else {
            return
        }
        
        DispatchQueue.main.async {
            self.coordinate = location.coordinate
            self.statusMessage = "Current location obtained"
        }
    }
        
    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        DispatchQueue.main.async {
            self.statusMessage = "Unable to get current location"
        }
    }
}

