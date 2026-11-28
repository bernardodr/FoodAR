import SwiftUI
import UIKit

/// Non-AR "Menu preview": the same dish card and navigation on a calm cream page, with a bundled
/// thumbnail when one exists and a clean text-only panel when it does not. Clearly labelled so it
/// never reads as live AR. The lead sets the colour scheme (light) for this screen.
struct MenuFallbackView: View {
    private let restaurantName: String
    private let notice: String
    private let card: DishCardModel
    private let onPrevious: () -> Void
    private let onNext: () -> Void
    private let onDetails: () -> Void
    private let onTryAR: (() -> Void)?
    private let onOpenSettings: (() -> Void)?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(
        restaurantName: String,
        notice: String,
        card: DishCardModel,
        onPrevious: @escaping () -> Void,
        onNext: @escaping () -> Void,
        onDetails: @escaping () -> Void,
        onTryAR: (() -> Void)?,
        onOpenSettings: (() -> Void)?
    ) {
        self.restaurantName = restaurantName
        self.notice = notice
        self.card = card
        self.onPrevious = onPrevious
        self.onNext = onNext
        self.onDetails = onDetails
        self.onTryAR = onTryAR
        self.onOpenSettings = onOpenSettings
    }

    var body: some View {
        ScrollView(.vertical) {
            VStack(alignment: .leading, spacing: FoodARTheme.Spacing.large) {
                header
                noticeView
                DishThumbnail(dish: card.dish)
                    .onHorizontalSwipe(onLeft: goNext, onRight: goPrevious)
                    .animation(FoodARTheme.transition(reduceMotion: reduceMotion), value: card.dish.id)
                DishCard(model: card, onPrevious: onPrevious, onNext: onNext, onDetails: onDetails)
                actions
            }
            .padding(.horizontal, FoodARTheme.Spacing.large)
            .padding(.top, FoodARTheme.Spacing.small)
            .padding(.bottom, FoodARTheme.Spacing.extraLarge)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollBounceBehavior(.basedOnSize)
        .background(FoodARTheme.cream.ignoresSafeArea())
        .environment(\.colorScheme, .light)
    }

    // MARK: Sections

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Menu preview")
                .foodARFont(.metadata)
                .textCase(.uppercase)
                .foregroundStyle(FoodARTheme.forest)
            Text(restaurantName)
                .foodARFont(.title)
                .foregroundStyle(FoodARTheme.charcoal)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
        }
        .accessibilityElement(children: .combine)
    }

    private var noticeView: some View {
        HStack(alignment: .firstTextBaseline, spacing: FoodARTheme.Spacing.small) {
            Image(systemName: "info.circle")
                .foregroundStyle(FoodARTheme.forest)
                .accessibilityHidden(true)
            Text(notice)
                .foregroundStyle(FoodARTheme.charcoal)
                .fixedSize(horizontal: false, vertical: true)
        }
        .foodARFont(.body)
        .padding(.horizontal, FoodARTheme.Spacing.medium)
        .padding(.vertical, FoodARTheme.Spacing.medium)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            RoundedRectangle(cornerRadius: FoodARTheme.Radius.inset, style: .continuous)
                .fill(FoodARTheme.oat.opacity(0.2))
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var actions: some View {
        if onTryAR != nil || onOpenSettings != nil {
            VStack(spacing: FoodARTheme.Spacing.medium) {
                if let onTryAR {
                    Button(action: onTryAR) {
                        Label("Try AR again", systemImage: "camera.viewfinder")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(PrimaryCapsuleButtonStyle())
                    .accessibilityLabel("Try AR again")
                }
                if let onOpenSettings {
                    Button(action: onOpenSettings) {
                        Label("Open Settings", systemImage: "gearshape")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(SecondaryCapsuleButtonStyle())
                    .accessibilityLabel("Open Settings")
                    .accessibilityHint("Opens FoodAR settings so you can allow camera access.")
                }
            }
            .padding(.top, FoodARTheme.Spacing.small)
        }
    }

    // MARK: Actions

    private func goPrevious() {
        if card.canGoPrevious { onPrevious() }
    }

    private func goNext() {
        if card.canGoNext { onNext() }
    }
}

/// Bundled thumbnail for a dish (asset catalog name `dish.thumbnailAsset`), or a clean text-only panel.
/// Never substitutes a stock photo for a missing image.
private struct DishThumbnail: View {
    let dish: Dish

    private var image: UIImage? {
        guard let name = dish.thumbnailAsset, !name.isEmpty else { return nil }
        return UIImage(named: name)
    }

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: FoodARTheme.Radius.card, style: .continuous)
                .fill(FoodARTheme.oat.opacity(0.16))

            Group {
                if let image {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                        .padding(FoodARTheme.Spacing.medium)
                        .accessibilityLabel(Text("Picture of \(dish.name)"))
                } else {
                    textOnlyPanel
                }
            }
            .id(dish.id)
            .transition(.opacity)
        }
        .aspectRatio(4.0 / 3.0, contentMode: .fit)
        .frame(maxWidth: .infinity)
        .frame(maxHeight: 300)
        .clipShape(RoundedRectangle(cornerRadius: FoodARTheme.Radius.card, style: .continuous))
    }

    private var textOnlyPanel: some View {
        VStack(spacing: FoodARTheme.Spacing.small) {
            Image(systemName: "fork.knife")
                .font(.system(size: 28, weight: .regular))
                .foregroundStyle(FoodARTheme.forest.opacity(0.8))
                .accessibilityHidden(true)
            Text(dish.name)
                .font(.system(.title2, design: .serif, weight: .semibold))
                .foregroundStyle(FoodARTheme.charcoal)
                .multilineTextAlignment(.center)
                .minimumScaleFactor(0.8)
            Text("No photo for this dish")
                .foodARFont(.caption)
                .foregroundStyle(FoodARTheme.secondary)
        }
        .padding(FoodARTheme.Spacing.extraLarge)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("No photo for this dish")
    }
}
