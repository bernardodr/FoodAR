import Foundation

/// A restaurant's local demo menu. Owned by worker C after kickoff.
/// Property names and ORDER are frozen: previews and tests use the memberwise initializer.
struct RestaurantMenu: Codable, Equatable, Identifiable, Sendable {
    /// Restaurant identifier; the bundled demo uses "demo-restaurant".
    let id: String
    /// Restaurant name shown quietly in the camera header.
    let name: String
    /// ISO 4217 code, e.g. "GBP".
    let currencyCode: String
    /// Dishes in browsing order (index 0 is shown and loaded first).
    let dishes: [Dish]
}
