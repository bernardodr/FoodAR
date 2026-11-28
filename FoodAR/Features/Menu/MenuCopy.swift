import Foundation

/// User-facing copy that must stay exact (allergen honesty, missing data). Owned by worker B.
/// Foundation-only so QA can assert the wording on macOS.
enum MenuCopy {
    /// Shown when the restaurant has not provided allergens (nil or empty list).
    static let allergensNotProvided = "Allergen information not provided. Ask restaurant staff."
    /// Shown under a restaurant-provided allergen list. Never implies the list is complete or verified.
    static let allergensConfirmWithStaff = "Listed by the restaurant. Always confirm allergens with staff before ordering."
    /// Shown when the restaurant has not provided ingredients (nil or empty list).
    static let ingredientsNotProvided = "Ingredients not provided."
    /// Explains an unverified (illustrative) serving size.
    static let illustrativeSizeNote = "Shown at an illustrative size, not a measured restaurant portion."
    /// Shown under demo ratings so they are never mistaken for real reviews.
    static let sampleRatingsNote = "Sample ratings for this demo, not real diner reviews."
    /// Explains a verified serving size.
    static let verifiedSizeNote = "Size provided by the restaurant."

    /// Allergen lines to show, or nil when the restaurant has not provided any.
    /// An empty list is treated as "not provided", never as "allergen-free".
    static func providedItems(_ items: [String]?) -> [String]? {
        let cleaned = (items ?? [])
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        return cleaned.isEmpty ? nil : cleaned
    }

    /// Display copy adjusted for VoiceOver (the "·" separator becomes a comma pause).
    static func spoken(_ text: String) -> String {
        text.replacingOccurrences(of: " · ", with: ", ")
            .replacingOccurrences(of: "·", with: ",")
    }
}
