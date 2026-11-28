#if DEBUG
import SwiftUI

/// Fictional preview-only data for SwiftUI previews of worker B's views.
/// Never use outside `#Preview` blocks: it is not the demo menu and must not appear as live AR.
enum PreviewFixtures {
    static let restaurantName = "Preview Bistro (fixture)"

    static let dishes: [Dish] = [
        Dish(
            id: "preview-pancakes",
            name: "Buttermilk Pancakes",
            originalName: nil,
            category: "Breakfast",
            description: "A stack of fluffy pancakes with maple syrup and a little salted butter.",
            priceMinorUnits: 950,
            modelFile: "preview-missing.usdz",
            thumbnailAsset: nil,
            targetWidthMeters: 0.24,
            scaleIsVerified: false,
            yawDegrees: 0,
            ingredients: ["Flour", "Buttermilk", "Egg", "Butter", "Maple syrup"],
            allergens: ["Gluten", "Milk", "Egg"]
        ),
        Dish(
            id: "preview-tagliatelle",
            name: "Burrata Tagliatelle with Slow-Roasted Cherry Tomatoes",
            originalName: "Tagliatelle alla burrata",
            category: "Mains",
            description: "Fresh egg pasta, cherry tomatoes roasted for hours, creamy burrata, basil and a little chilli. A long description to check the three-line limit on the card.",
            priceMinorUnits: 1400,
            modelFile: "preview-missing.usdz",
            thumbnailAsset: nil,
            targetWidthMeters: 0.26,
            scaleIsVerified: false,
            yawDegrees: 0,
            ingredients: nil,
            allergens: nil
        ),
        Dish(
            id: "preview-tiramisu",
            name: "Tiramisu",
            originalName: "Tiramisù",
            category: "Desserts",
            description: "Layers of coffee-soaked sponge and mascarpone cream.",
            priceMinorUnits: 650,
            modelFile: "preview-missing.usdz",
            thumbnailAsset: nil,
            targetWidthMeters: 0.16,
            scaleIsVerified: true,
            yawDegrees: 0,
            ingredients: ["Mascarpone", "Coffee", "Sponge fingers", "Cocoa"],
            allergens: []
        ),
    ]

    /// Preview-only formatting (the app uses `Dish.formattedPrice` / `Dish.sizeLabel` from the lead).
    static let priceTexts = ["£9.50", "£14", "£6.50"]
    static let sizeTexts = [
        "Illustrative size · approx. 24 cm",
        "Illustrative size · approx. 26 cm",
        "Actual serving size · 16 cm",
    ]

    static func card(
        _ index: Int,
        isLoading: Bool = false,
        showsSwipeHint: Bool = false
    ) -> DishCardModel {
        let clamped = min(max(index, 0), dishes.count - 1)
        return DishCardModel(
            dish: dishes[clamped],
            index: clamped,
            count: dishes.count,
            priceText: priceTexts[clamped],
            sizeText: sizeTexts[clamped],
            isLoading: isLoading,
            showsSwipeHint: showsSwipeHint
        )
    }
}

/// Interactive preview host: owns a local index so arrows and swipes can be tried in the canvas.
private struct PreviewCardHost: View {
    @State private var index = 0
    var showsHint = true

    var body: some View {
        DishCard(
            model: PreviewFixtures.card(index, showsSwipeHint: showsHint && index == 0),
            onPrevious: { index = max(index - 1, 0) },
            onNext: { index = min(index + 1, PreviewFixtures.dishes.count - 1) },
            onDetails: {}
        )
    }
}

/// Dark gradient standing in for the camera feed in previews only.
private struct PreviewCameraPlaceholder: View {
    var body: some View {
        LinearGradient(
            colors: [Color(foodARHex: 0x3A3A36), Color(foodARHex: 0x8A7F70), Color(foodARHex: 0x2B2A27)],
            startPoint: .top,
            endPoint: .bottom
        )
        .ignoresSafeArea()
        .overlay(alignment: .center) {
            Text("Camera placeholder (preview)")
                .font(.caption)
                .foregroundStyle(.white.opacity(0.35))
                .offset(y: -120)
        }
    }
}

/// Reference composition of the AR screen for previews (mirrors the lead's layout).
private struct PreviewARScreen: View {
    var isReady: Bool
    var isPlaced: Bool
    var card: DishCardModel
    var status: String?
    var error: String?

