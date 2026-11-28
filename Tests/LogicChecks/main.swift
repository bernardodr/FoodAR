import Foundation

// Entry point for the macOS logic checks. Built and run by scripts/run-logic-checks.sh,
// which passes one -D CHECK_<GROUP> flag per group whose app source exists.
// Usage: FoodARLogicChecks <app-root containing FoodAR/> <scratch work dir>

// Line-buffer stdout so every result printed before a crash (trap in app code) survives.
setvbuf(stdout, nil, _IOLBF, 0)

let arguments = CommandLine.arguments
guard arguments.count >= 3 else {
    print("usage: \(arguments.first ?? "FoodARLogicChecks") <app-root> <work-dir>")
    exit(64)
}

let context = CheckContext(appRoot: URL(fileURLWithPath: arguments[1], isDirectory: true),
                           workDir: URL(fileURLWithPath: arguments[2], isDirectory: true))
try? FileManager.default.createDirectory(at: context.workDir, withIntermediateDirectories: true)

#if CHECK_SELECTION
runSelectionSequencerChecks()
#endif

#if CHECK_TRUESCALE
runTrueScaleChecks()
#endif

#if CHECK_DISH
runDishPresentationChecks()
#endif

#if CHECK_MENU
runMenuRepositoryChecks(context)
runManifestAssetChecks(context)
#endif

#if CHECK_SWIPE
runSwipeClassifierChecks()
#endif

exit(CheckLog.finish())
