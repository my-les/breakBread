import Foundation
import CoreLocation

actor PlacesService {
    static let shared = PlacesService()

    nonisolated private let backendBaseURL: String
    nonisolated private let googleAPIKey: String
    private let googleBaseURL = "https://places.googleapis.com/v1/places"

    init() {
        backendBaseURL = AppConfig.backendBaseURL?.trimmingCharacters(in: CharacterSet(charactersIn: "/")) ?? ""
        googleAPIKey = AppConfig.googlePlacesAPIKey ?? ""
    }

    nonisolated var isBackendConfigured: Bool {
        !backendBaseURL.isEmpty && backendBaseURL != "YOUR_BACKEND_API_BASE_URL"
    }

    nonisolated var isGoogleConfigured: Bool {
        !googleAPIKey.isEmpty && googleAPIKey != "YOUR_GOOGLE_PLACES_API_KEY"
    }

    nonisolated var isLiveSearchConfigured: Bool {
        isBackendConfigured || isGoogleConfigured
    }

    func searchRestaurants(query: String, location: CLLocationCoordinate2D? = nil) async throws -> [Restaurant] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            #if DEBUG
            return Array(sampleRestaurants.prefix(6))
            #else
            return []
            #endif
        }

        if isBackendConfigured {
            do {
                return try await searchViaBackend(query: trimmed, location: location)
            } catch {
                if isGoogleConfigured {
                    return try await searchViaGoogle(query: trimmed, location: location)
                }
                throw error
            }
        }

        if isGoogleConfigured {
            return try await searchViaGoogle(query: trimmed, location: location)
        }

        if !isLiveSearchConfigured {
            #if DEBUG
            return sampleRestaurants.filter {
                $0.name.localizedCaseInsensitiveContains(trimmed) ||
                $0.category.localizedCaseInsensitiveContains(trimmed)
            }
            #else
            throw PlacesServiceError.apiUnavailable
            #endif
        }

        throw PlacesServiceError.apiUnavailable
    }

    func autocomplete(query: String) async throws -> [Restaurant] {
        try await searchRestaurants(query: query)
    }

    func fetchMenu(placeId: String) async throws -> [MenuSection] {
        if isBackendConfigured {
            let backendMenu = try await fetchMenuViaBackend(placeId: placeId)
            if !backendMenu.isEmpty {
                return backendMenu
            }
        }

        if isGoogleConfigured {
            return try await fetchMenuViaGoogle(placeId: placeId)
        }

        return []
    }

    private func searchViaBackend(query: String, location: CLLocationCoordinate2D?) async throws -> [Restaurant] {
        guard let url = URL(string: "\(backendBaseURL)/v1/places/search") else {
            throw PlacesServiceError.apiUnavailable
        }

        var body: [String: Any] = [
            "query": query,
            "type": "restaurant",
            "limit": 10
        ]
        if let location {
            body["location"] = [
                "latitude": location.latitude,
                "longitude": location.longitude
            ]
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        request.timeoutInterval = 15

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse, 200..<300 ~= httpResponse.statusCode else {
            throw PlacesServiceError.apiUnavailable
        }

        return try parseRestaurants(from: data)
    }

    private func searchViaGoogle(query: String, location: CLLocationCoordinate2D?) async throws -> [Restaurant] {
        guard let url = URL(string: "\(googleBaseURL):searchText") else {
            throw PlacesServiceError.apiUnavailable
        }

        var body: [String: Any] = [
            "textQuery": "\(query) restaurant",
            "maxResultCount": 10,
            "includedType": "restaurant"
        ]

        if let location {
            body["locationBias"] = [
                "circle": [
                    "center": [
                        "latitude": location.latitude,
                        "longitude": location.longitude
                    ],
                    "radius": 5000
                ]
            ]
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(googleAPIKey, forHTTPHeaderField: "X-Goog-Api-Key")
        request.setValue(
            "places.id,places.name,places.displayName,places.formattedAddress,places.rating,places.priceLevel,places.photos,places.primaryType,places.location",
            forHTTPHeaderField: "X-Goog-FieldMask"
        )
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        request.timeoutInterval = 15

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse, 200..<300 ~= httpResponse.statusCode else {
            throw PlacesServiceError.apiUnavailable
        }

        return try parseRestaurants(from: data)
    }

    private func fetchMenuViaBackend(placeId: String) async throws -> [MenuSection] {
        guard let encodedPlaceID = placeId.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed),
              let url = URL(string: "\(backendBaseURL)/v1/places/\(encodedPlaceID)/menu")
        else {
            return []
        }

        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.timeoutInterval = 15

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse, 200..<300 ~= httpResponse.statusCode else {
            return []
        }

        return parseMenu(from: data)
    }

    private func fetchMenuViaGoogle(placeId: String) async throws -> [MenuSection] {
        guard let encodedPlaceID = placeId.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed),
              let url = URL(string: "\(googleBaseURL)/\(encodedPlaceID)")
        else {
            return []
        }

        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.timeoutInterval = 15
        request.setValue(googleAPIKey, forHTTPHeaderField: "X-Goog-Api-Key")
        request.setValue("name,displayName,businessMenus", forHTTPHeaderField: "X-Goog-FieldMask")

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse, 200..<300 ~= httpResponse.statusCode else {
            return []
        }

        return parseMenu(from: data)
    }

    private func parseMenu(from data: Data) -> [MenuSection] {
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return []
        }

        let directSections = json["sections"] as? [[String: Any]]
            ?? (json["menu"] as? [String: Any])?["sections"] as? [[String: Any]]

        if let directSections, !directSections.isEmpty {
            return parseSections(directSections)
        }

        guard let menus = json["businessMenus"] as? [[String: Any]] else { return [] }

        var sections: [MenuSection] = []

        for menu in menus {
            guard let menuSections = menu["sections"] as? [[String: Any]] else { continue }
            sections.append(contentsOf: parseSections(menuSections))
        }

        return sections
    }

    private func parseSections(_ sections: [[String: Any]]) -> [MenuSection] {
        sections.compactMap { section in
            let sectionName = (section["name"] as? [String: Any])?["text"] as? String
                ?? section["name"] as? String
                ?? "Menu"

            guard let items = section["items"] as? [[String: Any]] else { return nil }

            let menuItems: [MenuItem] = items.compactMap { item in
                let itemName = (item["name"] as? [String: Any])?["text"] as? String
                    ?? item["name"] as? String
                    ?? ""
                guard !itemName.isEmpty else { return nil }

                let description = (item["description"] as? [String: Any])?["text"] as? String
                    ?? item["description"] as? String

                var price = numericValue(item["price"])
                if price == 0, let priceObj = item["price"] as? [String: Any] {
                    if let units = numericValue(priceObj["units"]) as Double? {
                        price = units
                    }
                    if let nanos = priceObj["nanos"] as? Int {
                        price += Double(nanos) / 1_000_000_000
                    }
                }

                return MenuItem(name: itemName, description: description, price: price)
            }

            guard !menuItems.isEmpty else { return nil }
            return MenuSection(name: sectionName, items: menuItems)
        }
    }
}

