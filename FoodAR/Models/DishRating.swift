import Foundation

/// Diner rating for a dish (stars out of 5 + number of reviews).
///
/// `source` records where it came from. The bundled demo uses `"sample"` (invented for the demo; the
/// UI says so). A real deployment would fill it from the restaurant's own diner feedback. Note that
/// Google reviews rate the restaurant, not individual dishes.
struct DishRating: Codable, Equatable, Hashable, Sendable {
    /// Average stars, 0–5.
    let average: Double
    /// Number of reviews behind the average.
    let count: Int
    /// e.g. "sample" for demo data.
    let source: String

    var isSample: Bool { source.lowercased() == "sample" }
    var isValid: Bool { average.isFinite && (0...5).contains(average) && count >= 0 && !source.isEmpty }

    /// "4.7" (one decimal, locale-aware).
    func averageText(locale: Locale = .current) -> String {
        average.formatted(.number.precision(.fractionLength(1)).locale(locale))
    }

    /// "1,284" (locale-aware grouping).
    func countText(locale: Locale = .current) -> String {
        count.formatted(.number.locale(locale))
    }
}
