import Foundation

/// Maps an App Clip / universal-link invocation URL to a bundled restaurant (lead-owned).
///
/// The demo bundles a single restaurant and never fetches anything, so a missing, unknown or
/// malformed URL simply opens the bundled menu. Only the reserved example route is recognised:
/// `https://example.com/foodar/r/demo-restaurant` (example.com is reserved, not a live service).
enum InvocationRouter {
    static let demoRestaurantID = "demo-restaurant"

    /// The shareable App Clip link for a restaurant (same URL the table QR code encodes).
    static func invocationURL(for restaurantID: String) -> URL? {
        var components = URLComponents()
        components.scheme = "https"
        components.host = "example.com"
        components.path = "/foodar/r/\(restaurantID)"
        return components.url
    }

    static func restaurantID(for url: URL?) -> String {
        guard let url, url.scheme == "https",
              let components = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
            return demoRestaurantID
        }
        let parts = components.path.split(separator: "/").map(String.init)
        guard parts.count == 3, parts[0] == "foodar", parts[1] == "r", parts[2] == demoRestaurantID else {
            return demoRestaurantID
        }
        return parts[2]
    }
}
