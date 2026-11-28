import Foundation

// Tiny hand-rolled check runner (no XCTest: Command Line Tools may not ship it).
// Output lines are parsed by scripts/run-logic-checks.sh:
//   "  PASS  <name>", "  FAIL  <name> -- <detail> [file:line]", "  SKIP  <name> -- <reason>",
//   "  NOTE  <text>" (informational, not counted), and a final "RESULT passed=N failed=N skipped=N".

enum CheckLog {
    static var passed = 0
    static var failed = 0
    static var skipped = 0

    /// Prints the machine-readable summary line and returns the process exit code.
    static func finish() -> Int32 {
        print("RESULT passed=\(passed) failed=\(failed) skipped=\(skipped)")
        return failed == 0 ? 0 : 1
    }
}

/// Paths handed to the checks by the runner script.
struct CheckContext {
    /// Directory that contains the app source folder `FoodAR/`.
    let appRoot: URL
    /// Scratch directory the checks may write to (outside `FoodAR/`).
    let workDir: URL

    var sourceRoot: URL { appRoot.appendingPathComponent("FoodAR", isDirectory: true) }
    var manifestURL: URL { sourceRoot.appendingPathComponent("Resources/Menu/demo-menu.json") }
    var modelsDir: URL { sourceRoot.appendingPathComponent("Resources/Models", isDirectory: true) }
    var assetCatalogDir: URL { sourceRoot.appendingPathComponent("Resources/Assets.xcassets", isDirectory: true) }
}

func group(_ name: String, owner: String, _ body: () -> Void) {
    print("")
    print("== \(name)  (owner: \(owner))")
    body()
}

@discardableResult
func check(_ condition: @autoclosure () -> Bool,
           _ name: String,
           _ detail: @autoclosure () -> String = "",
           file: StaticString = #fileID,
           line: UInt = #line) -> Bool {
    if condition() {
        CheckLog.passed += 1
        print("  PASS  \(name)")
        return true
    }
    CheckLog.failed += 1
    let extra = detail()
    let suffix = extra.isEmpty ? "" : " -- \(extra)"
    print("  FAIL  \(name)\(suffix) [\(file):\(line)]")
    return false
}

/// Runs `body`; PASS if it returns without throwing, FAIL (with the error) otherwise.
@discardableResult
func checkNoThrow<T>(_ name: String,
                     file: StaticString = #fileID,
                     line: UInt = #line,
                     _ body: () throws -> T) -> T? {
    do {
        let value = try body()
        check(true, name, file: file, line: line)
        return value
    } catch {
        check(false, name, "threw \(error)", file: file, line: line)
        return nil
    }
}

/// PASS only if `body` throws an error accepted by `matches`.
func checkThrows(_ name: String,
                 file: StaticString = #fileID,
                 line: UInt = #line,
                 matches: (Error) -> Bool = { _ in true },
                 _ body: () throws -> Void) {
    do {
        try body()
        check(false, name, "did not throw", file: file, line: line)
    } catch {
        check(matches(error), name, "threw unexpected error \(error)", file: file, line: line)
    }
}

func skip(_ name: String, _ reason: String) {
    CheckLog.skipped += 1
    print("  SKIP  \(name) -- \(reason)")
}

func note(_ text: String) {
    print("  NOTE  \(text)")
}

func approxEqual(_ a: Float, _ b: Float, tolerance: Float = 1e-5) -> Bool {
    a.isFinite && b.isFinite && abs(a - b) <= tolerance
}

func approxEqual(_ a: SIMD3<Float>, _ b: SIMD3<Float>, tolerance: Float = 1e-5) -> Bool {
    approxEqual(a.x, b.x, tolerance: tolerance)
        && approxEqual(a.y, b.y, tolerance: tolerance)
        && approxEqual(a.z, b.z, tolerance: tolerance)
}

func describe<T>(_ value: T?) -> String {
    value.map { "\($0)" } ?? "nil"
}