enum PlacesServiceError: LocalizedError {
    case apiUnavailable

    var errorDescription: String? {
        switch self {
        case .apiUnavailable:
            return "Restaurant search API is unavailable right now."
        }
    }
}

// MARK: - Sample Data

extension PlacesService {
    private func parseRestaurants(from data: Data) throws -> [Restaurant] {
        guard
            let jsonObject = try JSONSerialization.jsonObject(with: data) as? [String: Any],
            let places = (jsonObject["restaurants"] as? [[String: Any]])
                ?? (jsonObject["results"] as? [[String: Any]])
                ?? (jsonObject["places"] as? [[String: Any]])
        else {
            return []
        }

        return places.compactMap { place in
            let displayName = resolvedRestaurantName(from: place)
            guard !displayName.isEmpty else { return nil }

            let formattedAddress = place["address"] as? String
                ?? place["formattedAddress"] as? String
                ?? ""
            let rawCategory = place["category"] as? String
                ?? place["primaryType"] as? String
                ?? "restaurant"
            let primaryType = formattedCategory(rawCategory)
            let rating = numericValue(place["rating"])
            let placeID = resolvedPlaceID(from: place)
            let photoReference = place["photoReference"] as? String
                ?? ((place["photos"] as? [[String: Any]])?.first)?["name"] as? String
            let location = place["location"] as? [String: Any]
            let latitude = numericValue(place["latitude"]) != 0
                ? numericValue(place["latitude"])
                : numericValue(location?["latitude"])
            let longitude = numericValue(place["longitude"]) != 0
                ? numericValue(place["longitude"])
                : numericValue(location?["longitude"])
            let priceLevelRaw = place["priceLevel"]

            return Restaurant(
                id: placeID,
                name: displayName,
                address: formattedAddress,
                category: primaryType,
                priceLevel: mapPriceLevel(priceLevelRaw),
                rating: rating,
                photoReference: photoReference,
                latitude: latitude,
                longitude: longitude
            )
        }
    }