    var body: some View {
        ZStack {
            PreviewCameraPlaceholder()
            VStack(spacing: 12) {
                RestaurantHeader(name: PreviewFixtures.restaurantName, showsReposition: isPlaced, onReposition: {})
                    .padding(.horizontal, 16)
                    .padding(.top, 4)
                Spacer(minLength: 0)
                if !isPlaced {
                    PlacementReticle(isReady: isReady)
                }
                Spacer(minLength: 0)
                VStack(spacing: 10) {
                    if let error {
                        DishLoadErrorBanner(message: error, onRetry: {}, onSkip: {})
                    } else if let status {
                        StatusPill(text: status, showsProgress: !isReady && !isPlaced)
                    }
                    if !isPlaced {
                        PlaceDishButton(isEnabled: isReady, action: {})
                    }
                    DishCard(model: card, onPrevious: {}, onNext: {}, onDetails: {})
                    if !isPlaced {
                        BrowseWithoutARButton(action: {})
                    }
                }
                .padding(.horizontal, 14)
            }
            .padding(.bottom, 8)
        }
        .preferredColorScheme(.dark)
    }
}

// MARK: - Card states

#Preview("Card · normal (interactive)") {
    PreviewCardHost()
        .padding(14)
        .background(Color.black.opacity(0.85))
}

#Preview("Card · loading next") {
    DishCard(model: PreviewFixtures.card(0, isLoading: true), onPrevious: {}, onNext: {}, onDetails: {})
        .padding(14)
        .background(Color.black.opacity(0.85))
}

#Preview("Card · first / last") {
    VStack(spacing: 16) {
        DishCard(model: PreviewFixtures.card(0, showsSwipeHint: true), onPrevious: {}, onNext: {}, onDetails: {})
        DishCard(model: PreviewFixtures.card(2), onPrevious: {}, onNext: {}, onDetails: {})
    }
    .padding(14)
    .background(Color.black.opacity(0.85))
}

#Preview("Card · long name") {
    DishCard(model: PreviewFixtures.card(1), onPrevious: {}, onNext: {}, onDetails: {})
        .padding(14)
        .background(Color.black.opacity(0.85))
}

#Preview("Card · large Dynamic Type") {
    ScrollView {
        VStack(spacing: 16) {
            DishCard(model: PreviewFixtures.card(1), onPrevious: {}, onNext: {}, onDetails: {})
                .environment(\.dynamicTypeSize, .xxxLarge)
            DishCard(model: PreviewFixtures.card(1), onPrevious: {}, onNext: {}, onDetails: {})
                .environment(\.dynamicTypeSize, .accessibility3)
        }
        .padding(14)
    }
    .background(Color.black.opacity(0.85))
}

// MARK: - Overlays

#Preview("AR · scanning") {
    PreviewARScreen(isReady: false, isPlaced: false, card: PreviewFixtures.card(0, showsSwipeHint: true),
                    status: "Finding your table…", error: nil)
}

#Preview("AR · ready") {
    PreviewARScreen(isReady: true, isPlaced: false, card: PreviewFixtures.card(0, showsSwipeHint: true),
                    status: "Tap to place", error: nil)
}

#Preview("AR · placed, loading") {
    PreviewARScreen(isReady: true, isPlaced: true, card: PreviewFixtures.card(1, isLoading: true),
                    status: "Preparing dish…", error: nil)
}

#Preview("AR · load error") {
    PreviewARScreen(isReady: true, isPlaced: true, card: PreviewFixtures.card(1),
                    status: nil, error: "Couldn't load the 3D model for Tiramisu.")
}

// MARK: - Fallback and details

#Preview("Menu preview · camera off") {
    MenuFallbackView(
        restaurantName: PreviewFixtures.restaurantName,
        notice: "Camera access is off. Turn it on in Settings to see dishes on your table.",
        card: PreviewFixtures.card(1),
        onPrevious: {}, onNext: {}, onDetails: {},
        onTryAR: nil,
        onOpenSettings: {}
    )
    .preferredColorScheme(.light)
}

#Preview("Menu preview · AR unavailable") {
    MenuFallbackView(
        restaurantName: PreviewFixtures.restaurantName,
        notice: "AR isn't available on this device.",
        card: PreviewFixtures.card(0, showsSwipeHint: true),
        onPrevious: {}, onNext: {}, onDetails: {},
        onTryAR: {},
        onOpenSettings: nil
    )
    .preferredColorScheme(.light)
}

#Preview("Details · allergens listed") {
    Color.black.opacity(0.85)
        .ignoresSafeArea()
        .sheet(isPresented: .constant(true)) {
            DishDetailsSheet(dish: PreviewFixtures.dishes[0],
                             priceText: PreviewFixtures.priceTexts[0],
                             sizeText: PreviewFixtures.sizeTexts[0])
                .presentationDetents([.medium, .large])
        }
}

#Preview("Details · nothing provided") {
    DishDetailsSheet(dish: PreviewFixtures.dishes[1],
                     priceText: PreviewFixtures.priceTexts[1],
                     sizeText: PreviewFixtures.sizeTexts[1])
}
#endif
