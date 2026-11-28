import Foundation
import simd

/// Pure TrueScale normalization math (Foundation + simd only, so it can be checked on macOS).
///
/// RealityKit distances are meters. A dish model is scaled uniformly so its largest horizontal
/// footprint equals `Dish.targetWidthMeters`, then translated so it sits centred on the anchor
/// with the bottom of its geometry on the table plane (y = 0).
enum TrueScale {
    /// Uniform factor = target / max(extentX, extentZ).
    ///
    /// Returns nil when any input is nonfinite, zero or negative, or when the resulting factor
    /// is not a finite positive number (for example, overflow from a vanishingly small extent).
    static func uniformScaleFactor(extentX: Float, extentZ: Float, targetWidthMeters: Double) -> Float? {
        guard extentX.isFinite, extentZ.isFinite, targetWidthMeters.isFinite else { return nil }
        guard extentX > 0, extentZ > 0, targetWidthMeters > 0 else { return nil }
        let footprint = max(extentX, extentZ)
        let factor = Float(targetWidthMeters) / footprint
        guard factor.isFinite, factor > 0 else { return nil }
        return factor
    }

    /// Translation that moves bounds (min, max) so the horizontal centre is at x = 0, z = 0
    /// and the bottom is at y = 0.
    ///
    /// Returns `.zero` for invalid bounds (nonfinite, or min > max on any axis); callers should
    /// reject such bounds first with `isValidBounds(min:max:)`.
    static func groundingOffset(boundsMin: SIMD3<Float>, boundsMax: SIMD3<Float>) -> SIMD3<Float> {
        guard isValidBounds(min: boundsMin, max: boundsMax) else { return .zero }
        let centerX = boundsMin.x + (boundsMax.x - boundsMin.x) * 0.5
        let centerZ = boundsMin.z + (boundsMax.z - boundsMin.z) * 0.5
        return SIMD3<Float>(-centerX, -boundsMin.y, -centerZ)
    }

    /// True when every component is finite and min <= max on every axis.
    static func isValidBounds(min boundsMin: SIMD3<Float>, max boundsMax: SIMD3<Float>) -> Bool {
        for axis in 0..<3 {
            let lower = boundsMin[axis]
            let upper = boundsMax[axis]
            guard lower.isFinite, upper.isFinite, lower <= upper else { return false }
        }
        return true
    }
}
