import SwiftUI

/// View state for the floating dish card. Built by the lead's view model (memberwise init).
struct DishCardModel: Equatable {
    let dish: Dish            // the COMMITTED dish (what is on the table)
    let index: Int            // 0-based position of the committed dish
    let count: Int
    let priceText: String
    let sizeText: String
    let isLoading: Bool       // a newer selection is being prepared; keep showing `dish`
    let showsSwipeHint: Bool
    var canGoPrevious: Bool { index > 0 }
    var canGoNext: Bool { index < count - 1 }
}

/// Floating dish card (cream before iOS 26, Liquid Glass on iOS 26+): category + position, name + price, original name, description,
/// honest size wording, "Ingredients & details", and bounded ‹ › navigation with page dots.
///
/// Fills the width it is offered (the caller applies the ~14 pt side margins). Height is never fixed:
/// at standard text sizes it takes its natural height; at accessibility text sizes it scrolls
/// internally if the space it is offered is too small.
struct DishCard: View {
    private let model: DishCardModel
    private let onPrevious: () -> Void
    private let onNext: () -> Void
    private let onDetails: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.colorScheme) private var colorScheme
    @ScaledMetric(relativeTo: .body) private var accessibilityScrollMinHeight: CGFloat = 220

    init(
        model: DishCardModel,
        onPrevious: @escaping () -> Void,
        onNext: @escaping () -> Void,
        onDetails: @escaping () -> Void
    ) {
        self.model = model
        self.onPrevious = onPrevious
        self.onNext = onNext
        self.onDetails = onDetails
    }

    var body: some View {
        surface
            .contentShape(RoundedRectangle(cornerRadius: FoodARTheme.Radius.card, style: .continuous))
            .onHorizontalSwipe(onLeft: goNext, onRight: goPrevious)
            .animation(FoodARTheme.transition(reduceMotion: reduceMotion), value: model)
            .accessibilityElement(children: .contain)
    }

    // MARK: Surface

    private var cardShape: RoundedRectangle {
        RoundedRectangle(cornerRadius: FoodARTheme.Radius.card, style: .continuous)
    }

    @ViewBuilder
    private var surface: some View {
        if #available(iOS 26, *) {
            // Floating glass panel (like the Maps bottom sheet). Text uses adaptive system colours;
            // over the camera (dark appearance) a light dark tint keeps it legible on bright tables.
            sizedContent
                .frame(maxWidth: .infinity, alignment: .leading)
                .glassEffect(.regular.tint(colorScheme == .dark ? Color.black.opacity(0.22) : Color.clear),
                             in: cardShape)
        } else {
            sizedContent
                .frame(maxWidth: .infinity, alignment: .leading)
                .background {
                    cardShape
                        .fill(FoodARTheme.cream.opacity(0.97))
                        .overlay { cardShape.strokeBorder(Color.black.opacity(0.06), lineWidth: 0.5) }
                        .shadow(color: .black.opacity(0.18), radius: 18, x: 0, y: 6)
                }
                // The cream surface is light in both appearances; system controls must render for light.
                .environment(\.colorScheme, .light)
        }
    }

    // MARK: Layout

    @ViewBuilder
    private var sizedContent: some View {
        if dynamicTypeSize.isAccessibilitySize {
            ViewThatFits(in: .vertical) {
                content.fixedSize(horizontal: false, vertical: true)
                ScrollView(.vertical) { content }
                    .scrollBounceBehavior(.basedOnSize)
                    .frame(minHeight: accessibilityScrollMinHeight)
            }
        } else {
            // Natural height: never squeezed by surrounding spacers, never truncates name/price.
            content.fixedSize(horizontal: false, vertical: true)
        }
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 0) {
            dishSummary

            Text(model.dish.description)
                .foodARFont(.body)
                .foregroundStyle(FoodARTheme.cardSecondaryText)
                .lineLimit(dynamicTypeSize.isAccessibilitySize ? 6 : 3)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, FoodARTheme.Spacing.small)

            infoRow
                .padding(.top, 6)

            if model.count > 1 {
                navigationRow
                    .padding(.top, 2)
            }
        }
        .contentTransition(.opacity)
        .padding(.horizontal, FoodARTheme.Spacing.large)
        .padding(.top, FoodARTheme.Spacing.large)
        .padding(.bottom, model.count > 1 ? FoodARTheme.Spacing.small : FoodARTheme.Spacing.medium)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// Category, position, name, price and original name: one VoiceOver element (adjustable).
    private var dishSummary: some View {
        VStack(alignment: .leading, spacing: 0) {
            metadataRow
            titleRow
                .padding(.top, 6)
            if let rating = model.dish.rating {
                DishRatingRow(rating: rating)
                    .padding(.top, 4)
            }
            if let original = model.dish.displayOriginalName {
                Text(original)
                    .italic()
                    .foodARFont(.body)
                    .foregroundStyle(FoodARTheme.cardSecondaryText)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 2)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(summaryAccessibilityLabel)
        .accessibilityValue(summaryAccessibilityValue)
        .accessibilityAdjustableAction { direction in
            if direction == .increment {
                goNext()
            } else if direction == .decrement {
                goPrevious()
            }
        }
        .accessibilityAction(named: Text("Ingredients & details"), onDetails)
    }

    private var metadataRow: some View {
        HStack(alignment: .center, spacing: FoodARTheme.Spacing.small) {
            Text(model.dish.category)
                .foodARFont(.metadata)
                .textCase(.uppercase)
                .foregroundStyle(FoodARTheme.cardSecondaryText)
                .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: FoodARTheme.Spacing.small)

            if model.isLoading {
                ProgressView()
                    .controlSize(.small)
                    .tint(FoodARTheme.cardSecondaryText)
                    .transition(.opacity)
            }

            if model.count > 1 {
                Text(verbatim: positionText)
                    .foodARFont(.metadata)
                    .foregroundStyle(FoodARTheme.cardSecondaryText)
                    .fixedSize()
            }
        }
    }

    private var titleRow: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: FoodARTheme.Spacing.medium))
        return layout {
            Text(model.dish.name)
                .foodARFont(.title)
                .foregroundStyle(FoodARTheme.cardPrimaryText)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            Text(model.priceText)
                .foodARFont(.price)
                .foregroundStyle(FoodARTheme.accent)
                .fixedSize()
        }
    }

    /// Size wording + "Ingredients & details". Side by side when they fit, stacked otherwise.
    private var infoRow: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: FoodARTheme.Spacing.medium) {
                sizeIndicator
                Spacer(minLength: FoodARTheme.Spacing.small)
                detailsButton
            }
            VStack(alignment: .leading, spacing: 0) {
                sizeIndicator
                    .padding(.top, 4)
                detailsButton
            }
        }
    }

    private var sizeIndicator: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Image(systemName: "ruler")
                .imageScale(.small)
            Text(model.sizeText)
                .fixedSize(horizontal: false, vertical: true)
        }
        .foodARFont(.caption)
        .foregroundStyle(FoodARTheme.cardSecondaryText)
        // Already spoken as part of the dish summary element.
        .accessibilityHidden(true)
    }

    private var detailsButton: some View {
        Button(action: onDetails) {
            HStack(spacing: 6) {
                Image(systemName: "info.circle")
                    .imageScale(.medium)
                    .accessibilityHidden(true)
                Text("Ingredients & details")
                    .fixedSize(horizontal: false, vertical: true)
            }
            .foodARFont(.caption)
            .foregroundStyle(FoodARTheme.accent)
            .frame(minHeight: FoodARTheme.minTouchTarget)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Ingredients & details")
        .accessibilityHint("Shows ingredients, allergens and size information.")
    }

    private var navigationRow: some View {
        HStack(alignment: .center, spacing: FoodARTheme.Spacing.small) {
            Button(action: goPrevious) {
                Image(systemName: "chevron.left")
            }
            .buttonStyle(CardArrowButtonStyle())
            .disabled(!model.canGoPrevious)
            .accessibilityLabel("Previous dish")

            Spacer(minLength: 0)

            VStack(spacing: 6) {
                if model.count <= 10 {
                    PageDots(count: model.count, index: model.index)
                }
                if model.showsSwipeHint {
                    Text("Swipe to explore")
                        .foodARFont(.caption)
                        .foregroundStyle(FoodARTheme.cardSecondaryText)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .transition(.opacity)
                        // VoiceOver users adjust the dish summary or use the arrow buttons instead.
                        .accessibilityHidden(true)
                }
            }

            Spacer(minLength: 0)

            Button(action: goNext) {
                Image(systemName: "chevron.right")
            }
            .buttonStyle(CardArrowButtonStyle())
            .disabled(!model.canGoNext)
            .accessibilityLabel("Next dish")
        }
    }

    // MARK: Actions

    private func goPrevious() {
        guard model.canGoPrevious else { return }
        onPrevious()
    }

    private func goNext() {
        guard model.canGoNext else { return }
        onNext()
    }

    // MARK: Accessibility text

    private var positionText: String {
        "\(model.index + 1) of \(model.count)"
    }

    private var summaryAccessibilityLabel: String {
        var parts = [model.dish.name, model.priceText]
        if let original = model.dish.displayOriginalName {
            parts.append("menu name \(original)")
        }
        return parts.joined(separator: ", ")
    }

    private var summaryAccessibilityValue: String {
        var parts: [String] = []
        if model.count > 1 {
            parts.append(positionText)
        }
        if let rating = model.dish.rating {
            parts.append(rating.spokenDescription)
        }
        parts.append(MenuCopy.spoken(model.sizeText))
        parts.append(model.dish.category)
        if model.isLoading {
            parts.append("preparing next dish")
        }
        return parts.joined(separator: ", ")
    }
}
