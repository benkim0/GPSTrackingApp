import SwiftUI
import SwiftData

//main entry point of app, loads ContentView, the main interface, and inititalizes SwiftData's shared model container to store, track and manage GPS points

@main
struct GPSApp: App {
    var body: some Scene {
        WindowGroup {
            
            //loads main app interface
            ContentView()
        }
        
        //creates the shared data container and registers the models that the application will persist
        .modelContainer(for: [GPSPoint.self, Trip.self, Stay.self, SavedPlace.self])
    }
}

//Breakdown
//Uses CoreLocation which communicates with Apple's built in location hardware
    //Phone receives GPS signals from satellites
    //Phone uses satellite signals to calculate geographic position

//Phone uses physical GPS hardware to collect location information
//Continuously collects data as the user moves
//Processes and stores these sensor observations

//Smart app?
//Automatic trip/stay detection
//Saved places
//Favorites tab
//Weekly stay analytics
//Gas price lookup/retreival
