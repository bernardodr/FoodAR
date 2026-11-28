import Foundation

// Checks for the Dish presentation extension (worker C): formattedPrice, sizeLabel, displayOriginalName.

func runDishPresentationChecks() {
    group("Dish presentation", owner: "C (Data)") {
        checkFormattedPrice()
        checkSizeLabel()
        checkDisplayOriginalName()
    }
}

private func checkFormattedPrice() {
    let gb = Locale(identifier: "en_GB")
    let p1250 = makeDish(priceMinorUnits: 1250).formattedPrice(currencyCode: "GBP", locale: gb)
    check(p1250.contains("12.50") && p1250.contains("£"), "1250 GBP minor units, en_GB -> contains \"£\" and \"12.50\"", "got \"\(p1250)\"")

    let p5 = makeDish(priceMinorUnits: 5).formattedPrice(currencyCode: "GBP", locale: gb)
    check(p5.contains("0.05"), "5 GBP minor units -> 0.05 (exact minor-unit arithmetic)", "got \"\(p5)\"")

    let p1999 = makeDish(priceMinorUnits: 1999).formattedPrice(currencyCode: "GBP", locale: gb)
    check(p1999.contains("19.99"), "1999 GBP minor units -> 19.99", "got \"\(p1999)\"")

    let p1200 = makeDish(priceMinorUnits: 1200).formattedPrice(currencyCode: "GBP", locale: gb)
    check(p1200.contains("£") && p1200.contains("12") && !p1200.contains("1200") && !p1200.contains("120."),
          "1200 GBP minor units -> £12 (or £12.00), not 1200", "got \"\(p1200)\"")

    let big = makeDish(priceMinorUnits: 123_456_789).formattedPrice(currencyCode: "GBP", locale: gb)
    check(big.contains("1,234,567.89"), "large amount keeps every minor digit (1,234,567.89)", "got \"\(big)\"")

    let de = makeDish(priceMinorUnits: 1250).formattedPrice(currencyCode: "EUR", locale: Locale(identifier: "de_DE"))
    check(de.contains("12,50") && de.contains("€"), "locale-aware: 1250 EUR in de_DE -> \"12,50 €\"", "got \"\(de)\"")

    let yen = makeDish(priceMinorUnits: 1200).formattedPrice(currencyCode: "JPY", locale: Locale(identifier: "en_GB"))
    check(yen.contains("1,200") && !yen.contains("12.00"), "zero-decimal currency: 1200 JPY -> 1,200 (not 12.00)", "got \"\(yen)\"")
}

private func checkSizeLabel() {
    let illustrative = makeDish(targetWidthMeters: 0.30, scaleIsVerified: false).sizeLabel
    check(illustrative.contains("Illustrative"), "unverified scale -> label says \"Illustrative\"", "got \"\(illustrative)\"")
    check(!illustrative.lowercased().contains("actual"), "unverified scale -> label never says \"Actual\"", "got \"\(illustrative)\"")
    check(illustrative.contains("30 cm"), "unverified 0.30 m -> mentions 30 cm", "got \"\(illustrative)\"")

    let actual = makeDish(targetWidthMeters: 0.30, scaleIsVerified: true).sizeLabel
    check(actual.contains("Actual") && actual.contains("30 cm"), "verified 0.30 m -> \"Actual serving size · 30 cm\"", "got \"\(actual)\"")

    var leaks: [String] = []
    for width in [0.0, -0.3, Double.nan, Double.infinity, 0.004, 2.5] {
        let label = makeDish(targetWidthMeters: width, scaleIsVerified: false).sizeLabel
        if label.lowercased().contains("actual") { leaks.append("\(width): \"\(label)\"") }
    }
    check(leaks.isEmpty, "unverified scale never says \"Actual\" for any width (incl. invalid)", leaks.joined(separator: "; "))

    var bogus: [String] = []
    for width in [Double.nan, Double.infinity, -0.3] {
        for verified in [false, true] {
            let label = makeDish(targetWidthMeters: width, scaleIsVerified: verified).sizeLabel.lowercased()
            if label.contains("nan") || label.contains("inf") || label.contains("-30") {
                bogus.append("\(width)/\(verified): \"\(label)\"")
            }
        }
    }
    check(bogus.isEmpty, "invalid width never prints a bogus measurement (nan/inf/negative)", bogus.joined(separator: "; "))
}

private func checkDisplayOriginalName() {
    check(makeDish(name: "Tiramisu", originalName: nil).displayOriginalName == nil, "displayOriginalName: nil originalName -> nil")
    check(makeDish(name: "Tiramisu", originalName: "Tiramisu").displayOriginalName == nil, "displayOriginalName: same as name -> nil")
    let different = makeDish(name: "Tiramisu", originalName: "Tiramisù").displayOriginalName
    check(different == "Tiramisù", "displayOriginalName: differs from name -> original shown", "got \(describe(different))")
    let reordered = makeDish(name: "Margherita Pizza", originalName: "Pizza Margherita").displayOriginalName
    check(reordered == "Pizza Margherita", "displayOriginalName: reordered words count as different", "got \(describe(reordered))")
}
