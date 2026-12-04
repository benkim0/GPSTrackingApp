import SwiftUI
import SwiftData
import Charts

//model that finds time spent staying at a certain place
struct StayAnalyticsView: View {
    @Query(sort: \Stay.arrivalTime, order: .reverse)
    private var stays: [Stay]
    
    private var weeklyStays: [(name: String, hours: Double)] {
        let calendar = Calendar.current
        let now = Date()
        
        guard let weekStart = calendar.dateInterval(
            of: .weekOfYear,
            for: now
        )?.start else {
            return []
        }
        
        let grouped = Dictionary(grouping: stays.filter { stay in
            stay.arrivalTime < now && (stay.departureTime ?? now) > weekStart
        }) { stay in
            let existing = stays.first { other in
                other.id != stay.id &&
                CLLocation(
                    latitude: other.latitude,
                    longitude: other.longitude
                ).distance(from: CLLocation(
                    latitude: stay.latitude,
                    longitude: stay.longitude
                )) < 100
            }
            
            return existing?.id.uuidString ?? stay.id.uuidString
        }
        
        return grouped.values.map { group in
            let hours = group.reduce(0.0) { total, stay in
                let start = max(stay.arrivalTime, weekStart)
                let end = min(stay.departureTime ?? now, now)
                
                return total + max(0, end.timeIntervalSince(start)) / 3600
            }
            
            let first = group[0]
            
            let name =
            String(format: "%.4f, %.4f", first.latitude, first.longitude)
            
            return(name: name, hours: hours)
        }
        .sorted { $0.hours > $1.hours }
    }
    
    var body: some View {
        NavigationStack {
            List {
                Section("This Week") {
                    let total = weeklyStays.reduce(0) {
                        $0 + $1.hours
                    }
                    
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Total stationary time")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        
                        Text("\(total, specifier: "%.1f") hours")
                            .font(.largeTitle.bold())
                    }
                    .padding(.vertical, 8)
                }
                
                Section("Time at Each Location") {
                    if weeklyStays.isEmpty {
                        Text("No stay data recorded this week")
                            .foregroundStyle(.secondary)
                    }
                    
                    ForEach(weeklyStays, id: \.name) { place in
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text(place.name)
                                    .fontWeight(.medium)
                                
                                Spacer()
                                
                                Text("\(place.hours, specifier: "%.1f") hrs")
                                    .foregroundStyle(.secondary)
                            }
                            
                            GeometryReader { geometry in
                                ZStack(alignment: .leading) {
                                    Capsule()
                                        .fill(.gray.opacity(0.2))
                                    
                                    Capsule()
                                        .fill(.blue)
                                        .frame(
                                            width: geometry.size.width *
                                            min(place.hours / max(weeklyStays.first?.hours ?? 1, 1), 1)
                                        )
                                }
                            }
                            .frame(height: 10)
                        }
                        .padding(.vertical, 5)
                    }
                }
            }
            .navigationTitle("Stay Data")
        }
    }
}
