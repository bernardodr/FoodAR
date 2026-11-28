import Foundation

// Filesystem checks: the real manifest references files that exist under FoodAR/Resources/,
// and no two files under FoodAR/ share a name (the synchronized folder flattens resources).

func runManifestAssetChecks(_ context: CheckContext) {
    group("Manifest assets (filesystem)", owner: "C (Data/Assets)") {
        checkUniqueFilenames(context)
        guard FileManager.default.fileExists(atPath: context.manifestURL.path) else {
            skip("every manifest modelFile exists in FoodAR/Resources/Models/", "NOT YET PRESENT (demo-menu.json missing)")
            return
        }
        guard let data = try? Data(contentsOf: context.manifestURL),
              let menu = try? MenuRepository.decode(data) else {
            check(false, "manifest decodes for asset checks", "see MenuRepository group")
            return
        }
        checkModelFiles(menu, context)
        checkThumbnails(menu, context)
        checkUnreferencedModels(menu, context)
    }
}

private func regularFiles(under root: URL, skippingAssetCatalogs: Bool) -> [URL] {
    guard let enumerator = FileManager.default.enumerator(at: root,
                                                          includingPropertiesForKeys: [.isRegularFileKey, .isDirectoryKey],
                                                          options: []) else { return [] }
    var files: [URL] = []
    for case let url as URL in enumerator {
        let values = try? url.resourceValues(forKeys: [.isRegularFileKey, .isDirectoryKey])
        if skippingAssetCatalogs, values?.isDirectory == true, url.pathExtension == "xcassets" {
            enumerator.skipDescendants()  // compiled into Assets.car, not flattened
            continue
        }
        if values?.isRegularFile == true, url.lastPathComponent != ".DS_Store" { files.append(url) }
    }
    return files
}

private func relative(_ url: URL, to root: URL) -> String {
    let rootPath = root.standardizedFileURL.path
    let path = url.standardizedFileURL.path
    return path.hasPrefix(rootPath) ? String(path.dropFirst(rootPath.count + 1)) : path
}

private func checkUniqueFilenames(_ context: CheckContext) {
    let files = regularFiles(under: context.sourceRoot, skippingAssetCatalogs: true)
    var byName: [String: [String]] = [:]
    for file in files { byName[file.lastPathComponent, default: []].append(relative(file, to: context.sourceRoot)) }
    let duplicates = byName.filter { $0.value.count > 1 }.sorted { $0.key < $1.key }
    check(duplicates.isEmpty, "filenames are unique across FoodAR/ (excluding .xcassets internals; \(files.count) files)",
          duplicates.map { "\($0.key): \($0.value.joined(separator: ", "))" }.joined(separator: "; "))
}

private func checkModelFiles(_ menu: RestaurantMenu, _ context: CheckContext) {
    let fm = FileManager.default
    for dish in menu.dishes {
        let url = context.modelsDir.appendingPathComponent(dish.modelFile)
        guard fm.fileExists(atPath: url.path) else {
            check(false, "model file for '\(dish.id)' exists: Resources/Models/\(dish.modelFile)", "missing at \(url.path)")
            continue
        }
        check(true, "model file for '\(dish.id)' exists: Resources/Models/\(dish.modelFile)")

        // A USDZ is a ZIP archive. Reading the header also catches iCloud "dataless" placeholders.
        let size = (try? fm.attributesOfItem(atPath: url.path)[.size] as? NSNumber)?.intValue ?? 0
        let header: Data? = {
            guard let handle = try? FileHandle(forReadingFrom: url) else { return nil }
            defer { try? handle.close() }
            return try? handle.read(upToCount: 4)
        }()
        check(size > 0 && header == Data([0x50, 0x4B, 0x03, 0x04]),
              "model file for '\(dish.id)' is a non-empty USDZ (ZIP header PK\\3\\4)",
              "size \(size) bytes, header \(header.map { $0.map { String(format: "%02X", $0) }.joined() } ?? "unreadable")")
        note("\(dish.modelFile): \(ByteCountFormatter.string(fromByteCount: Int64(size), countStyle: .file))")
    }
}

private func checkThumbnails(_ menu: RestaurantMenu, _ context: CheckContext) {
    let imageSets = Set(
        (FileManager.default.enumerator(at: context.assetCatalogDir, includingPropertiesForKeys: nil)?
            .compactMap { $0 as? URL } ?? [])
            .filter { $0.pathExtension == "imageset" }
            .map { $0.deletingPathExtension().lastPathComponent }
    )
    for dish in menu.dishes {
        guard let thumbnail = dish.thumbnailAsset else {
            note("'\(dish.id)' has no thumbnailAsset (text fallback)")
            continue
        }
        check(imageSets.contains(thumbnail), "thumbnailAsset '\(thumbnail)' for '\(dish.id)' exists as an imageset in Assets.xcassets",
              "imagesets found: \(imageSets.sorted())")
    }
}

private func checkUnreferencedModels(_ menu: RestaurantMenu, _ context: CheckContext) {
    let referenced = Set(menu.dishes.map(\.modelFile))
    let bundled = regularFiles(under: context.sourceRoot, skippingAssetCatalogs: true)
        .filter { ["usdz", "usdc", "usda", "reality"].contains($0.pathExtension.lowercased()) }
    let unreferenced = bundled.filter { !referenced.contains($0.lastPathComponent) }
    if !unreferenced.isEmpty {
        note("bundled but unreferenced 3D files (app size): \(unreferenced.map { relative($0, to: context.sourceRoot) }.joined(separator: ", "))")
    }
}
