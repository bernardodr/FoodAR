import Foundation

// Checks for FoodAR/Features/AR/TrueScale.swift (worker A). Frozen contract:
//   static func uniformScaleFactor(extentX: Float, extentZ: Float, targetWidthMeters: Double) -> Float?
//   static func groundingOffset(boundsMin: SIMD3<Float>, boundsMax: SIMD3<Float>) -> SIMD3<Float>

func runTrueScaleChecks() {
    group("TrueScale", owner: "A (AR)") {
        checkScaleFactor()
        checkInvalidScaleInputs()
        checkGroundingOffset()
    }
}

private func factor(_ x: Float, _ z: Float, _ target: Double) -> Float? {
    TrueScale.uniformScaleFactor(extentX: x, extentZ: z, targetWidthMeters: target)
}

private func checkScaleFactor() {
    let base = factor(0.5, 0.3, 0.25)
    check(base.map { approxEqual($0, 0.5) } ?? false,
          "factor = target / max(x,z): extents 0.5 x 0.3 m, target 0.25 m -> 0.5", "got \(describe(base))")

    let zLarger = factor(0.3, 0.5, 0.25)
    check(zLarger.map { approxEqual($0, 0.5) } ?? false,
          "uses the larger horizontal extent when Z > X (0.3 x 0.5 -> 0.5)", "got \(describe(zLarger))")

    // Height is not a parameter, so a tall asset is normalised on its footprint only.
    let upscale = factor(0.1, 0.08, 0.3)
    check(upscale.map { approxEqual($0, 3.0) } ?? false,
          "small asset upscales on horizontal footprint (0.1 m -> 0.3 m gives 3)", "got \(describe(upscale))")

    let identity = factor(0.3, 0.3, 0.3)
    check(identity.map { approxEqual($0, 1.0) } ?? false, "asset already at target size -> 1", "got \(describe(identity))")

    let centimetreAuthored = factor(30, 24, 0.3)
    check(centimetreAuthored.map { approxEqual($0, 0.01) } ?? false,
          "asset authored in centimetres (30 units) scales to 0.01", "got \(describe(centimetreAuthored))")
}

private func checkInvalidScaleInputs() {
    let cases: [(String, Float, Float, Double)] = [
        ("both extents zero", 0, 0, 0.25),
        ("both extents negative", -0.5, -0.3, 0.25),
        ("negative X extent", -0.5, 0.3, 0.25),
        ("negative Z extent", 0.3, -0.5, 0.25),
        ("NaN X extent", .nan, 0.3, 0.25),
        ("NaN Z extent", 0.3, .nan, 0.25),
        ("infinite X extent", .infinity, 0.3, 0.25),
        ("infinite Z extent", 0.3, .infinity, 0.25),
        ("zero target", 0.5, 0.3, 0),
        ("negative target", 0.5, 0.3, -0.25),
        ("NaN target", 0.5, 0.3, .nan),
        ("infinite target", 0.5, 0.3, .infinity),
    ]
    for (label, x, z, target) in cases {
        let result = factor(x, z, target)
        check(result == nil, "nil for \(label)", "got \(describe(result))")
    }

    let tiny = factor(.leastNonzeroMagnitude, .leastNonzeroMagnitude, 0.25)
    check(tiny == nil || (tiny!.isFinite && tiny! > 0),
          "degenerate tiny extent never yields an infinite factor", "got \(describe(tiny))")
}

private func checkGroundingOffset() {
    // Asymmetric bounds: centre x = 0.1, centre z = -0.1, bottom y = 0.02.
    let minB = SIMD3<Float>(-0.1, 0.02, -0.3)
    let maxB = SIMD3<Float>(0.3, 0.12, 0.1)
    let offset = TrueScale.groundingOffset(boundsMin: minB, boundsMax: maxB)
    check(approxEqual(offset, SIMD3<Float>(-0.1, -0.02, 0.1)),
          "groundingOffset for asymmetric bounds = (-0.1, -0.02, 0.1)", "got \(offset)")
    let newMin = minB + offset
    let newMax = maxB + offset
    check(approxEqual((newMin.x + newMax.x) / 2, 0), "after offset: horizontal centre x = 0", "x centre \((newMin.x + newMax.x) / 2)")
    check(approxEqual((newMin.z + newMax.z) / 2, 0), "after offset: horizontal centre z = 0", "z centre \((newMin.z + newMax.z) / 2)")
    check(approxEqual(newMin.y, 0), "after offset: bottom of bounds at y = 0", "min y \(newMin.y)")
    check(approxEqual(newMax.y - newMin.y, 0.1), "offset is a pure translation (height preserved)")

    // Pivot above the geometry's bottom (model sinks into the table without correction).
    let sunk = TrueScale.groundingOffset(boundsMin: SIMD3<Float>(-0.15, -0.05, -0.15),
                                         boundsMax: SIMD3<Float>(0.15, 0.03, 0.15))
    check(approxEqual(sunk, SIMD3<Float>(0, 0.05, 0)), "centred model below y=0 is lifted to rest on the table", "got \(sunk)")

    let grounded = TrueScale.groundingOffset(boundsMin: SIMD3<Float>(-0.2, 0, -0.1),
                                             boundsMax: SIMD3<Float>(0.2, 0.05, 0.1))
    check(approxEqual(grounded, .zero), "already centred and grounded -> zero offset", "got \(grounded)")
}
