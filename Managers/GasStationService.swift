import Foundation
import MapKit
import Combine

//finds gas stations along a certain route using MapKit, and retrieves current regular gas prices using an API scraper
struct GasStation: Identifiable {
    let id = UUID()
    let name: String
    let coordinate: CLLocationCoordinate2D
    let address: String
    let regularPrice: Double?
    let priceReportedAt: Date?
}

struct ScrappaResponse: Decodable {
    let success: Bool
    let data: ScrappaData
}

struct ScrappaData: Decodable {
    let stations: ScrappaStations
}

struct ScrappaStations: Decodable {
    let results: [ScrappaStation]
}

struct ScrappaAddress: Decodable {
    let line1: String
    let postalCode: String
}

struct ScrappaStation: Decodable {
    let name: String
    let latitude: Double
    let longitude: Double
    let address: ScrappaAddress
    let prices: [ScrappaPrice]?
}

struct ScrappaPrice: Decodable {
    let fuelProduct: String
    let credit: ScrappaCredit?
    let price: Double?
    let postedTime: String?
}

struct ScrappaCredit: Decodable {
    let postedTime: String
    let price: Double
}

@MainActor
class GasStationService: ObservableObject {
    @Published var stations: [GasStation] = []
    @Published var isLoading = false
    @Published var errorMessage: String?
    
    private func normalizeAddress(_ address: String) -> String {
        var normalized = address
            .lowercased()
            .components(separatedBy: ",")[0]

        let replacements = [
            "county road": "cr",
            "county rd": "cr",
            "new york state route": "ny",
            "new york route": "ny",
            "new york": "ny",
            "street": "st",
            "road": "rd",
            "avenue": "ave",
            "boulevard": "blvd",
            "highway": "hwy"
        ]

        for (original, replacement) in replacements {
            normalized = normalized.replacingOccurrences(
                of: original,
                with: replacement
            )
        }

        return normalized
            .filter { $0.isLetter || $0.isNumber }
    }
    
    func fetchGasPrices(zipCode: String) async throws -> [ScrappaStation] {
        
        var components = URLComponents(
            string: "https://scrappa.co/api/gasbuddy/stations"
        )!
        
        components.queryItems = [
            URLQueryItem(name: "search", value: zipCode),
            URLQueryItem(name: "fuel", value: "1"),
            URLQueryItem(name: "maxAge", value: "48")
        ]
        
        guard let url = components.url else {
            throw URLError(.badURL)
        }
        
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        
        request.setValue(
            "eyJpdiI6Ik9ySkNsQ0tQTHBKZzVCRGI1Yk45ZUE9PSIsInZhbHVlIjoib1NDcFNrWCtxY3dlQThONndKMGtQOWFrU04vOWVXOGkwUEZpMnpPVHBHK3dVbVhrQitJRlJVUEpGd1dqcFJjViIsIm1hYyI6IjBhNDlkOTFhMDM0N2ExMGViNzIwNWIzMDdlMWJlYmZiNDliNWM1OGQ1YzMxNDkzM2VhN2YxZjM3MGJkNjMyYWQiLCJ0YWciOiIifQ==",
            forHTTPHeaderField: "X-API-Key"
        )
        
        let (data, response) = try await URLSession.shared.data(for: request)
        
        guard let httpResponse = response as? HTTPURLResponse,
              (200...299).contains(httpResponse.statusCode) else {
            throw URLError(.badServerResponse)
        }
        
        let decodedResponse = try JSONDecoder().decode(
            ScrappaResponse.self,
            from: data
        )
        
        guard decodedResponse.success else {
            throw URLError(.badServerResponse)
        }
        
        return decodedResponse.data.stations.results
    }
    