    private func resolvedRestaurantName(from place: [String: Any]) -> String {
        let structuredDisplayName = (place["displayName"] as? [String: Any])?["text"] as? String
        if let structuredDisplayName {
            let trimmed = structuredDisplayName.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty { return trimmed }
        }

        if let title = place["title"] as? String {
            let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty { return trimmed }
        }

        if let name = place["name"] as? String {
            let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty, !trimmed.hasPrefix("places/") { return trimmed }
        }

        return ""
    }

    private func resolvedPlaceID(from place: [String: Any]) -> String {
        if let explicitID = place["id"] as? String, !explicitID.isEmpty {
            return explicitID
        }
        if let placeID = place["placeId"] as? String, !placeID.isEmpty {
            return placeID
        }
        if let resourceName = place["name"] as? String {
            if resourceName.hasPrefix("places/") {
                return String(resourceName.dropFirst("places/".count))
            }
            if !resourceName.isEmpty {
                return resourceName
            }
        }
        return UUID().uuidString
    }

    private func formattedCategory(_ raw: String) -> String {
        let spaced = raw.replacingOccurrences(of: "_", with: " ")
        let cleaned = spaced.replacingOccurrences(of: "restaurant", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return cleaned.isEmpty ? "restaurant" : cleaned
    }

    private func mapPriceLevel(_ value: Any?) -> Int {
        if let intValue = value as? Int { return intValue }
        if let dblValue = value as? Double { return Int(dblValue.rounded()) }
        if let text = value as? String, let intFromText = Int(text) {
            return intFromText
        }

        let textValue = (value as? String)?.uppercased()
        switch textValue {
        case "FREE", "PRICE_LEVEL_FREE": return 0
        case "$", "INEXPENSIVE", "PRICE_LEVEL_INEXPENSIVE": return 1
        case "$$", "MODERATE", "PRICE_LEVEL_MODERATE": return 2
        case "$$$", "EXPENSIVE", "PRICE_LEVEL_EXPENSIVE": return 3
        case "$$$$", "VERY_EXPENSIVE", "PRICE_LEVEL_VERY_EXPENSIVE": return 4
        default: return 0
        }
    }

    private func numericValue(_ raw: Any?) -> Double {
        if let value = raw as? Double { return value }
        if let value = raw as? Int { return Double(value) }
        if let value = raw as? String, let parsed = Double(value) { return parsed }
        return 0
    }
}

private extension PlacesService {
    var sampleRestaurants: [Restaurant] {
        [
            Restaurant(id: "1", name: "Nobu", address: "105 Hudson St, New York, NY", category: "Japanese", priceLevel: 4, rating: 4.5),
            Restaurant(id: "2", name: "Carbone", address: "181 Thompson St, New York, NY", category: "Italian", priceLevel: 4, rating: 4.7),
            Restaurant(id: "3", name: "Sweetgreen", address: "1164 Broadway, New York, NY", category: "Salads", priceLevel: 2, rating: 4.2),
            Restaurant(id: "4", name: "Joe's Pizza", address: "7 Carmine St, New York, NY", category: "Pizza", priceLevel: 1, rating: 4.6),
            Restaurant(id: "5", name: "Le Bernardin", address: "155 W 51st St, New York, NY", category: "French", priceLevel: 4, rating: 4.8),
            Restaurant(id: "6", name: "Shake Shack", address: "691 8th Ave, New York, NY", category: "Burgers", priceLevel: 2, rating: 4.3),
            Restaurant(id: "7", name: "Tatiana", address: "10 Lincoln Center Plz, New York, NY", category: "American", priceLevel: 3, rating: 4.6),
            Restaurant(id: "8", name: "Thai Diner", address: "186 Mott St, New York, NY", category: "Thai", priceLevel: 2, rating: 4.4),
            Restaurant(id: "9", name: "Russ & Daughters", address: "179 E Houston St, New York, NY", category: "Deli", priceLevel: 2, rating: 4.7),
            Restaurant(id: "10", name: "Los Tacos No. 1", address: "75 9th Ave, New York, NY", category: "Mexican", priceLevel: 1, rating: 4.5),
        ]
    }
}
