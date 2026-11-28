import SwiftUI

/// Shared by the full app and the App Clip (target `FoodARClip` compiles the same sources).
@main
struct FoodARApp: App {
    var body: some Scene {
        WindowGroup {
            FoodARExperienceView()
                .onContinueUserActivity(NSUserActivityTypeBrowsingWeb) { activity in
                    // App Clip / universal-link invocation (QR code, NFC, Safari banner).
                    // One bundled restaurant: every URL opens it; nothing is fetched.
                    _ = InvocationRouter.restaurantID(for: activity.webpageURL)
                }
        }
    }
}