    func findStations(along coordinates: [CLLocationCoordinate2D]) async {
        
        guard !coordinates.isEmpty else {
            errorMessage = "No route coordinates available"
            return
        }
        
        isLoading = true
        errorMessage = nil
        stations = []
        
        defer {
            isLoading = false
        }
        
        var totalDistance: CLLocationDistance = 0
        
        for index in 1..<coordinates.count {
            let previous = CLLocation(
                latitude: coordinates[index - 1].latitude,
                longitude: coordinates[index - 1].longitude
            )
            
            let current = CLLocation(
                latitude: coordinates[index].latitude,
                longitude: coordinates[index].longitude
            )
            
            totalDistance += current.distance(from: previous)
        }
        
        let fiveMiles: CLLocationDistance = 8046.72
        
        let sampleCount = min(
            20,
            max(2, Int(ceil(totalDistance / fiveMiles)) + 1)
        )
        
        let searchCoordinates = (0..<sampleCount).map { index in
            let coordinateIndex = index * (coordinates.count - 1) / (sampleCount - 1)
            
            return coordinates[coordinateIndex]
        }
        
        
        var foundStations: [GasStation] = []
        
        for coordinate in searchCoordinates {
            let request = MKLocalSearch.Request()
            request.naturalLanguageQuery = "Gas stations"
            request.region = MKCoordinateRegion(
                center: coordinate,
                latitudinalMeters: 3000,
                longitudinalMeters: 3000
            )
            
            do {
                let response = try await MKLocalSearch(request: request).start()
                
                for item in response.mapItems {
                    let station = GasStation(
                        name: item.name ?? "Gas Station",
                        coordinate: item.location.coordinate,
                        address: item.address?.shortAddress ?? "Address unavailable",
                        regularPrice: nil,
                        priceReportedAt: nil
                    )
                    
                    let alreadyFound = foundStations.contains {
                        CLLocation(
                            latitude: $0.coordinate.latitude,
                            longitude: $0.coordinate.longitude
                        ).distance(from: CLLocation(
                            latitude: station.coordinate.latitude,
                            longitude: station.coordinate.longitude
                        )) < 100
                    }
                    
                    if !alreadyFound {
                        foundStations.append(station)
                    }
                }
            } catch {
                print("Gas station search error:", error)
            }
        }
        
        do {
            let geocoder = CLGeocoder()
            var zipCodes = Set<String>()
            
            for coordinate in searchCoordinates {
                let location = CLLocation(
                    latitude: coordinate.latitude,
                    longitude: coordinate.longitude
                )
                
                do {
                    let placemarks = try await geocoder.reverseGeocodeLocation(location)
                    
                    if let zipCode = placemarks.first?.postalCode {
                        zipCodes.insert(zipCode)
                        print("Found ZIP code: \(zipCode)")
                    }
                } catch {
                    print("Zip lookup error", error)
                }
            }
            
            guard !zipCodes.isEmpty else {
                errorMessage = "Could not determine ZIP codes along this route"
                stations = foundStations
                return
            }
            
            var priceResults: [ScrappaStation] = []
            
            for zipCode in zipCodes.sorted() {
                do {
                    let results = try await fetchGasPrices(zipCode: zipCode)
                    priceResults.append(contentsOf: results)
                } catch {
                    print("Fuel price lookup failed", error)
                }
            }
            
            let dateFormatter = ISO8601DateFormatter()
            
            for index in foundStations.indices {
                let mapStation = foundStations[index]
                let mapAddress = normalizeAddress(mapStation.address)
                let matchingStation = priceResults.first { result in
                    let scrappaAddress = normalizeAddress(result.address.line1)
                    return zipCodes.contains(result.address.postalCode) && mapAddress == scrappaAddress
                }
                
                guard let matchingStation else {
                    print("No address match for: \(mapStation.name)")
                    print("MapKit address: \(mapStation.address)")
                    continue
                }
                
                print("Address Match: \(mapStation.name)")
                print("Scrappa station: \(matchingStation.name)")
                
                guard let regularPrice = matchingStation.prices?.first(where: {
                    $0.fuelProduct == "regular_gas"
                }),
                      let credit = regularPrice.credit else {
                    print("No regular price available")
                    continue
                }
                
                let dateFormatter = ISO8601DateFormatter()
                dateFormatter.formatOptions = [
                    .withInternetDateTime,
                    .withFractionalSeconds
                ]
                
                
                let postedDate = dateFormatter.date(from: credit.postedTime)
                
                guard let postedDate,
                      Date().timeIntervalSince(postedDate) <= 86400,
                      Date().timeIntervalSince(postedDate) >= 0 else {
                    print("Price is older than 24 hours")
                    continue
                }
                
                foundStations[index] = GasStation(
                    name: mapStation.name,
                    coordinate: mapStation.coordinate,
                    address: mapStation.address,
                    regularPrice: credit.price,
                    priceReportedAt: postedDate
                )
                print("MATCHED: \(mapStation.name) - $\(credit.price)")
            }
        } catch {
            errorMessage = "Gas stations found, but fuel prices could not be loaded: \(error.localizedDescription)"
            print("Scrappa API error:", error)
        }
        
        stations = foundStations.sorted {
            switch($0.regularPrice, $1.regularPrice) {
            case let (first?, second?):
                return first < second
            case (_?, nil):
                return true
            case (nil, _?):
                return false
            case (nil, nil):
                return $0.name < $1.name
            }
        }
        
        if stations.isEmpty && errorMessage == nil {
            errorMessage = "No gas stations found along this route"
        }
    }
}
