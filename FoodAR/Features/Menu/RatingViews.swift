import SwiftUI

/// Five stars with half-star precision, in a warm gold that stays legible on cream and dark glass.
struct RatingStars: View {
    private let value: Double

    init(value: Double) {
        self.value = value
    }

    var body: some View {
        HStack(spacing: 1.5) {
            ForEach(0..<5, id: \.self) { index in
                Image(systemName: symbol(for: index))
            }
        }
        .foregroundStyle(FoodARTheme.ratingGold)
        .accessibilityHidden(true)
    }

    private func symbol(for index: Int) -> String {
        let remaining = value - Double(index)
        if remaining >= 0.75 { return "star.fill" }
        if remaining >= 0.25 { return "star.leadinghalf.filled" }
        return "star"
    }
}

/// Compact card line: ★★★★½ 4.7 · 1,284 reviews. Spoken as part of the card's summary element.
struct DishRatingRow: View {
    private let rating: DishRating

    init(rating: DishRating) {
        self.rating = rating
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            RatingStars(value: rating.average)
                .font(.footnote.weight(.semibold))
            Text(rating.averageText())
                .foodARFont(.caption)
                .foregroundStyle(FoodARTheme.cardPrimaryText)
            Text("· \(rating.countText()) reviews")
                .foodARFont(.caption)
                .foregroundStyle(FoodARTheme.cardSecondaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityHidden(true)
    }
}

extension DishRating {
    /// VoiceOver wording, honest about sample data.
    var spokenDescription: String {
        "rated \(averageText()) out of 5 from \(countText()) \(isSample ? "sample " : "")reviews"
    }
}
