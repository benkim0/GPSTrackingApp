import SwiftUI
import SwiftData

//model that adds a saved place
struct SavedPlaceView: View {
    @Environment(\.modelContext) private var modelContext

    @Query(sort: \SavedPlace.dateCreated, order: .reverse)
    private var savedPlaces: [SavedPlace]
    
    @State private var showingAddPlace = false
    
    var body: some View {
        NavigationStack {
            List {
                if savedPlaces.isEmpty {
                    ContentUnavailableView(
                        "No Saved Places",
                        systemImage: "mappin.and.ellipse",
                        description: Text("Add locations you visit frequently")
                    )
                } else {
                    ForEach(savedPlaces) { place in
                        VStack(alignment: .leading, spacing: 6) {
                            Text(place.name)
                                .font(.headline)
                            
                            Text(place.category)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                            
                            Text(
                                String(
                                    format: "%.5f, %.5f",
                                    place.latitude,
                                    place.longitude
                                )
                            )
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        }
                    }
                    .onDelete(perform: deletePlaces)
                }
            }
            .navigationTitle("Saved Places")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showingAddPlace = true
                    } label: {
                        Image(systemName: "plus")
                    }
                }
                
                ToolbarItem(placement: .topBarLeading) {
                    EditButton()
                }
            }
            .sheet(isPresented: $showingAddPlace) {
                AddSavedPlaceView()
            }
        }
    }
    
    private func deletePlaces(at offsets: IndexSet) {
        for index in offsets {
            let place = savedPlaces[index]
            
            for stay in place.stays {
                stay.savedPlace = nil
            }
            
            modelContext.delete(place)
        }
        
        do {
            try modelContext.save()
        } catch {
            print("Failed to delete saved place:", error)
        }
    }
}
