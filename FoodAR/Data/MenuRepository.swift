import Foundation

/// Fatal menu-loading problems. A missing model *file* is deliberately not one of them.
enum MenuRepositoryError: Error, Equatable {
    /// The manifest (e.g. "demo-menu.json") is not in the bundle or cannot be read.
    case manifestNotFound(String)
    /// The manifest is not valid JSON for `RestaurantMenu`; the string says where/why.
    case decodingFailed(String)
    /// The manifest decoded but failed validation; one human-readable issue per element.
    case invalidMenu([String])
}

/// Loads the bundled local menu manifest (no network). Foundation-only.
struct MenuRepository {
    /// Plausible range for the largest horizontal footprint of a displayed dish, in meters.
    static let allowedTargetWidthMeters: ClosedRange<Double> = 0.02...1.0

    private let bundle: Bundle
    private let manifestName: String

    init(bundle: Bundle = .main, manifestName: String = "demo-menu") {
        self.bundle = bundle
        self.manifestName = manifestName
    }

    /// Decodes + validates. Throws only for fatal problems (missing manifest, bad JSON,
    /// empty menu, duplicate IDs, invalid widths). A missing model FILE is NOT fatal.
    func loadDemoMenu() throws -> RestaurantMenu {
        let fileName = manifestName + ".json"
        guard let url = resourceURL(named: fileName) else {
            throw MenuRepositoryError.manifestNotFound(fileName)
        }
        let data: Data
        do {
            data = try Data(contentsOf: url)
        } catch {
            throw MenuRepositoryError.manifestNotFound(fileName)
        }
        let menu = try Self.decode(data)
        let issues = Self.validationIssues(in: menu)
        guard issues.isEmpty else {
            throw MenuRepositoryError.invalidMenu(issues)
        }
        return menu
    }

    /// URL of the bundled model named exactly `dish.modelFile`; nil if it is not in the bundle.
    func modelURL(for dish: Dish) -> URL? {
        let name = dish.modelFile
        guard !name.isEmpty, !name.contains("/") else { return nil }
        return resourceURL(named: name)
    }

    /// Decodes JSON only (no validation; see `validationIssues(in:)`).
    /// Throws `MenuRepositoryError.decodingFailed` with a readable reason.
    static func decode(_ data: Data) throws -> RestaurantMenu {
        do {
            return try JSONDecoder().decode(RestaurantMenu.self, from: data)
        } catch let error as DecodingError {
            throw MenuRepositoryError.decodingFailed(describe(error))
        } catch {
            throw MenuRepositoryError.decodingFailed(error.localizedDescription)
        }
    }

    /// Pure validation, testable on macOS. Empty array = valid.
    static func validationIssues(in menu: RestaurantMenu) -> [String] {
        var issues: [String] = []

        if isBlank(menu.id) { issues.append("Menu id is empty.") }
        if isBlank(menu.name) { issues.append("Menu name is empty.") }
        if !isKnownCurrencyCode(menu.currencyCode) {
            issues.append("Menu currencyCode '\(menu.currencyCode)' is not an ISO 4217 code.")
        }
        if menu.dishes.isEmpty {
            issues.append("Menu has no dishes.")
        }

        var seenIDs = Set<String>()
        for (index, dish) in menu.dishes.enumerated() {
            let label = isBlank(dish.id) ? "Dish #\(index + 1)" : "Dish '\(dish.id)'"

            if isBlank(dish.id) {
                issues.append("\(label): id is empty.")
            } else if !seenIDs.insert(dish.id).inserted {
                issues.append("\(label): duplicate id.")
            }
            if isBlank(dish.name) { issues.append("\(label): name is empty.") }
            if isBlank(dish.category) { issues.append("\(label): category is empty.") }
            if isBlank(dish.description) { issues.append("\(label): description is empty.") }
            if let original = dish.originalName, isBlank(original) {
                issues.append("\(label): originalName is empty; use null instead.")
            }
            if dish.priceMinorUnits < 0 {
                issues.append("\(label): priceMinorUnits is negative.")
            }
            if isBlank(dish.modelFile) {
                issues.append("\(label): modelFile is empty.")
            } else if dish.modelFile.contains("/") {
                issues.append("\(label): modelFile '\(dish.modelFile)' must be a bare filename (resources are flattened).")
            } else if !dish.modelFile.lowercased().hasSuffix(".usdz") {
                issues.append("\(label): modelFile '\(dish.modelFile)' is not a .usdz file.")
            }
            if let thumbnail = dish.thumbnailAsset, isBlank(thumbnail) {
                issues.append("\(label): thumbnailAsset is empty; use null instead.")
            }
            let width = dish.targetWidthMeters
            if !width.isFinite || !allowedTargetWidthMeters.contains(width) {
                issues.append("\(label): targetWidthMeters \(width) is outside \(allowedTargetWidthMeters.lowerBound)...\(allowedTargetWidthMeters.upperBound) m.")
            }
            if !dish.yawDegrees.isFinite {
                issues.append("\(label): yawDegrees is not finite.")
            }
            if let ingredients = dish.ingredients, ingredients.contains(where: isBlank) {
                issues.append("\(label): ingredients contains an empty entry.")
            }
            if let allergens = dish.allergens, allergens.contains(where: isBlank) {
                issues.append("\(label): allergens contains an empty entry.")
            }
            if let rating = dish.rating, !rating.isValid {
                issues.append("\(label): rating must be 0–5 stars with a non-negative count and a source.")
            }
        }
        return issues
    }

    // MARK: - Private

    /// Resources are flattened into the bundle root by the synchronized folder; the
    /// subdirectory lookups only matter if the resources are ever added as folder references.
    private func resourceURL(named fileName: String) -> URL? {
        if let url = bundle.url(forResource: fileName, withExtension: nil) {
            return url
        }
        for subdirectory in ["Models", "Menu", "Resources/Models", "Resources/Menu"] {
            if let url = bundle.url(forResource: fileName, withExtension: nil, subdirectory: subdirectory) {
                return url
            }
        }
        return nil
    }

    private static func isBlank(_ value: String) -> Bool {
        value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private static func isKnownCurrencyCode(_ code: String) -> Bool {
        code.count == 3 && Locale.commonISOCurrencyCodes.contains(code)
    }

    private static func describe(_ error: DecodingError) -> String {
        func path(_ codingPath: [CodingKey]) -> String {
            let joined = codingPath
                .map { $0.intValue.map { "[\($0)]" } ?? $0.stringValue }
                .joined(separator: ".")
            return joined.isEmpty ? "<root>" : joined
        }
        switch error {
        case .keyNotFound(let key, let context):
            return "Missing key '\(key.stringValue)' at \(path(context.codingPath))."
        case .typeMismatch(_, let context):
            return "Wrong type at \(path(context.codingPath)): \(context.debugDescription)"
        case .valueNotFound(_, let context):
            return "Missing value at \(path(context.codingPath)): \(context.debugDescription)"
        case .dataCorrupted(let context):
            return "Corrupted data at \(path(context.codingPath)): \(context.debugDescription)"
        @unknown default:
            return error.localizedDescription
        }
    }
}
