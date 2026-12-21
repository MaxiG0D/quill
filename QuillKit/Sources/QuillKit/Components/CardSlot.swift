import SwiftUI

/// Where a row sits in its card, so rows drawn one by one read as a single rounded card.
struct CardSlot: Equatable {
    let isFirst: Bool
    let isLast: Bool

    init(index: Int, count: Int) {
        isFirst = index == 0
        isLast = index == count - 1
    }
}

/// One row's share of a card: rounded at the card's ends, ruled off from the row below.
struct CardSlotBackground: View {
    let slot: CardSlot
    /// Where the rule starts, in line with the row's text.
    let ruleInset: Double

    var body: some View {
        let top = slot.isFirst ? Radius.medium : 0
        let bottom = slot.isLast ? Radius.medium : 0
        UnevenRoundedRectangle(
            topLeadingRadius: top,
            bottomLeadingRadius: bottom,
            bottomTrailingRadius: bottom,
            topTrailingRadius: top,
            style: .continuous
        )
        .fill(Palette.surface)
        .overlay(alignment: .bottom) {
            if !slot.isLast {
                Palette.separator
                    .frame(height: Metrics.hairline)
                    .padding(.leading, ruleInset)
            }
        }
    }
}
