import Foundation

/// One menu item. Owned by worker C after kickoff.
/// Property names and ORDER are frozen: previews and tests use the memberwise initializer.
struct Dish: Codable, Equatable, Hashable, Identifiable, Sendable {
    /// Stable, unique identifier within a menu (e.g. "pancakes").
    let id: String
    /// Plain-language dish name shown to the diner.
    let name: String
    /// Name as written on the restaurant's own menu; nil when it is the same as `name`.
    let originalName: String?
    /// Short menu section, e.g. "Breakfast" or "Bakery".
    let category: String
    /// Short plain-language description of what the model actually shows.
    let description: String
    /// Price in the menu currency's minor units (e.g. pence for GBP). Never use Double for money.
    let priceMinorUnits: Int
    /// Exact bundled resource filename, e.g. "pancakes.usdz". Never guessed by the UI.
    let modelFile: String
    /// Asset-catalog image name for a render of this model; nil = show the text fallback.
    let thumbnailAsset: String?
    /// Largest horizontal footprint of the complete displayed model (plate included), in meters.
    let targetWidthMeters: Double
    /// True only when the footprint is a restaurant-provided measurement.
    let scaleIsVerified: Bool
    /// Asset orientation correction around +Y, in degrees.
    let yawDegrees: Double
    /// nil = unknown. Never treat nil as "none".
    let ingredients: [String]?
    /// nil = not provided by the restaurant. Never treat nil or [] as "allergen-free".
    let allergens: [String]?
    /// Stars out of 5 + review count. Optional; demo data is marked `source: "sample"`.
    var rating: DishRating? = nil
}

// MARK: - Presentation helpers (Foundation-only; checked on macOS)

extension Dish {
    /// Locale-aware currency string using Decimal arithmetic (no Double for money).
    ///
    /// Whole amounts drop the fraction ("£12"); others show the currency's minor digits ("£8.50").
    /// The number of minor digits comes from the currency itself (GBP 2, JPY 0, ...).
    func formattedPrice(currencyCode: String, locale: Locale = .current) -> String {
        let minorDigits = Self.minorUnitDigits(forCurrencyCode: currencyCode, locale: locale)
        let amount = Decimal(priceMinorUnits) / Self.powerOfTen(minorDigits)
        let isWhole = priceMinorUnits % Self.intPowerOfTen(minorDigits) == 0
        let style = Decimal.FormatStyle.Currency(code: currencyCode, locale: locale)
        return isWhole
            ? amount.formatted(style.precision(.fractionLength(0)))
            : amount.formatted(style.precision(.fractionLength(minorDigits)))
    }

    /// Honest size wording.
    /// Unverified: "Illustrative size · approx. 24 cm". Verified: "Actual serving size · 24 cm".
    /// An unusable width never produces a number (and never claims "Actual").
    var sizeLabel: String {
        guard let centimeters = Self.wholeCentimeters(targetWidthMeters) else {
            return "Illustrative size"
        }
        return scaleIsVerified
            ? "Actual serving size · \(centimeters) cm"
            : "Illustrative size · approx. \(centimeters) cm"
    }

    /// originalName only when it differs from name; otherwise nil.
    var displayOriginalName: String? {
        guard let original = originalName?.trimmingCharacters(in: .whitespacesAndNewlines),
              !original.isEmpty else {
            return nil
        }
        let shown = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return original.compare(shown, options: [.caseInsensitive]) == .orderedSame ? nil : original
    }

    // MARK: Private

    /// Rounded width in whole centimeters, or nil for nonfinite / non-positive / absurd values.
    private static func wholeCentimeters(_ meters: Double) -> Int? {
        guard meters.isFinite, meters > 0, meters <= 100 else { return nil }
        let centimeters = Int((meters * 100).rounded())
        return centimeters > 0 ? centimeters : nil
    }

    private static func minorUnitDigits(forCurrencyCode code: String, locale: Locale) -> Int {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.locale = locale
        formatter.currencyCode = code
        // Clamp to a sane range so a bogus code can never produce a huge exponent.
        return min(max(formatter.maximumFractionDigits, 0), 4)
    }

    private static func powerOfTen(_ exponent: Int) -> Decimal {
        var result = Decimal(1)
        for _ in 0..<exponent { result *= 10 }
        return result
    }

    private static func intPowerOfTen(_ exponent: Int) -> Int {
        var result = 1
        for _ in 0..<exponent { result *= 10 }
        return result
    }
}
