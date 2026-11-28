import SwiftUI

/// "Ingredients & details" sheet. The lead presents it with `.presentationDetents([.medium, .large])`.
///
/// Honesty rules: missing ingredients say "Ingredients not provided."; missing (nil or empty) allergens say
/// exactly "Allergen information not provided. Ask restaurant staff."; a provided allergen list still
/// carries a note to confirm with staff. Nothing here implies a dish is allergen-free.
struct DishDetailsSheet: View {
    private let dish: Dish
    private let priceText: String
    private let sizeText: String

    @Environment(\.dismiss) private var dismiss

    init(dish: Dish, priceText: String, sizeText: String) {
        self.dish = dish
        self.priceText = priceText
        self.sizeText = sizeText
    }

    var body: some View {
        ScrollView(.vertical) {
            VStack(alignment: .leading, spacing: FoodARTheme.Spacing.extraLarge) {
                header

                Text(dish.description)
                    .foodARFont(.body)
                    .foregroundStyle(FoodARTheme.charcoal)
                    .fixedSize(horizontal: false, vertical: true)

                if let rating = dish.rating {
                    ratingSection(rating)
                }
                ingredientsSection
                allergensSection
                sizeSection
            }
            .padding(.horizontal, FoodARTheme.Spacing.extraLarge)
            .padding(.top, FoodARTheme.Spacing.extraLarge)
            .padding(.bottom, FoodARTheme.Spacing.extraLarge)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollBounceBehavior(.basedOnSize)
        .background(FoodARTheme.cream.ignoresSafeArea())
        .presentationBackground(FoodARTheme.cream)
        .environment(\.colorScheme, .light)
    }

    // MARK: Header

    private var header: some View {
        HStack(alignment: .top, spacing: FoodARTheme.Spacing.medium) {
            VStack(alignment: .leading, spacing: 4) {
                Text(dish.category)
                    .foodARFont(.metadata)
                    .textCase(.uppercase)
                    .foregroundStyle(FoodARTheme.secondary)
                Text(dish.name)
                    .foodARFont(.title)
                    .foregroundStyle(FoodARTheme.charcoal)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                if let original = dish.displayOriginalName {
                    Text(original)
                        .italic()
                        .foodARFont(.body)
                        .foregroundStyle(FoodARTheme.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityLabel("Menu name: \(original)")
                }
                Text(priceText)
                    .foodARFont(.price)
                    .foregroundStyle(FoodARTheme.forest)
                    .padding(.top, 4)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(FoodARTheme.secondary)
                    .frame(width: 32, height: 32)
                    .background(Circle().fill(FoodARTheme.secondary.opacity(0.1)))
                    .frame(width: FoodARTheme.minTouchTarget, height: FoodARTheme.minTouchTarget)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Close")
        }
    }

    // MARK: Sections

    private var ingredientsSection: some View {
        DetailSection(title: "Ingredients") {
            if let ingredients = MenuCopy.providedItems(dish.ingredients) {
                BulletList(items: ingredients)
            } else {
                Text(MenuCopy.ingredientsNotProvided)
                    .foodARFont(.body)
                    .foregroundStyle(FoodARTheme.secondary)
            }
        }
    }

    private var allergensSection: some View {
        DetailSection(title: "Allergens") {
            if let allergens = MenuCopy.providedItems(dish.allergens) {
                BulletList(items: allergens)
                Text(MenuCopy.allergensConfirmWithStaff)
                    .foodARFont(.caption)
                    .foregroundStyle(FoodARTheme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Text(MenuCopy.allergensNotProvided)
                    .foodARFont(.body)
                    .foregroundStyle(FoodARTheme.charcoal)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func ratingSection(_ rating: DishRating) -> some View {
        DetailSection(title: "Ratings") {
            HStack(alignment: .firstTextBaseline, spacing: FoodARTheme.Spacing.small) {
                RatingStars(value: rating.average)
                    .font(.body.weight(.semibold))
                Text("\(rating.averageText()) out of 5 · \(rating.countText()) reviews")
                    .foodARFont(.body)
                    .foregroundStyle(FoodARTheme.charcoal)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(rating.spokenDescription.prefix(1).uppercased() + rating.spokenDescription.dropFirst())
            if rating.isSample {
                Text(MenuCopy.sampleRatingsNote)
                    .foodARFont(.caption)
                    .foregroundStyle(FoodARTheme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var sizeSection: some View {
        DetailSection(title: "Serving size") {
            HStack(alignment: .firstTextBaseline, spacing: FoodARTheme.Spacing.small) {
                Image(systemName: "ruler")
                    .foregroundStyle(FoodARTheme.forest)
                    .accessibilityHidden(true)
                Text(sizeText)
                    .foregroundStyle(FoodARTheme.charcoal)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityLabel(MenuCopy.spoken(sizeText))
            }
            .foodARFont(.body)
            Text(dish.scaleIsVerified ? MenuCopy.verifiedSizeNote : MenuCopy.illustrativeSizeNote)
                .foodARFont(.caption)
                .foregroundStyle(FoodARTheme.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

// MARK: - Building blocks

private struct DetailSection<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: FoodARTheme.Spacing.small) {
            Text(title)
                .foodARFont(.sectionHeading)
                .foregroundStyle(FoodARTheme.charcoal)
                .accessibilityAddTraits(.isHeader)
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct BulletList: View {
    let items: [String]

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                HStack(alignment: .firstTextBaseline, spacing: FoodARTheme.Spacing.small) {
                    Circle()
                        .fill(FoodARTheme.oat)
                        .frame(width: 5, height: 5)
                        .alignmentGuide(.firstTextBaseline) { dimensions in dimensions[VerticalAlignment.center] + 4 }
                        .accessibilityHidden(true)
                    Text(item)
                        .foodARFont(.body)
                        .foregroundStyle(FoodARTheme.charcoal)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }
}
