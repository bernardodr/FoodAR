import Foundation

// Checks for FoodAR/Data/MenuRepository.swift (worker C): decode, validation, bundle lookup.

func runMenuRepositoryChecks(_ context: CheckContext) {
    group("MenuRepository", owner: "C (Data)") {
        checkRealManifest(context)
        checkOptionalsDecoding()
        checkDecodeFailures()
        checkValidationIssues()
        checkBundleLoading(context)
    }
}

private func isDecodingFailed(_ error: Error) -> Bool {
    if case MenuRepositoryError.decodingFailed = error { return true }
    return false
}

private func checkRealManifest(_ context: CheckContext) {
    let url = context.manifestURL
    guard FileManager.default.fileExists(atPath: url.path) else {
        skip("decode real FoodAR/Resources/Menu/demo-menu.json", "NOT YET PRESENT (\(url.path))")
        return
    }
    guard let data = checkNoThrow("real demo-menu.json is readable", { try Data(contentsOf: url) }),
          let menu = checkNoThrow("real demo-menu.json decodes via MenuRepository.decode(Data)", { try MenuRepository.decode(data) })
    else { return }

    let issues = MenuRepository.validationIssues(in: menu)
    check(issues.isEmpty, "real manifest: validationIssues is empty", issues.joined(separator: " | "))
    check(menu.id == "demo-restaurant", "real manifest: menu id is \"demo-restaurant\"", "got \"\(menu.id)\"")
    check(menu.dishes.count >= 2, "real manifest: at least 2 dishes (Gate 2 minimum; 3 preferred)", "got \(menu.dishes.count)")
    if menu.dishes.count == 2 { note("real manifest has 2 dishes; spec prefers 3") }

    let modelFiles = menu.dishes.map(\.modelFile)
    check(Set(modelFiles).count == modelFiles.count, "real manifest: every dish uses a distinct modelFile (no padding with one model)",
          "modelFiles: \(modelFiles)")

    let unverified = menu.dishes.filter { !$0.scaleIsVerified }.map(\.id)
    if !unverified.isEmpty { note("scaleIsVerified == false (illustrative size) for: \(unverified.joined(separator: ", "))") }

    // nil allergens / ingredients in the JSON must stay nil (never coerced to []).
    guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
          let rawDishes = root["dishes"] as? [[String: Any]],
          rawDishes.count == menu.dishes.count else {
        check(false, "real manifest: raw JSON dishes array readable for nil-preservation check")
        return
    }
    var coerced: [String] = []
    for (raw, dish) in zip(rawDishes, menu.dishes) {
        for (key, decoded) in [("allergens", dish.allergens), ("ingredients", dish.ingredients)] {
            let rawValue = raw[key]
            let rawIsNull = rawValue == nil || rawValue is NSNull
            if rawIsNull && decoded != nil { coerced.append("\(dish.id).\(key) null -> \(decoded!)") }
            if !rawIsNull && decoded == nil { coerced.append("\(dish.id).\(key) value -> nil") }
        }
    }
    check(coerced.isEmpty, "real manifest: null/absent allergens & ingredients decode as nil (never [])", coerced.joined(separator: "; "))
    let unknownAllergens = menu.dishes.filter { $0.allergens == nil }.map(\.id)
    if !unknownAllergens.isEmpty {
        note("allergens not provided (UI must say \"Ask restaurant staff\") for: \(unknownAllergens.joined(separator: ", "))")
    }
}

private func checkOptionalsDecoding() {
    guard let menu = checkNoThrow("fixture menu with null / absent / [] optionals decodes",
                                  { try MenuRepository.decode(Data(optionalsFixtureJSON.utf8)) }) else { return }
    let byID = Dictionary(uniqueKeysWithValues: menu.dishes.map { ($0.id, $0) })
    check(byID["explicit-null"].map { $0.allergens == nil && $0.ingredients == nil } ?? false,
          "\"allergens\": null decodes as nil, not []")
    check(byID["absent"].map { $0.allergens == nil && $0.ingredients == nil && $0.originalName == nil && $0.thumbnailAsset == nil } ?? false,
          "absent optional keys decode as nil")
    check(byID["empty-array"].map { $0.allergens == [] } ?? false,
          "\"allergens\": [] stays [] (distinct from unknown)")
    check(MenuRepository.validationIssues(in: menu).isEmpty, "fixture menu with nil optionals is valid",
          MenuRepository.validationIssues(in: menu).joined(separator: " | "))
}

private func checkDecodeFailures() {
    checkThrows("malformed JSON throws MenuRepositoryError.decodingFailed", matches: isDecodingFailed) {
        _ = try MenuRepository.decode(Data("{ not json".utf8))
    }
    checkThrows("JSON missing required \"dishes\" throws decodingFailed", matches: isDecodingFailed) {
        _ = try MenuRepository.decode(Data(#"{"id":"demo-restaurant","name":"X","currencyCode":"GBP"}"#.utf8))
    }
    checkThrows("price given as a string throws decodingFailed", matches: isDecodingFailed) {
        let json = optionalsFixtureJSON.replacingOccurrences(of: "\"priceMinorUnits\": 1250", with: "\"priceMinorUnits\": \"12.50\"")
        _ = try MenuRepository.decode(Data(json.utf8))
    }
}

private func checkValidationIssues() {
    let valid = makeMenu(dishes: validFixtureDishes())
    let baseline = MenuRepository.validationIssues(in: valid)
    check(baseline.isEmpty, "valid two-dish fixture has no validation issues", baseline.joined(separator: " | "))

    func reports(_ name: String, _ menu: RestaurantMenu) {
        let issues = MenuRepository.validationIssues(in: menu)
        check(!issues.isEmpty, "validationIssues reports \(name)")
    }

    reports("an empty menu", makeMenu(dishes: []))
    reports("duplicate dish IDs", makeMenu(dishes: [
        makeDish(id: "same", modelFile: "a.usdz"),
        makeDish(id: "same", modelFile: "b.usdz"),
    ]))
    reports("a zero targetWidthMeters", makeMenu(dishes: [makeDish(targetWidthMeters: 0)]))
    reports("a negative targetWidthMeters", makeMenu(dishes: [makeDish(targetWidthMeters: -0.3)]))
    reports("a NaN targetWidthMeters", makeMenu(dishes: [makeDish(targetWidthMeters: .nan)]))
    reports("an infinite targetWidthMeters", makeMenu(dishes: [makeDish(targetWidthMeters: .infinity)]))
    reports("an empty modelFile", makeMenu(dishes: [makeDish(modelFile: "")]))
    reports("a whitespace-only modelFile", makeMenu(dishes: [makeDish(modelFile: "   ")]))
    reports("an empty dish id", makeMenu(dishes: [makeDish(id: "")]))

    let mixed = MenuRepository.validationIssues(in: makeMenu(dishes: [
        makeDish(id: "dup", modelFile: "", targetWidthMeters: 0),
        makeDish(id: "dup", modelFile: "x.usdz", targetWidthMeters: -1),
    ]))
    check(mixed.count >= 3, "validationIssues lists every problem, not just the first", "got \(mixed.count): \(mixed)")
}

/// Builds flat directories shaped like the app bundle (resources flattened into the root).
private func makeFlatBundle(_ context: CheckContext, name: String, files: [String: Data]) -> Bundle? {
    let dir = context.workDir.appendingPathComponent(name, isDirectory: true)
    let fm = FileManager.default
    try? fm.removeItem(at: dir)
    do {
        try fm.createDirectory(at: dir, withIntermediateDirectories: true)
        for (file, data) in files { try data.write(to: dir.appendingPathComponent(file)) }
    } catch {
        check(false, "create scratch bundle \(name)", "\(error)")
        return nil
    }
    return Bundle(path: dir.path)
}

private func checkBundleLoading(_ context: CheckContext) {
    let validMenuJSON = Data(optionalsFixtureJSON.utf8)
    // Only one of the three model files is present: a missing model is not fatal.
    guard let bundle = makeFlatBundle(context, name: "FlatBundle-valid",
                                      files: ["demo-menu.json": validMenuJSON,
                                              "explicit-null.usdz": Data("PK\u{3}\u{4}".utf8)]) else { return }
    let repository = MenuRepository(bundle: bundle)
    guard let menu = checkNoThrow("loadDemoMenu() reads demo-menu.json from a flat bundle root", { try repository.loadDemoMenu() })
    else { return }
    check(menu.dishes.count == 3, "loadDemoMenu() succeeds although 2 of 3 model files are missing (not fatal)")

    if let present = menu.dishes.first(where: { $0.id == "explicit-null" }) {
        let url = repository.modelURL(for: present)
        check(url?.lastPathComponent == "explicit-null.usdz", "modelURL(for:) finds the exact bundled filename", "got \(describe(url))")
    }
    if let missing = menu.dishes.first(where: { $0.id == "absent" }) {
        let url = repository.modelURL(for: missing)
        check(url == nil, "modelURL(for:) is nil when the file is not bundled", "got \(describe(url))")
    }
    check(repository.modelURL(for: makeDish(modelFile: "")) == nil, "modelURL(for:) is nil for an empty modelFile")
    check(repository.modelURL(for: makeDish(modelFile: "../demo-menu.json")) == nil,
          "modelURL(for:) refuses path components (no traversal)")

    checkThrows("missing manifest throws MenuRepositoryError.manifestNotFound",
                matches: { if case MenuRepositoryError.manifestNotFound = $0 { return true }; return false }) {
        _ = try MenuRepository(bundle: bundle, manifestName: "no-such-menu").loadDemoMenu()
    }

    let duplicateJSON = optionalsFixtureJSON.replacingOccurrences(of: "\"id\": \"absent\"", with: "\"id\": \"explicit-null\"")
    if let invalidBundle = makeFlatBundle(context, name: "FlatBundle-invalid",
                                          files: ["demo-menu.json": Data(duplicateJSON.utf8)]) {
        checkThrows("loadDemoMenu() throws invalidMenu for duplicate IDs",
                    matches: { if case MenuRepositoryError.invalidMenu(let issues) = $0 { return !issues.isEmpty }; return false }) {
            _ = try MenuRepository(bundle: invalidBundle).loadDemoMenu()
        }
    }
    if let corruptBundle = makeFlatBundle(context, name: "FlatBundle-corrupt",
                                          files: ["demo-menu.json": Data("{ \"id\": ".utf8)]) {
        checkThrows("loadDemoMenu() throws decodingFailed for a corrupt manifest", matches: isDecodingFailed) {
            _ = try MenuRepository(bundle: corruptBundle).loadDemoMenu()
        }
    }
}
